-- Each player's saved points, level, skins (and which are on) and crates. The numbers are also in a "PlayerData" folder on the
-- player, for their menu to show. Saving in Studio needs API access turned on in Game Settings.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.MenuConfig)
local Skins = require(ReplicatedStorage.Shared.Skins)

local VALUES = { SeigePoints = 0, AccountLevel = 1, AccountXP = 0, MaxAccountXP = 1000 }

local DataService = {}

-- The market's (MarketService): the skin they have listed, and purchases that aren't finished yet.
export type Market = {
	listing: { id: string, skin: number, currency: string, price: number, expires: number }?,
	buying: { [string]: any },
}

local store: DataStore? = nil
type Profile = {
	skins: Skins.Counts,
	equipped: { [string]: number }, -- the skins they have on, by Skins.slot
	loadouts: { [string]: { [string]: number } }, -- what an agent (by id) has on instead of those: 0 is no skin
	locker: { agent: string? }, -- the agent their locker showed last
	crates: { [string]: number }, -- how many of each, by CrateConfig's ids
	receipts: { string }, -- the Robux purchases already given
	market: Market,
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

-- How many of each skin the player has, or nil until they have loaded. Changed with give and take.
function DataService.skins(_self, player: Player): Skins.Counts?
	local profile = profiles[player]
	return profile and profile.skins
end

local function count(skins: Skins.Counts, id: number, amount: number): number
	local key = tostring(id)
	local now = (skins[key] or 0) + amount
	skins[key] = if now > 0 then now else nil
	return now
end

-- Gives one of a skin to a player who has loaded. Returns how many of it they then have.
function DataService.give(_self, player: Player, id: number): number
	return count(profiles[player].skins, id, 1)
end

-- Takes one of a skin away. Returns whether they had one.
function DataService.take(_self, player: Player, id: number): boolean
	local profile = profiles[player]
	if not profile or not profile.skins[tostring(id)] then
		return false
	end
	count(profile.skins, id, -1)
	return true
end

-- The skins the player has on, by Skins.slot, or nil until they have loaded. Change the table to change it.
function DataService.equipped(_self, player: Player): { [string]: number }?
	local profile = profiles[player]
	return profile and profile.equipped
end

-- What single agents have on instead, by their id and then by Skins.slot, or nil until they have loaded. Change the table to
-- change it.
function DataService.loadouts(_self, player: Player): { [string]: { [string]: number } }?
	local profile = profiles[player]
	return profile and profile.loadouts
end

-- The agent their locker showed last ({ agent }), or nil until they have loaded. Change the table to change it.
function DataService.locker(_self, player: Player): { agent: string? }?
	local profile = profiles[player]
	return profile and profile.locker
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

-- Their listing and unfinished purchases, or nil until they have loaded. Change the table to change it.
function DataService.market(_self, player: Player): Market?
	local profile = profiles[player]
	return profile and profile.market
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
		skins = Skins.counts(saved.Skins or Config.StarterSkins),
		equipped = saved.Equipped or {},
		loadouts = saved.Loadouts or {},
		locker = { agent = saved.Locker },
		crates = saved.Crates or {},
		receipts = saved.Receipts or {},
		market = { listing = saved.Market and saved.Market.listing, buying = saved.Market and saved.Market.buying or {} },
		loaded = ok,
	}
	folder.Parent = player
end

-- Writes what they have now; whether it worked.
local function write(player: Player, profile: Profile): boolean
	-- never write over data that didn't load
	if not profile.loaded or not store then
		return false
	end
	local data: { [string]: any } = {
		Skins = profile.skins,
		Equipped = profile.equipped,
		Loadouts = profile.loadouts,
		Locker = profile.locker.agent,
		Crates = profile.crates,
		Receipts = profile.receipts,
		Market = profile.market,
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
	return write(player, profile)
end

local function save(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	profiles[player] = nil
	write(player, profile)
end

function DataService.init(_self)
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, "PlayerData")
	if ok then
		store = result
	else
		warn(`No data store, so nothing is saved: {result}`)
	end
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
