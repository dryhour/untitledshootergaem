-- Each player's saved points, level and skins. The numbers are also in a "PlayerData" folder on the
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
}

local store: DataStore? = nil
local profiles: { [Player]: { skins: { number }, loaded: boolean } } = {}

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
	profiles[player] = { skins = saved.Skins or table.clone(Config.StarterSkins), loaded = ok }
	folder.Parent = player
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
	-- never write over data that didn't load
	if not profile.loaded or not store then
		return
	end
	local data: { [string]: any } = { Skins = profile.skins }
	for name in VALUES do
		data[name] = DataService:get(player, name)
	end
	local ok, err = pcall(store.SetAsync, store, tostring(player.UserId), data, { player.UserId })
	if not ok then
		warn(`Couldn't save {player.Name}'s data: {err}`)
	end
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
