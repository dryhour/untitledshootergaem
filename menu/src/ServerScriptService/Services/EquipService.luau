-- Which of their skins a player has on: one for each gun, and one knife. What is on is on every agent who has nothing else for
-- it; each agent can have their own (the locker). Saved with the rest of their data; the game place reads it from there when
-- they arrive (its SkinService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Agents = require(ReplicatedStorage.Shared.Agents) :: any
local Skins = require(ReplicatedStorage.Shared.Skins)
local DataService = require(script.Parent.DataService)

local SAVE_AFTER = 3 -- seconds after the last change
local NONE = 0 -- an agent has no skin on that, whatever the others have

type On = { [string]: number } -- by Skins.slot

local EquipService = {}

local changes: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- What an agent can have a skin on, by Skins.slot.
local carried: { [string]: { [string]: boolean } } = {}
for _, id in Agents.Order do
	carried[id] = { [Skins.KNIFE_SLOT] = true }
	for _, gun in Agents.All[id].Guns do
		local weapon = Skins.ByModel[gun.Gun]
		if weapon then
			carried[id][tostring(weapon)] = true
		end
	end
end

-- What they have on, without what they no longer own (sold, or up for sale): on everyone, and what single agents have instead.
local function current(player: Player): (On?, { [string]: On }?)
	local skins, equipped, loadouts = DataService:skins(player), DataService:equipped(player), DataService:loadouts(player)
	if not skins or not equipped or not loadouts then
		return nil, nil
	end
	for slot, id in equipped do
		if not skins[tostring(id)] then
			equipped[slot] = nil
		end
	end
	for _, own in loadouts do
		for slot, id in own do
			if id ~= NONE and not skins[tostring(id)] then
				own[slot] = nil
			end
		end
	end
	return equipped, loadouts
end

-- Saves what they have in a while, unless it changes again before that. (Leaving saves it too.)
local function save(player: Player)
	local count = (changes[player] or 0) + 1
	changes[player] = count
	task.delay(SAVE_AFTER, function()
		if changes[player] == count then
			DataService:saveNow(player)
		end
	end)
end

-- What a skin of theirs goes on, or nil if they don't have it.
local function slotOf(player: Player, id: unknown): string?
	local skins = DataService:skins(player)
	return if skins and type(id) == "number" and skins[tostring(id)] then Skins.slot(id) else nil
end

-- How many of each skin they have, which are on every agent, what single agents have on instead, and the agent their locker
-- showed last.
function EquipService.ready(_self, player: Player): (Skins.Counts?, On?, { [string]: On }?, string?)
	local equipped, loadouts = current(player)
	local locker = DataService:locker(player)
	return DataService:skins(player), equipped, loadouts, locker and locker.agent
end

-- Puts a skin on what it is for, for one agent, or takes it off if they have it on. Returns what is on now, as ready does,
-- or nothing if it can't be done.
function EquipService.toggle(_self, player: Player, id: unknown, agent: unknown): (On?, { [string]: On }?)
	local equipped, loadouts = current(player)
	local slot = slotOf(player, id)
	if not equipped or not loadouts or not slot or type(agent) ~= "string" or not carried[agent] or not carried[agent][slot] then
		return nil, nil
	end
	local own = loadouts[agent] or {}
	loadouts[agent] = own
	own[slot] = if (own[slot] or equipped[slot]) == id then NONE else id :: number
	save(player)
	return equipped, loadouts
end

-- Puts a skin on every agent who can have it (one that just came out of a case).
function EquipService.everyone(_self, player: Player, id: unknown): (On?, { [string]: On }?)
	local equipped, loadouts = current(player)
	local slot = slotOf(player, id)
	if not equipped or not loadouts or not slot then
		return nil, nil
	end
	equipped[slot] = id :: number
	for _, own in loadouts do
		own[slot] = nil
	end
	save(player)
	return equipped, loadouts
end

-- Their locker shows this agent now.
function EquipService.agent(_self, player: Player, agent: unknown)
	local locker = DataService:locker(player)
	if locker and type(agent) == "string" and carried[agent] and locker.agent ~= agent then
		locker.agent = agent
		save(player)
	end
end

function EquipService.init(self)
	self.networker = Networker.server.new("EquipService", self, { self.ready, self.toggle, self.everyone, self.agent })
end

return EquipService
