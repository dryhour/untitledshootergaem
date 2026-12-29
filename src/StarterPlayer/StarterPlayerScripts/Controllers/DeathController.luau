-- Shows deaths. The dead character is hidden and a limp copy falls in its place, with its gun beside it.
-- The copy belongs to this client alone, so it moves at full frame rate whoever died.
-- Someone who died out of our sight is first sent to us dead (VisibilityService), long after the message that they
-- died: their body is laid down as soon as it is drawn, or it would be left standing there.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local Ragdoll = require(Shared:WaitForChild("Utils"):WaitForChild("Ragdoll"))
local byInstance = require(Shared:WaitForChild("Utils"):WaitForChild("byInstance"))

local DeathCameraController = require(script.Parent.DeathCameraController)

local DeathController = {}

local LAUNCH_SHARE = 0.25 -- how much of the speed a body had, and of the hit that killed it, it keeps
local MAX_CARRIED = 11 -- studs/second at most from the speed it had
local MAX_KNOCK = 9 -- and from the hit

local fallen: { [Model]: Model } = byInstance() -- the limp copy of each of the dead whose copy is there already

local function limited(velocity: Vector3, most: number): Vector3
	return if velocity.Magnitude > most then velocity.Unit * most else velocity
end

local function copyBody(character: Model): Model?
	local archivable = character.Archivable
	character.Archivable = true -- players' characters can't be copied otherwise
	local body = character:Clone()
	character.Archivable = archivable
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		body:Destroy()
		return nil
	end
	body.Name = "Body"
	body:SetAttribute(Bodies.Attribute, nil) -- nobody's puppet: only a look-alike
	for _, tag in CollectionService:GetTags(body) do
		CollectionService:RemoveTag(body, tag)
	end
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = false -- Ragdoll turns it on for the limbs
			item.LocalTransparencyModifier = 0
		elseif item:IsA("Highlight") and item.Name == "EnemyOutline" then
			item:Destroy() -- not the body's
		elseif item:IsA("Tool") or item.Name == "HeldLook" or item.Name == "AbilityOrb" or item.Name == "DefuseKit" or item:IsA("Sound") or item:IsA("LuaSourceContainer") or item:IsA("Animator") then
			item:Destroy()
		end
	end
	-- only there to dress the body
	humanoid.EvaluateStateMachine = false
	humanoid.AutomaticScalingEnabled = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	-- The hips' joint stays on but the copy has no animation in it, so move the unseen root part to
	-- suit the hips instead of letting the body jump to the root part
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hips = body:FindFirstChild("LowerTorso") :: BasePart?
	local joint = body:FindFirstChild("Root", true) :: any
	if root and hips and joint then
		if joint:IsA("Motor6D") then
			root.CFrame = hips.CFrame * joint.C1 * joint.C0:Inverse()
		elseif joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
			root.CFrame = hips.CFrame * joint.Attachment1.CFrame * joint.Attachment0.CFrame:Inverse()
		end
	end
	return body
end

local function hide(character: Model)
	local puppet = Bodies.isPuppet(character)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.Transparency = 1
			if puppet and item:IsA("BasePart") then
				item.CanCollide = false -- nobody walks into it or hits it (our own body needs the floor)
				item.CanQuery = false
			end
		elseif item:IsA("Sound") and item.Name == "Died" then
			item.Volume = 0 -- Roblox's own death sound; GunSounds.playDeath has ours
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

type Blown = { limbs: { string }, from: Vector3, speed: number }

-- Takes the limbs off a limp body and throws them.
local function tearApart(body: Model, blown: Blown)
	PlayerBody.cut(body)
	for _, name in blown.limbs do
		local off = Ragdoll.sever(body, name)
		local first = off[1]
		if first then
			local away = first.Position - blown.from
			away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zero
			local velocityOff = (away + Vector3.yAxis + Random.new():NextUnitVector() * 0.5).Unit * blown.speed
			for _, limb in off do
				limb.AssemblyLinearVelocity = velocityOff
			end
		end
	end
end

-- Lets `body` (from copyBody) fall in `parent`, with the speed it had and what hit it.
local function fall(body: Model, parent: Instance, velocity: Vector3, partName: string?, knock: Vector3?, blown: Blown?)
	Ragdoll.start(body)
	body.Parent = parent
	Ragdoll.makeSolid(body)
	-- a body isn't thrown far: what it was doing and what hit it count for less, up to a limit
	Ragdoll.push(body, nil, limited(velocity * LAUNCH_SHARE, MAX_CARRIED), 1)
	if knock then
		Ragdoll.push(body, partName and body:FindFirstChild(partName) :: BasePart?, limited(knock * LAUNCH_SHARE, MAX_KNOCK))
	end
	if blown then
		tearApart(body, blown)
	end
end

-- For the kill cam: a limp copy of `model` falls the way `death` (from ReplayLog) says, in `parent`.
function DeathController.again(_self, model: Model, parent: Instance, death: any)
	local body = copyBody(model)
	if body then
		fall(body, parent, death.velocity, death.part, death.knock, death.blown)
	end
end

-- Hides `character` and lets a limp copy of it fall instead, which goes when it goes. Only once for each body.
local function drop(character: Model, velocity: Vector3, partName: string?, knock: Vector3?, blown: Blown?): Model?
	if fallen[character] then
		return nil
	end
	local body = copyBody(character)
	if not body then
		return nil
	end
	fallen[character] = body
	character:SetAttribute("Fallen", true) -- not to be used again (PuppetController)
	hide(character)
	fall(body, workspace, velocity, partName, knock, blown)
	local watching
	watching = character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			watching:Disconnect()
			body:Destroy() -- respawned
		end
	end)
	return body
end

-- The limp body lying there of `who` (as in died), if we have it.
function DeathController.bodyOf(_self, who: any): Model?
	local character = Bodies.of(who)
	local body = character and fallen[character]
	return if body and body.Parent then body else nil
end

-- A body that is already lying there blows up (PassiveController): `who` as in died.
function DeathController.burst(_self, who: any, blown: Blown)
	local body = DeathController:bodyOf(who)
	if body then
		tearApart(body, blown)
	end
end

-- Called by DeathService.
function DeathController.died(
	_self,
	who: any, -- an id (Shared/Bodies), or a dummy itself
	velocity: Vector3,
	partName: string?,
	knock: Vector3?,
	blown: Blown?
)
	local character: Model? = if type(who) == "number" then Bodies.of(who) else who
	if not character or not character.Parent then
		return -- too far away to be loaded here
	end
	ReplayLog.event("died", character.Name, { velocity = velocity, part = partName, knock = knock, blown = blown })
	local body = drop(character, velocity, partName, knock, blown)
	if not body then
		return
	end
	local voice = body:FindFirstChild("Head") or body.PrimaryPart
	if voice and voice:IsA("BasePart") then
		GunSounds.playDeath(voice, blown ~= nil)
	end
	if character == Players.LocalPlayer.Character then
		DeathCameraController:watch(body)
	end
end

function DeathController.init(self)
	self.networker = Networker.client.new("DeathService", self)
	Bodies.onAdded(function(_, puppet)
		local humanoid = puppet:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then
			drop(puppet, Vector3.zero) -- dead before we were shown them: no sound, nothing for the kill cam
		end
	end)
end

return DeathController
