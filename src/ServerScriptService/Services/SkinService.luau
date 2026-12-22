-- The skins players bring from the main menu: which they have on each gun, and which knife. The menu (its EquipService)
-- saves them; here they are only read. LoadoutService and KnifeService put them on.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))

local STORE = "PlayerData" -- the menu's: written by its DataService
local TRIES = 3
local AGAIN_AFTER = 10 -- seconds: the menu may still be saving when they arrive, so it is read once more

local SkinService = {
	changed = {} :: { (Player) -> () }, -- called when what a player has on is loaded or changes
}

local equipped: { [Player]: { [string]: number } } = {} -- by Skins.slot
local forced: { [Player]: number } = {} -- a skin on everything, given by the setskin command: its id for weapon 0

-- What they have on out of the saved data: only what they own, on what it is for.
local function clean(saved: any): { [string]: number }
	local result = {}
	if type(saved) == "table" and type(saved.Equipped) == "table" then
		local owned = Skins.counts(saved.Skins)
		for slot, id in saved.Equipped do
			if type(id) == "number" and Skins.slot(id) == slot and owned[tostring(id)] then
				result[slot] = id
			end
		end
	end
	return result
end

local function same(a: { [string]: number }, b: { [string]: number }): boolean
	for slot, id in a do
		if b[slot] ~= id then
			return false
		end
	end
	for slot in b do
		if not a[slot] then
			return false
		end
	end
	return true
end

local function changed(player: Player)
	for _, callback in SkinService.changed do
		task.spawn(callback, player)
	end
end

local function read(store: DataStore, player: Player)
	local options = Instance.new("DataStoreGetOptions")
	options.UseCache = false
	for try = 1, TRIES do
		local ok, saved = pcall(store.GetAsync, store, tostring(player.UserId), options)
		if not player.Parent then
			return
		elseif ok then
			local now = clean(saved)
			if not same(now, equipped[player] or {}) then
				equipped[player] = now
				changed(player)
			end
			return
		elseif try == TRIES then
			warn(`SkinService: couldn't load {player.Name}'s skins: {saved}`)
		end
		task.wait(try)
	end
end

-- The skin they have on that gun (its name in Assets.Models.Guns), if any.
function SkinService.gun(_self, player: any, model: string): number?
	local weapon = Skins.ByModel[model]
	if not weapon then
		return nil
	elseif forced[player] then
		return SkinService:forced(player, weapon)
	end
	local mine = equipped[player]
	return mine and mine[tostring(weapon)]
end

-- The knife skin they have on, if any.
function SkinService.knife(_self, player: any): number?
	local mine = equipped[player]
	return mine and mine[Skins.KNIFE_SLOT]
end

-- The skin the setskin command gave that weapon of theirs (its id in Skins), if any.
function SkinService.forced(_self, player: any, weapon: number): number?
	return if forced[player] then forced[player] + Skins.id(weapon, 0) else nil
end

-- Puts a wrap on all their guns and their knife until they leave.
function SkinService.force(_self, player: Player, wrap: number, condition: number)
	forced[player] = Skins.id(0, wrap, condition)
	changed(player)
end

function SkinService.init(_self)
	Players.PlayerRemoving:Connect(function(player)
		equipped[player], forced[player] = nil, nil
	end)
	local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
	if not ok then
		return -- Studio without API access: nobody has any
	end
	local function onPlayer(player: Player)
		read(store, player)
		task.wait(AGAIN_AFTER)
		if player.Parent then
			read(store, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return SkinService
