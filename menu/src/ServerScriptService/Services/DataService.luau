-- Each player's saved points, level, skins (and which are on) and crates. The numbers are also in a "PlayerData" folder on the
-- player, for their menu to show. Saving in Studio needs API access turned on in Game Settings.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)

local VALUES = { SeigePoints = 0, AccountLevel = 1, AccountXP = 0, MaxAccountXP = 1000 }

local DataService = {
	beforeSave = {} :: { (Player) -> () }, -- run before a leaving player is saved
	held = {} :: { (Player) -> { number } }, -- skins that are a player's but not in their list just now
}

local store: DataStore? = nil
type Profile = {
	skins: { number },
	equipped: { [string]: number }, -- the skins they have on, by Skins.slot
	crates: { [string]: number }, -- how many of each, by CrateConfig's ids
	receipts: { string }, -- the Robux purchases already given
	loaded: boolean,
}
local profiles: { [Player]: Profile } = {}

function DataService.get(_self, player: Player, name: string): number
	return (player :: any).PlayerData[name].Value
end

function DataService.add(_self, player: Player, name: string, amount: number)
	local value = (player :: any).PlayerData[name]
	value.Value += amount
end

-- The player's skin ids, or nil until they have loaded. Change the table to change what they own.
function DataService.skins(_self, player: Player): { number }?
	local profile = profiles[player]
	return profile and profile.skins
end

-- The skins the player has on, by Skins.slot, or nil until they have loaded. Change the table to change it.
function DataService.equipped(_self, player: Player): { [string]: number }?
	local profile = profiles[player]
	return profile and profile.equipped
end

-- How many of each crate the player has, or nil until they have loaded. Change the table to change it.
function DataService.crates(_self, player: Player): { [string]: number }?
	local profile = profiles[player]
	return profile and profile.crates
end

-- The ids of the Robux purchases the player has been given, or nil until they have loaded.
function DataService.receipts(_self, player: Player): { string }?
	local profile = profiles[player]
	return profile and profile.receipts
end

function DataService.addPoints(self, player: Player)
	-- free points are for testing; in the real game this has to be a developer product
	if RunService:IsStudio() and profiles[player] then
		self:add(player, "SeigePoints", Config.TestPoints)
	end
end

local function load(player: Player)
	local ok, saved = false, nil
	if store then
		ok, saved = pcall(store.GetAsync, store, tostring(player.UserId))
		if not ok then
			warn(`Couldn't load {player.Name}'s data, so it won't be saved: {saved}`)
		end
	end
	if not player.Parent then
		return
	end
	saved = if ok then saved or {} else {}

	local folder = Instance.new("Folder")
	folder.Name = "PlayerData"
	for name, default in VALUES do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Value = saved[name] or default
		value.Parent = folder
	end
	profiles[player] = {
		skins = saved.Skins or table.clone(Config.StarterSkins),
		equipped = saved.Equipped or {},
		crates = saved.Crates or {},
		receipts = saved.Receipts or {},
		loaded = ok,
	}
	folder.Parent = player
end

-- Writes what they have now; whether it worked.
local function write(player: Player, profile: Profile, skins: { number }): boolean
	-- never write over data that didn't load
	if not profile.loaded or not store then
		return false
	end
	local data: { [string]: any } = {
		Skins = skins,
		Equipped = profile.equipped,
		Crates = profile.crates,
		Receipts = profile.receipts,
	}
	for name in VALUES do
		data[name] = DataService:get(player, name)
	end
	local ok, err = pcall(store.SetAsync, store, tostring(player.UserId), data, { player.UserId })
	if not ok then
		warn(`Couldn't save {player.Name}'s data: {err}`)
	end
	return ok
end

-- Saves a player who is staying, for what can't wait until they leave. Yields; returns whether it worked.
function DataService.saveNow(_self, player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local skins = table.clone(profile.skins)
	for _, held in DataService.held do
		for _, skin in held(player) do
			table.insert(skins, skin)
		end
	end
	return write(player, profile, skins)
end

local function save(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	for _, callback in DataService.beforeSave do
		callback(player)
	end
	profiles[player] = nil
	write(player, profile, profile.skins)
end

function DataService.init(self)
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, "PlayerData")
	if ok then
		store = result
	else
		warn(`No data store, so nothing is saved: {result}`)
	end
	self.networker = Networker.server.new("DataService", self, { self.addPoints })

	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(save)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	game:BindToClose(function()
		for player in profiles do
			save(player)
		end
	end)
end

return DataService
