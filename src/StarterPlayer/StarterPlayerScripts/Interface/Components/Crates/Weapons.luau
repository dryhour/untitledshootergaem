-- What the locker says about the weapons skins go on: a shorter name, which column it is in, and who carry it.
-- Weapons.reward(id) is a skin as WeaponView shows it, the same table each time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents")) :: any
local Config = require(Shared:WaitForChild("CrateConfig")) :: any
local Skins = require(Shared:WaitForChild("Skins")) :: any

local Weapons = {}

local MAKERS = { "Charlie and Satina ", "Klobb ", "Forge Tac ", "Bloxxing ", "Hawk & Little " } -- left out of the names
local GROUPS = { -- by the Kind the agents' guns have
	Pistol = "PISTOLS",
	["Machine Pistol"] = "PISTOLS",
	Rifle = "RIFLES",
	["Heavy Rifle"] = "RIFLES",
	["Battle Rifle"] = "RIFLES",
	SMG = "RIFLES",
	Shotgun = "SHOTGUNS",
}
Weapons.Columns = { { "PISTOLS" }, { "RIFLES" }, { "SHOTGUNS", "HEAVY" }, { "KNIFE" } } -- any other Kind is HEAVY
Weapons.PlainKnife = "Default" -- the knife they have without a skin, in WeaponModels

local kinds: { [string]: string } = {}
local users: { [string]: { any } } = {}
for _, id in Agents.Order do
	for _, gun in Agents.All[id].Guns do
		kinds[gun.Gun] = gun.Kind
		users[gun.Gun] = users[gun.Gun] or {}
		table.insert(users[gun.Gun], Agents.All[id])
	end
end

function Weapons.short(name: string): string
	for _, maker in MAKERS do
		if string.sub(name, 1, #maker) == maker then
			return string.sub(name, #maker + 1)
		end
	end
	return name
end

function Weapons.group(model: string): string
	return GROUPS[kinds[model]] or "HEAVY"
end

-- The agents who carry a gun.
function Weapons.users(model: string): { any }
	return users[model] or {}
end

local rewards: { [number]: any } = {}
function Weapons.reward(id: number): any
	local reward = rewards[id]
	if not reward then
		reward = Config.describe({ Type = "skin", Id = id, Chance = 0 }, table.find(Skins.Conditions, Skins.All[id].Condition))
		rewards[id] = reward
	end
	return reward
end

return Weapons
