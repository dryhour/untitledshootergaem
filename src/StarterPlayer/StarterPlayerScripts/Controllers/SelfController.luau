-- Our own body, made here: the server's real one is never sent to any client (Modules/Spawner). When SelfService says
-- we have spawned, a body like everyone's is made where it says and becomes LocalPlayer.Character, and moves the way
-- it always has (MovementSimulation, on this computer). About 30 times a second we tell the server where it is; it
-- puts its body there, or, if we couldn't have got there, puts us back ("place"). What the server keeps of it
-- (attributes, health, tags) comes by PuppetController; what we hold, Shared/Held.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Config = require(Shared:WaitForChild("MovementConfig"))
local Held = require(Shared:WaitForChild("Held"))

local player = Players.LocalPlayer

local SEND_EVERY = 1 / 30 -- seconds

type Snapshot = {
	attrs: { [string]: any },
	rootAttrs: { [string]: any },
	health: number,
	maxHealth: number,
	held: Tool?,
}

local SelfController = {}

local body: Model? = nil
local seq = 0 -- the latest "place" done

-- The gun in our body's hand is out of sight: we look out of its eyes, and see ViewmodelController's instead. Roblox
-- hides the body in first person, but not what is put in its hand later. (BodyViewController shows it when we look
-- out of something else.)
local function hideLook(item: Instance)
	if item.Name ~= Held.LOOK then
		return
	end
	for _, part in item:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then
			(part :: any).LocalTransparencyModifier = 1
		end
	end
end

local function build(cframe: CFrame, snapshot: Snapshot): Model?
	local source = StarterPlayer:WaitForChild("StarterCharacter") :: Model
	local made = source:Clone()
	made.Name = player.Name
	for _, script in StarterPlayer:WaitForChild("StarterCharacterScripts"):GetChildren() do
		script:Clone().Parent = made
	end
	local humanoid = made:FindFirstChildOfClass("Humanoid")
	local root = made:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		made:Destroy()
		return nil
	end
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JumpHeight
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.MaxHealth = snapshot.maxHealth
	humanoid.Health = snapshot.health
	for name, value in snapshot.attrs do
		made:SetAttribute(name, value)
	end
	for name, value in snapshot.rootAttrs do
		root:SetAttribute(name, value)
	end
	AgentLooks.dress(made, AgentLooks.agentOf(player.UserId))
	made:PivotTo(cframe)
	made.ChildAdded:Connect(hideLook) -- also when Held puts the same one there again, with a sight on it, say
	made.Parent = workspace
	CharacterCollider.fit(made)
	return made
end

-- Called by SelfService: a new life, starting at `cframe`.
function SelfController.spawned(_self, placed: number, cframe: CFrame, snapshot: Snapshot)
	local old = body
	local made = build(cframe, snapshot)
	if not made then
		return
	end
	body = made
	seq = placed
	player.Character = made -- CharacterAdded, as for one Roblox made
	local humanoid = made:FindFirstChildOfClass("Humanoid")
	if humanoid then
		workspace.CurrentCamera.CameraSubject = humanoid
	end
	if snapshot.held then
		Held.set(player, snapshot.held) -- it was put in our hand before we heard of this life
	end
	Held.dress(made, Held.get(player))
	if old and old ~= made then
		old:Destroy()
	end
end

-- Called by SelfService: the server put us somewhere (or back where we were).
function SelfController.place(_self, placed: number, cframe: CFrame, velocity: Vector3)
	if placed <= seq then
		return
	end
	seq = placed
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CFrame = cframe
		root.AssemblyLinearVelocity = velocity
	end
end

-- Called by SelfService: how fast we go now.
function SelfController.push(_self, velocity: Vector3)
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = velocity
	end
end

-- Called by SelfService: our body is gone, and no new one yet.
function SelfController.gone(_self)
	local old = body
	body = nil
	if old then
		if player.Character == old then
			player.Character = nil
		end
		old:Destroy()
	end
end

function SelfController.init(self)
	self.networker = Networker.client.new("SelfService", self)
end

function SelfController.start(self)
	-- what we hold is drawn in our hand here (the server's copy is in a body nobody is sent)
	Held.onChanged(function(who, tool)
		if who == player and body and player.Character == body then
			Held.dress(body, tool)
		end
	end)
	local remote = ReplicatedStorage:WaitForChild("SelfReport") :: UnreliableRemoteEvent
	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited < SEND_EVERY then
			return
		end
		waited %= SEND_EVERY
		local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = body and body:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 or player.Character ~= body then
			return
		end
		local look = root.CFrame.LookVector
		remote:FireServer(seq, root.Position, root.AssemblyLinearVelocity, math.atan2(-look.X, -look.Z))
	end)
	self.networker:fire("ready")
end

return SelfController
