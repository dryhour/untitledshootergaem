-- Everyone taking part: the players, and the bots (BotService) standing in for the players a team is short of.
-- A bot is a table that answers to what the services ask of a Player: Name, DisplayName, UserId (below zero),
-- Team, Character, Parent, attributes, a Backpack, CharacterAdded and LoadCharacterAsync. Its attributes sit on
-- its folder in ReplicatedStorage.Bots (see Shared/Bots), so clients can read them as they read a player's.
-- Networker treats a bot as an empty list of players, so anything fired to one goes nowhere.
--
-- Services loop over Roster.all() where a bot should count (teams, rounds, the bomb, blasts), find whoever owns
-- a body with Roster.fromCharacter, and do for each new bot what they do for each new player with Roster.onAdded.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bots"))

export type Bot = any

local Roster = {
	spawn = nil :: ((Bot) -> ())?, -- set by BotService: makes a bot's body (its LoadCharacterAsync)
}

type State = {
	Name: string,
	DisplayName: string,
	UserId: number,
	Team: Team?,
	Character: Model?,
	Neutral: boolean,
	folder: Configuration,
	characterValue: ObjectValue,
	backpack: Backpack?,
	CharacterAdded: any,
	CharacterAppearanceLoaded: any,
	CharacterRemoving: any,
}

local state: { [Bot]: State } = {}
local order: { Bot } = {}
local byCharacter: { [Model]: Bot } = setmetatable({}, { __mode = "k" }) :: any
local listeners: { (Bot) -> () } = {}

-- A small stand-in for an RBXScriptSignal: Connect, Once and Fire.
local function signal()
	local list: { (...any) -> () } = {}
	local self = {}
	function self.Connect(_, fn: (...any) -> ())
		table.insert(list, fn)
		return {
			Connected = true,
			Disconnect = function()
				local index = table.find(list, fn)
				if index then
					table.remove(list, index)
				end
			end,
		}
	end
	function self.Once(this, fn: (...any) -> ())
		local connection
		connection = this:Connect(function(...)
			connection.Disconnect()
			fn(...)
		end)
		return connection
	end
	function self.Fire(_, ...)
		for _, fn in table.clone(list) do
			task.spawn(fn, ...)
		end
	end
	return self
end

local function folderRoot(): Folder
	local folder = ReplicatedStorage:FindFirstChild(Bots.FolderName) :: Folder?
	if not folder then
		local new = Instance.new("Folder")
		new.Name = Bots.FolderName
		new.Parent = ReplicatedStorage
		folder = new
	end
	return folder :: Folder
end

local METHODS = {}

function METHODS.GetAttribute(self: Bot, name: string): any
	return state[self].folder:GetAttribute(name)
end

function METHODS.SetAttribute(self: Bot, name: string, value: any)
	state[self].folder:SetAttribute(name, value)
end

function METHODS.GetAttributes(self: Bot): { [string]: any }
	return state[self].folder:GetAttributes()
end

function METHODS.GetAttributeChangedSignal(self: Bot, name: string): RBXScriptSignal
	return state[self].folder:GetAttributeChangedSignal(name)
end

function METHODS.FindFirstChildOfClass(self: Bot, class: string): Instance?
	local s = state[self]
	if class == "Backpack" then
		return s.backpack
	end
	return s.folder:FindFirstChildOfClass(class)
end

function METHODS.FindFirstChild(self: Bot, name: string): Instance?
	local s = state[self]
	if name == "Backpack" then
		return s.backpack
	end
	return s.folder:FindFirstChild(name)
end

function METHODS.WaitForChild(self: Bot, name: string, timeout: number?): Instance?
	local deadline = os.clock() + (timeout or 5)
	while os.clock() < deadline do
		local found = METHODS.FindFirstChild(self, name)
		if found then
			return found
		end
		task.wait()
	end
	return nil
end

function METHODS.IsA(_self: Bot, class: string): boolean
	return class == "Bot"
end

function METHODS.IsDescendantOf(self: Bot, ancestor: Instance): boolean
	return state[self].folder:IsDescendantOf(ancestor)
end

function METHODS.LoadCharacterAsync(self: Bot)
	if Roster.spawn then
		Roster.spawn(self)
	end
end

function METHODS.LoadCharacter(self: Bot)
	METHODS.LoadCharacterAsync(self)
end

function METHODS.Kick(_self: Bot) end

local meta = {}

