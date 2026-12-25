-- Draws everyone else's body as a puppet of our own, from what PuppetService sends: made from the same
-- StarterCharacter, with the same attributes, health and what it holds, and moved by MotionController. The rest of
-- the client finds them through Shared/Bodies (and Bots.allCharacters). Any real body of someone else this client
-- is still sent is hidden: nothing here draws, hits or bumps into it.
--
-- Someone we are no longer shown (VisibilityService) isn't destroyed but put away, in a folder in ReplicatedFirst, where
-- nothing draws or poses them, and brought back when they are shown again: making a body anew is slow enough to be felt.
-- We are told nothing about them meanwhile, so everything the server says of them is set again as they come back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Held = require(Shared:WaitForChild("Held"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))

local KEEP = 120 -- seconds one that is put away is kept
-- attributes of a puppet that are ours, not the server's: whose it is, and what it wears (Shared/AgentLooks)
local OURS = { [Bodies.Attribute] = true, [PlayerBody.Attribute] = true, AgentLookOf = true }
local WORN = "AgentLook" -- AgentLooks' mark on what it puts on a body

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

-- What a puppet was made with: its parts, and the tool in its hand.
type Made = { own: { [Instance]: true }, tool: Tool? }
local made: { [Model]: Made } = {}
local away: { [number]: Model } = {} -- those put away, by id
local shelf = Instance.new("Folder")
shelf.Name = "PuppetsAway"
shelf.Parent = ReplicatedFirst

local function destroy(puppet: Model)
	made[puppet] = nil
	puppet:Destroy()
end

-- What it has in hand; the same tool as before is left as it is.
local function hold(puppet: Model, tool: Tool?)
	local known = made[puppet]
	if known and known.tool == tool and (Held.look(puppet) ~= nil) == (tool ~= nil) then
		return
	end
	Held.dress(puppet, tool)
	if known then
		known.tool = tool
	end
end

-- Takes off what others have put on it since it was made (sparks, sounds, an outline), which went with it when it was
-- destroyed. Not its looks, its gun or its animations.
local function clean(puppet: Model, own: { [Instance]: true })
	local function look(parent: Instance)
		for _, item in parent:GetChildren() do
			if own[item] then
				look(item)
			elseif not (item:IsA("Animator") or item.Name == Held.LOOK or item.Name == "RightGrip" or item:GetAttribute(WORN)) then
				item:Destroy()
			end
		end
	end
	look(puppet)
end

-- Puts one away, if it can be used again: not the dead, which are hidden or lie about.
local function putAway(id: number, puppet: Model)
	local known = made[puppet]
	local humanoid = puppet:FindFirstChildOfClass("Humanoid")
	if not known or not humanoid or humanoid.Health <= 0 or puppet:GetAttribute("Fallen") or puppet:GetAttribute("Ragdolled") then
		destroy(puppet)
		return
	end
	-- (what is drawn by its tags goes, and comes back with them)
	for _, tag in puppet:GetTags() do
		puppet:RemoveTag(tag)
	end
	clean(puppet, known.own)
	local old = away[id]
	if old and old ~= puppet then
		destroy(old)
	end
	away[id] = puppet
	puppet.Parent = shelf
	local since = os.clock()
	puppet:SetAttribute("AwaySince", since)
	task.delay(KEEP, function()
		if away[id] == puppet and puppet:GetAttribute("AwaySince") == since then
			away[id] = nil
			destroy(puppet)
		end
	end)
end

local function setAttributes(instance: Instance, values: { [string]: any }, keep: { [string]: boolean })
	for name in instance:GetAttributes() do
		if values[name] == nil and not keep[name] then
			instance:SetAttribute(name, nil)
		end
	end
	for name, value in values do
		if instance:GetAttribute(name) ~= value then
			instance:SetAttribute(name, value)
		end
	end
end

local function addTags(puppet: Model, snapshot: Snapshot)
	if snapshot.bot then
		CollectionService:AddTag(puppet, Bots.CharacterTag)
	end
	for _, tag in snapshot.tags do
		puppet:AddTag(tag)
	end
end

-- Brings back the one that was put away for `id`, as the server says they are now. Nil if there is none.
local function bringBack(id: number, snapshot: Snapshot): Model?
	local puppet = away[id]
	if not puppet then
		return nil
	end
	away[id] = nil
	local humanoid = puppet:FindFirstChildOfClass("Humanoid")
	local root = puppet:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		destroy(puppet)
		return nil
	end
	puppet.Name = snapshot.name
	humanoid.MaxHealth = snapshot.maxHealth
	humanoid.Health = snapshot.health
	puppet:PivotTo(snapshot.at)
	setAttributes(puppet, snapshot.attrs, OURS)
	setAttributes(root, snapshot.rootAttrs, {})
	AgentLooks.dress(puppet, AgentLooks.agentOf(id)) -- (nothing to do for the same agent)
	hold(puppet, snapshot.held)
	puppet.Parent = workspace
	addTags(puppet, snapshot)
	return puppet
end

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
	addTags(puppet, snapshot)
	local own: { [Instance]: true } = {}
	for _, item in puppet:GetDescendants() do
		own[item] = true
	end
	made[puppet] = { own = own, tool = nil }
	puppet.Parent = workspace
	CharacterCollider.fit(puppet)
	local collider = CharacterCollider.of(puppet)
	if collider then
		own[collider] = true
		for _, item in collider:GetDescendants() do
			own[item] = true
		end
	end
	hold(puppet, snapshot.held)
	return puppet
end

function PuppetController.show(_self, id: number, snapshot: Snapshot)
	if id == Players.LocalPlayer.UserId then
		return
	end
	local old = puppets[id]
	local puppet = bringBack(id, snapshot) or build(id, snapshot)
	puppets[id] = puppet
	Bodies.register(id, puppet)
	if old then
		destroy(old)
	end
end

function PuppetController.hide(_self, id: number)
	local puppet = puppets[id]
	puppets[id] = nil
	Bodies.register(id, nil)
	if puppet then
		putAway(id, puppet)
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
		hold(puppet, tool)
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
	Players.PlayerRemoving:Connect(function(player)
		local puppet = away[player.UserId]
		if puppet then
			away[player.UserId] = nil
			destroy(puppet)
		end
	end)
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
