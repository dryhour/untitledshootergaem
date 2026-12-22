-- Which of their skins a player has on: one for each gun, and one knife. Saved with the rest of their data; the game
-- place reads it from there when they arrive (its SkinService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Skins = require(ReplicatedStorage.Shared.Skins)
local DataService = require(script.Parent.DataService)

local SAVE_AFTER = 3 -- seconds after the last change

local EquipService = {}

local changes: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- What they have on, without what they no longer own (sold, or up for sale).
local function current(player: Player): { [string]: number }?
	local skins, equipped = DataService:skins(player), DataService:equipped(player)
	if not skins or not equipped then
		return nil
	end
	for slot, id in equipped do
		if not table.find(skins, id) then
			equipped[slot] = nil
		end
	end
	return equipped
end

-- Their skins (one entry for each copy), and which are on, by Skins.slot.
function EquipService.ready(_self, player: Player): ({ number }?, { [string]: number }?)
	return DataService:skins(player), current(player)
end

-- Puts a skin on what it is for, or takes it off if it is on. Returns what is on now, or nothing if it can't be done.
function EquipService.toggle(_self, player: Player, id: unknown): { [string]: number }?
	local equipped, skins = current(player), DataService:skins(player)
	if not equipped or not skins or type(id) ~= "number" or not table.find(skins, id) then
		return nil
	end
	local slot = Skins.slot(id)
	if not slot then
		return nil
	end
	equipped[slot] = if equipped[slot] == id then nil else id
	local count = (changes[player] or 0) + 1
	changes[player] = count
	task.delay(SAVE_AFTER, function()
		if changes[player] == count then -- (leaving saves it too)
			DataService:saveNow(player)
		end
	end)
	return equipped
end

function EquipService.init(self)
	self.networker = Networker.server.new("EquipService", self, { self.ready, self.toggle })
end

return EquipService
