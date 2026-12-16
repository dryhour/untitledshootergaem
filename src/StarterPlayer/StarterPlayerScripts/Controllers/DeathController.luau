-- Shows deaths. The dead character is hidden and a limp copy falls in its place, with its gun beside it.
-- The copy belongs to this client alone, so it moves at full frame rate whoever died.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunDrop = require(Shared:WaitForChild("GunDrop"))
local Ragdoll = require(Shared:WaitForChild("Utils"):WaitForChild("Ragdoll"))

local DeathController = {}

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
	for _, tag in CollectionService:GetTags(body) do
		CollectionService:RemoveTag(body, tag)
	end
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = false -- Ragdoll turns it on for the limbs
			item.LocalTransparencyModifier = 0
		elseif item:IsA("Tool") or item:IsA("Sound") or item:IsA("LuaSourceContainer") or item:IsA("Animator") then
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
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.Transparency = 1
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

-- Watch from the body's own eyes as it falls, without the inside of the head in the way. Respawning
-- gives the camera back.
local function lookFrom(body: Model)
	local head = body:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	head.LocalTransparencyModifier = 1
	for _, item in head:GetDescendants() do
		if item:IsA("Decal") then
			item.Transparency = 1
		end
	end
	for _, accessory in body:GetChildren() do
		local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.LocalTransparencyModifier = 1
		end
	end
	workspace.CurrentCamera.CameraSubject = head
end

-- Called by DeathService.
function DeathController.died(_self, character: Model?, velocity: Vector3, partName: string?, knock: Vector3?)
	if not character or not character.Parent then
		return -- too far away to be loaded here
	end
	local body = copyBody(character)
	if not body then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if tool then
		GunDrop.drop(tool, velocity)
	end
	hide(character)

	Ragdoll.start(body)
	body.Parent = workspace
	Ragdoll.makeSolid(body)
	Ragdoll.push(body, nil, velocity, 1)
	if knock then
		Ragdoll.push(body, partName and body:FindFirstChild(partName) :: BasePart?, knock)
	end
	if character == Players.LocalPlayer.Character then
		lookFrom(body)
	end
	character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			body:Destroy() -- respawned
		end
	end)
end

function DeathController.init(self)
	self.networker = Networker.client.new("DeathService", self)
end

return DeathController
