-- Draws everyone else's body as a puppet of our own, from what PuppetService sends: made from the same
-- StarterCharacter, with the same attributes, health and what it holds, and moved by MotionController. The rest of
-- the client finds them through Shared/Bodies (and Bots.allCharacters). Any real body of someone else this client
-- is still sent is hidden: nothing here draws, hits or bumps into it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Held = require(Shared:WaitForChild("Held"))

type Snapshot = {
	name: string,
	tags: { string },
	bot: boolean,
	at: CFrame,
	attrs: { [string]: any },
	rootAttrs: { [string]: any },
	health: number,
	maxHealth: number,
	held: Tool?,
}

local PuppetController = {}

local puppets: { [number]: Model } = {}
local template: Model? = nil

local function build(id: number, snapshot: Snapshot): Model?
	local source = template
	if not source then
		return nil
	end
	local puppet = source:Clone()
	puppet.Name = snapshot.name
	for _, item in puppet:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end
	local humanoid = puppet:FindFirstChildOfClass("Humanoid")
	local root = puppet:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		puppet:Destroy()
		return nil
	end
	-- only there to be drawn: MotionController moves the root, AnimationController the limbs
	humanoid.EvaluateStateMachine = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.MaxHealth = snapshot.maxHealth
	humanoid.Health = snapshot.health
	root.Anchored = true
	puppet:PivotTo(snapshot.at)
	for name, value in snapshot.attrs do
		puppet:SetAttribute(name, value)
	end
	for name, value in snapshot.rootAttrs do
		root:SetAttribute(name, value)
	end
	puppet:SetAttribute(Bodies.Attribute, id)
	AgentLooks.dress(puppet, AgentLooks.agentOf(id))
	if snapshot.bot then
		CollectionService:AddTag(puppet, Bots.CharacterTag)
	end
	for _, tag in snapshot.tags do
		puppet:AddTag(tag)
	end
	puppet.Parent = workspace
	CharacterCollider.fit(puppet)
	Held.dress(puppet, snapshot.held)
	return puppet
end

function PuppetController.show(_self, id: number, snapshot: Snapshot)
	if id == Players.LocalPlayer.UserId then
		return
	end
	local old = puppets[id]
	local puppet = build(id, snapshot)
	puppets[id] = puppet
	Bodies.register(id, puppet)
	if old then
		old:Destroy()
	end
end

function PuppetController.hide(_self, id: number)
	local puppet = puppets[id]
	puppets[id] = nil
	Bodies.register(id, nil)
	if puppet then
		puppet:Destroy()
	end
end

-- (these three come for our own body too)
function PuppetController.attr(_self, id: number, where: string, name: string, value: any)
	local puppet = Bodies.of(id)
	local target = if puppet and where == "r" then puppet:FindFirstChild("HumanoidRootPart") else puppet
	if target then
		target:SetAttribute(name, value)
	end
end

function PuppetController.tag(_self, id: number, tag: string, on: boolean)
	local puppet = Bodies.of(id)
	if puppet and on then
		puppet:AddTag(tag)
	elseif puppet then
		puppet:RemoveTag(tag)
	end
end

function PuppetController.health(_self, id: number, health: number, maxHealth: number)
	local puppet = Bodies.of(id)
	local humanoid = puppet and puppet:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = maxHealth
		humanoid.Health = health
	end
end

function PuppetController.held(_self, id: number, tool: Tool?)
	local puppet = puppets[id]
	if puppet then
		Held.dress(puppet, tool)
	end
end

-- Someone else's real body: nothing of it is drawn, hit or bumped into here.
local function conceal(body: Instance)
	if not body:IsA("Model") or Bodies.isPuppet(body) or body == Players.LocalPlayer.Character then
		return
	end
	body:SetAttribute(Bodies.ConcealedAttribute, true) -- (only here)
	local function one(item: Instance)
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = 1
			item.CanQuery = false
			item.CanCollide = false
			item.CanTouch = false
		elseif item:IsA("Decal") then
			item.LocalTransparencyModifier = 1
		elseif item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") or item:IsA("Light") or item:IsA("LayerCollector") or item:IsA("Highlight") then
			(item :: any).Enabled = false
		end
	end
	for _, item in body:GetDescendants() do
		one(item)
	end
	body.DescendantAdded:Connect(one)
end

function PuppetController.init(self)
	self.networker = Networker.client.new("PuppetService", self)
end

function PuppetController.start(self)
	template = StarterPlayer:WaitForChild("StarterCharacter") :: Model
	local function onPlayer(player: Player)
		if player == Players.LocalPlayer then
			return
		end
		player.CharacterAdded:Connect(conceal)
		if player.Character then
			conceal(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	CollectionService:GetInstanceAddedSignal(Bots.CharacterTag):Connect(conceal)
	for _, body in CollectionService:GetTagged(Bots.CharacterTag) do
		conceal(body)
	end
	self.networker:fire("ready")
end

return PuppetController
