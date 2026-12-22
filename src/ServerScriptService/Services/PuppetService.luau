-- Tells clients what they need to draw everyone else's body themselves (PuppetController), so that they need never
-- be sent the real ones: when a body comes and goes, its attributes and its root's, its health and what it holds.
-- Where it is and where it looks go many times a second by MotionService. Each body is named by its owner's id
-- (Shared/Bodies). A player makes their own body (SelfController): of theirs they are told only its attributes,
-- health and tags, which the server keeps.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage.Shared
local Bodies = require(Shared.Bodies)
local CharacterPose = require(Shared.CharacterPose)
local Held = require(Shared.Held)

local Roster = require(script.Parent.Parent.Modules.Roster)

-- sent with the motion instead, many times a second
local SKIPPED = { [CharacterPose.Attribute] = true }
-- what a player's own client says of itself: never sent back to it
local OWN = { [CharacterPose.CrouchAttribute] = true }
-- tags put on bodies, which clients draw things by (AbilityLooksController)
local TAGS = { "RiftAiming", "FireArmored", "HoldingAbility" }

local PuppetService = {}

type Shown = {
	who: any,
	character: Model,
	conns: { RBXScriptConnection },
}

local shown: { [number]: Shown } = {} -- by id
local sent: { [Player]: { [number]: true } } = {} -- whose bodies each player has been shown (VisibilityService)

local function ownerPlayer(who: any): Player?
	return if typeof(who) == "Instance" and who:IsA("Player") then who else nil
end

-- Everyone shown this body (not its own player), and with `alsoOwner` its own player too.
function PuppetService.send(self, who: any, name: string, ...: any)
	self:sendTo(who, false, name, ...)
end

function PuppetService.sendTo(self, who: any, alsoOwner: boolean, name: string, ...: any)
	local id = who.UserId
	local owner = ownerPlayer(who)
	for viewer, ids in sent do
		if ids[id] and viewer ~= owner then
			self.networker:fire(viewer, name, ...)
		end
	end
	if alsoOwner and owner then
		self.networker:fire(owner, name, ...)
	end
end

-- Whether `viewer` has been shown `id`'s body.
function PuppetService.isShown(_self, viewer: Player, id: number): boolean
	local ids = sent[viewer]
	return ids ~= nil and ids[id] == true
end

local function attributes(instance: Instance?): { [string]: any }
	local list = {}
	if instance then
		for name, value in instance:GetAttributes() do
			if not SKIPPED[name] then
				list[name] = value
			end
		end
	end
	return list
end

-- What a client needs to start drawing it. One that is dead already comes with health 0, nothing in hand and no
-- tags: it is only laid down there (DeathController).
local function snapshot(entry: Shown): { [string]: any }
	local character = entry.character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local who = entry.who
	local attrs = attributes(character)
	local player = ownerPlayer(who)
	if player and player.Team then
		attrs.Team = player.Team.Name -- (a bot's body has its own)
	end
	local alive = humanoid ~= nil and humanoid.Health > 0
	local tags = {}
	for _, tag in TAGS do
		if alive and character:HasTag(tag) then
			table.insert(tags, tag)
		end
	end
	return {
		name = character.Name,
		tags = tags,
		bot = Roster.isBot(who),
		at = if root and root:IsA("BasePart") then root.CFrame else character:GetPivot(),
		attrs = attrs,
		rootAttrs = attributes(root),
		health = if humanoid then humanoid.Health else 0,
		maxHealth = if humanoid then humanoid.MaxHealth else 100,
		held = if alive then Held.get(who) else nil,
	}
end

function PuppetService.forget(self, id: number)
	local entry = shown[id]
	if not entry then
		return
	end
	shown[id] = nil
	for _, conn in entry.conns do
		conn:Disconnect()
	end
	for viewer, ids in sent do
		if ids[id] then
			ids[id] = nil
			self.networker:fire(viewer, "hide", id)
		end
	end
end

-- VisibilityService: whether `viewer` is to be sent `id`'s body (and whatever happens to it).
function PuppetService.setShown(self, viewer: Player, id: number, on: boolean)
	local ids = sent[viewer]
	if not ids then
		ids = {}
		sent[viewer] = ids
	end
	local entry = shown[id]
	if on and entry and not ids[id] and entry.who ~= viewer then
		ids[id] = true
		self.networker:fire(viewer, "show", id, snapshot(entry))
	elseif not on and ids[id] then
		ids[id] = nil
		self.networker:fire(viewer, "hide", id)
	end
end

function PuppetService.watch(self, who: any, character: Model)
	local id = who.UserId
	self:forget(id)
	local entry: Shown = { who = who, character = character, conns = {} }
	shown[id] = entry
	local conns = entry.conns
	local function watchAttributes(instance: Instance, where: string)
		table.insert(conns, instance.AttributeChanged:Connect(function(name)
			if not SKIPPED[name] then
				local value = instance:GetAttribute(name)
				self:sendTo(who, not OWN[name], "attr", id, where, name, value)
			end
		end))
	end
	watchAttributes(character, "c")
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if shown[id] ~= entry then
		return
	end
	if root then
		watchAttributes(root, "r")
	end
	if humanoid then
		local function health()
			self:sendTo(who, true, "health", id, humanoid.Health, humanoid.MaxHealth) -- their own too
		end
		table.insert(conns, humanoid:GetPropertyChangedSignal("Health"):Connect(health))
		table.insert(conns, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(health))
	end
	table.insert(conns, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) and shown[id] == entry then
			self:forget(id)
		end
	end))
	-- shown to whoever may see it from VisibilityService's next look
end

-- Called by PuppetController once it is listening: whoever it was shown before it listened.
function PuppetService.ready(self, player: Player)
	local ids: { [number]: true } = sent[player] or {}
	for id in ids do
		local entry = shown[id]
		if entry then
			self.networker:fire(player, "show", id, snapshot(entry))
		end
	end
end

function PuppetService.init(self)
	self.networker = Networker.server.new("PuppetService", self, {
		self.ready,
	})
	local function onWho(who: any)
		who.CharacterAdded:Connect(function(character: Model)
			self:watch(who, character)
		end)
		if who.Character then
			task.spawn(self.watch, self, who, who.Character)
		end
	end
	Players.PlayerAdded:Connect(onWho)
	for _, player in Players:GetPlayers() do
		onWho(player)
	end
	Roster.onAdded(onWho)
	for _, bot in Roster.bots() do
		onWho(bot)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:forget(player.UserId)
		sent[player] = nil
	end)
	for _, tag in TAGS do
		local function changed(on: boolean)
			return function(instance: Instance)
				local id = Bodies.idOfBody(instance)
				local entry = id and shown[id]
				if entry and entry.character == instance then
					self:sendTo(entry.who, true, "tag", id, tag, on) -- their own too
				end
			end
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(changed(true))
		CollectionService:GetInstanceRemovedSignal(tag):Connect(changed(false))
	end
	Held.onChanged(function(who, tool)
		local entry = shown[who.UserId]
		if entry and entry.character == who.Character then
			self:send(who, "held", who.UserId, tool)
		end
	end)
end

return PuppetService
