-- The skins players bring from the main menu: which they have on each gun, and which knife. The menu (its EquipService)
-- saves them; here they are only read. LoadoutService and KnifeService put them on. Each agent can have their own on (the
-- menu's locker), so what is on goes by the Agent they play.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))

local STORE = "PlayerData" -- the menu's: written by its DataService
local TRIES = 3
local AGAIN_AFTER = 10 -- seconds: the menu may still be saving when they arrive, so it is read once more
local NONE = 0 -- an agent has no skin on that, whatever the others have

local SkinService = {
	changed = {} :: { (Player) -> () }, -- called when what a player has on is loaded or changes
}

type On = { [string]: number } -- by Skins.slot
local equipped: { [Player]: On } = {}
local loadouts: { [Player]: { [string]: On } } = {} -- what an agent (by id) has on instead of those
local forced: { [Player]: number } = {} -- a skin on everything, given by the setskin command: its id for weapon 0

-- What is on out of the saved data: only what they own, on what it is for.
local function clean(on: any, owned: Skins.Counts): On
	local result = {}
	for slot, id in if type(on) == "table" then on else {} do
		if id == NONE or type(id) == "number" and Skins.slot(id) == slot and owned[tostring(id)] then
			result[slot] = id
		end
	end
	return result
end

-- What the agent they play has on a slot, if anything. A gun that agent doesn't carry (deathmatch) is as somebody else has it.
local function wearing(player: any, slot: string): number?
	local all, own = equipped[player], loadouts[player]
	if not all or not own then
		return nil
	end
	local agent = player:GetAttribute("Agent")
	local id = own[agent] and own[agent][slot] or all[slot]
	if not id and slot ~= Skins.KNIFE_SLOT then
		local info = Agents.All[agent]
		for _, gun in if info then info.Guns else {} do
			if tostring(Skins.ByModel[gun.Gun]) == slot then
				return nil
			end
		end
		for _, other in Agents.Order do
			local theirs = own[other] and own[other][slot]
			if theirs and theirs ~= NONE then
				return theirs
			end
		end
	end
	return if id ~= NONE then id else nil
end

local function same(a: On, b: On): boolean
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
			local data = if type(saved) == "table" then saved else {}
			local owned = Skins.counts(data.Skins)
			local had, before = equipped[player] or {}, loadouts[player] or {}
			local now, own = clean(data.Equipped, owned), {}
			local new = not same(now, had)
			for _, id in Agents.Order do
				own[id] = clean(type(data.Loadouts) == "table" and data.Loadouts[id], owned)
				new = new or not same(own[id], before[id] or {})
			end
			equipped[player], loadouts[player] = now, own
			if new then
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
	return wearing(player, tostring(weapon))
end

-- The knife skin they have on, if any.
function SkinService.knife(_self, player: any): number?
	return wearing(player, Skins.KNIFE_SLOT)
end

-- The skin the setskin command gave that weapon of theirs (its id in Skins), if any: none for a knife if the wrap is
-- only for guns.
function SkinService.forced(_self, player: any, weapon: number): number?
	local id = if forced[player] then forced[player] + Skins.id(weapon, 0) else nil
	return if id and Skins.All[id] then id else nil
end

-- Puts a wrap on all their guns and their knife until they leave.
function SkinService.force(_self, player: Player, wrap: number, condition: number)
	forced[player] = Skins.id(0, wrap, condition)
	changed(player)
end

function SkinService.init(_self)
	Players.PlayerRemoving:Connect(function(player)
		equipped[player], loadouts[player], forced[player] = nil, nil, nil
	end)
	local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
	if not ok then
		return -- Studio without API access: nobody has any
	end
	local function onPlayer(player: Player)
		player:GetAttributeChangedSignal("Agent"):Connect(function()
			changed(player)
		end)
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