function meta.__index(self: Bot, key: string): any
	local s = state[self]
	if not s then
		return nil
	end
	if key == "Parent" then
		return s.folder.Parent
	elseif key == "AttributeChanged" then
		return s.folder.AttributeChanged
	elseif METHODS[key] then
		return METHODS[key]
	end
	return (s :: any)[key]
end

function meta.__newindex(self: Bot, key: string, value: any)
	local s = state[self]
	if not s then
		return
	end
	if key == "Team" then
		s.Team = value
		local name = if value then value.Name else nil
		s.folder:SetAttribute("Team", name)
		if s.Character then
			s.Character:SetAttribute("Team", name)
		end
	elseif key == "Character" then
		if s.Character then
			byCharacter[s.Character] = nil
		end
		s.Character = value
		s.characterValue.Value = value
		if value then
			byCharacter[value] = self
			value:SetAttribute("Team", if s.Team then s.Team.Name else nil)
			CollectionService:AddTag(value, Bots.CharacterTag)
		end
	elseif key == "ReplicationFocus" then
		return -- only matters for a real client
	else
		(s :: any)[key] = value
	end
end

-- Networker loops over a table of players: a bot is none.
function meta.__iter(_self: Bot)
	return function()
		return nil
	end
end

function meta.__tostring(self: Bot): string
	local s = state[self]
	return if s then s.Name else "Bot"
end

-- A new bot, not yet taking part (see Roster.add).
function Roster.new(name: string, id: number): Bot
	local folder = Instance.new("Configuration")
	folder.Name = name
	local characterValue = Instance.new("ObjectValue")
	characterValue.Name = "Character"
	characterValue.Parent = folder
	folder:SetAttribute("UserId", -id)
	folder:SetAttribute("DisplayName", name)
	local bot = setmetatable({}, meta)
	state[bot] = {
		Name = name,
		DisplayName = name,
		UserId = -id,
		Team = nil,
		Character = nil,
		Neutral = true,
		folder = folder,
		characterValue = characterValue,
		backpack = nil,
		CharacterAdded = signal(),
		CharacterAppearanceLoaded = signal(),
		CharacterRemoving = signal(),
	}
	return bot
end

-- Gives a bot a fresh, empty backpack (a real one is emptied each life too) and returns it.
function Roster.newBackpack(bot: Bot): Backpack
	local s = state[bot]
	if s.backpack then
		s.backpack:Destroy()
	end
	local backpack = Instance.new("Backpack")
	backpack.Parent = s.folder
	s.backpack = backpack
	return backpack
end

-- The bot takes part from now on: every service is told, as for a player joining.
function Roster.add(bot: Bot)
	local s = state[bot]
	s.folder.Parent = folderRoot()
	table.insert(order, bot)
	for _, listener in listeners do
		task.spawn(listener, bot)
	end
end

-- The bot leaves, body and all.
function Roster.remove(bot: Bot)
	local s = state[bot]
	if not s then
		return
	end
	local index = table.find(order, bot)
	if index then
		table.remove(order, index)
	end
	if s.Character then
		byCharacter[s.Character] = nil
		s.Character:Destroy()
	end
	s.folder:Destroy()
	state[bot] = nil
end

-- Calls `listener(bot)` for every bot added from now on, as Players.PlayerAdded does for players.
function Roster.onAdded(listener: (Bot) -> ())
	table.insert(listeners, listener)
end

-- The bots taking part.
function Roster.bots(): { Bot }
	return table.clone(order)
end

-- Every player, then every bot.
function Roster.all(): { any }
	local list: { any } = Players:GetPlayers()
	for _, bot in order do
		table.insert(list, bot)
	end
	return list
end

function Roster.isBot(who: any): boolean
	return who ~= nil and state[who] ~= nil
end

-- The player or bot whose body this is, or nil (a dummy, or nobody's).
function Roster.fromCharacter(character: Instance?): any
	if not character or not character:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(character) or byCharacter[character]
end

-- Who has this UserId: a player, or a bot (below zero).
function Roster.byUserId(id: number): any
	if id >= 0 then
		return Players:GetPlayerByUserId(id)
	end
	for _, bot in order do
		if state[bot].UserId == id then
			return bot
		end
	end
	return nil
end

-- A bot's folder in ReplicatedStorage.Bots.
function Roster.folderOf(bot: Bot): Configuration?
	local s = state[bot]
	return s and s.folder
end

return Roster
