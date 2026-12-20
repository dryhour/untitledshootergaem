-- Everyone's body, found by who it belongs to or by id: the owner's UserId (a bot's is below zero), which is how
-- messages name a body, since clients are not sent other people's real bodies.
--
-- On the server these are the real bodies. On a client, your own body is yours and everyone else's is the puppet
-- PuppetController draws from what the server sends (Bodies.register), with the same parts, attributes and
-- health; the real bodies it may still be sent are hidden there and never returned here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bodies = {
	Attribute = "PuppetOf", -- on a puppet: whose it is (an id)
}

local isClient = RunService:IsClient()
local puppets: { [number]: Model } = {} -- client: by id
local addedListeners: { (number, Model) -> () } = {}
local removedListeners: { (number, Model) -> () } = {}

local function botFolders(): { Instance }
	local folder = ReplicatedStorage:FindFirstChild("Bots")
	return if folder then folder:GetChildren() else {}
end

local function folderById(id: number): Instance?
	for _, folder in botFolders() do
		if folder:GetAttribute("UserId") == id then
			return folder
		end
	end
	return nil
end

local function realBody(owner: any): Model?
	if typeof(owner) == "Instance" then
		if owner:IsA("Player") then
			return owner.Character
		end
		local value = owner:FindFirstChild("Character")
		return if value and value:IsA("ObjectValue") then value.Value :: Model? else nil
	end
	return if type(owner) == "table" then owner.Character else nil -- a server bot (Modules/Roster)
end

-- The id of a Player, a bot (its folder, or the server's bot table) or an id itself.
function Bodies.idOf(who: any): number?
	if type(who) == "number" then
		return who
	elseif typeof(who) == "Instance" then
		if who:IsA("Player") then
			return who.UserId
		end
		local id = who:GetAttribute("UserId")
		return if type(id) == "number" then id else nil
	elseif type(who) == "table" then
		return who.UserId
	end
	return nil
end

-- Who has this id: a Player, or a bot's folder in ReplicatedStorage.Bots.
function Bodies.ownerById(id: number): Instance?
	if id > 0 then
		return Players:GetPlayerByUserId(id)
	end
	return folderById(id)
end

-- The id of whoever this body (or a puppet of it) belongs to.
function Bodies.idOfBody(body: Instance?): number?
	if not body then
		return nil
	end
	local marked = body:GetAttribute(Bodies.Attribute)
	if type(marked) == "number" then
		return marked
	end
	local player = Players:GetPlayerFromCharacter(body)
	if player then
		return player.UserId
	end
	for _, folder in botFolders() do
		if realBody(folder) == body then
			return Bodies.idOf(folder)
		end
	end
	return nil
end

-- Whoever this body belongs to: a Player, or a bot's folder.
function Bodies.ownerOf(body: Instance?): Instance?
	local id = Bodies.idOfBody(body)
	return if id then Bodies.ownerById(id) else nil
end

-- The body of `who` (a Player, a bot's folder, a server bot or an id) that is in the world, or nil.
function Bodies.of(who: any): Model?
	local id = Bodies.idOf(who)
	if not id then
		return nil
	end
	if isClient then
		local mine = Players.LocalPlayer
		if id == mine.UserId then
			return mine.Character
		end
		local puppet = puppets[id]
		return if puppet and puppet.Parent then puppet else nil
	end
	return realBody(if typeof(who) == "Instance" or type(who) == "table" then who else Bodies.ownerById(id))
end

-- Every body in the world. On a client: yours and the puppets.
function Bodies.all(): { Model }
	local list = {}
	if isClient then
		local mine = Players.LocalPlayer.Character
		if mine then
			table.insert(list, mine)
		end
		for _, puppet in puppets do
			if puppet.Parent then
				table.insert(list, puppet)
			end
		end
		return list
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	for _, folder in botFolders() do
		local body = realBody(folder)
		if body and body:IsDescendantOf(workspace) then
			table.insert(list, body)
		end
	end
	return list
end

-- What to send in a message about `part` instead of the part, in case it is a body part: clients find it on their
-- puppet with Bodies.partFrom.
function Bodies.partRef(part: Instance): any
	local body = part.Parent
	local id = if body and body:FindFirstChildOfClass("Humanoid") then Bodies.idOfBody(body) else nil
	return if id then { id = id, name = part.Name } else part
end

-- The part a Bodies.partRef stands for here, or nil.
function Bodies.partFrom(ref: any): BasePart?
	if type(ref) == "table" and type(ref.id) == "number" and type(ref.name) == "string" then
		local body = Bodies.of(ref.id)
		local part = body and body:FindFirstChild(ref.name)
		return if part and part:IsA("BasePart") then part else nil
	end
	return if typeof(ref) == "Instance" and ref:IsA("BasePart") then ref else nil
end

-- Client: whether this is someone else's real body, hidden here (PuppetController) in favour of their puppet.
Bodies.ConcealedAttribute = "Concealed"
function Bodies.isConcealed(body: Instance?): boolean
	return body ~= nil and body:GetAttribute(Bodies.ConcealedAttribute) == true
end

-- Whether this is a puppet (only ever on a client).
function Bodies.isPuppet(body: Instance?): boolean
	return body ~= nil and type(body:GetAttribute(Bodies.Attribute)) == "number"
end

-- PuppetController: `puppet` is now drawn for `id` (nil: no longer).
function Bodies.register(id: number, puppet: Model?)
	local old = puppets[id]
	if old == puppet then
		return
	end
	puppets[id] = puppet :: any
	if old then
		for _, listener in removedListeners do
			task.spawn(listener, id, old)
		end
	end
	if puppet then
		for _, listener in addedListeners do
			task.spawn(listener, id, puppet)
		end
	end
end

-- Calls `listener(id, puppet)` for every puppet drawn from now on, and the ones already there. Client only.
function Bodies.onAdded(listener: (number, Model) -> ())
	table.insert(addedListeners, listener)
	for id, puppet in puppets do
		task.spawn(listener, id, puppet)
	end
end

function Bodies.onRemoved(listener: (number, Model) -> ())
	table.insert(removedListeners, listener)
end

return Bodies
