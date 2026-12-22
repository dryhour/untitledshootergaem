-- The crates: what each costs and what can come out of it. Shown in the menu in this order.
-- To add a crate, add it to List. To add a kind of reward, add how it is shown to RewardTypes here and how it is
-- given to GRANT in CrateService.
local Rarities = require(script.Parent.Rarities)
local Skins = require(script.Parent.Skins)

-- Chance is in percent. It is both what players are shown and what the server rolls with.
export type Reward = { Type: string, Id: number, Chance: number }
export type Crate = {
	Id: string, -- saved in players' data: never change it
	Name: string,
	Description: string,
	Image: string, -- what the crate is wrapped in
	Color: Color3,
	Points: number, -- its price in Seige Points
	ProductId: number, -- its developer product, for buying it with Robux; 0 = not sold for Robux
	Guns: { number }, -- the guns its wraps come on (Skins.Weapons), each as likely as the others
	Wraps: { Drop }, -- how likely each wrap is (Skins.Wraps), on whichever gun
	Knives: Knives?, -- without it no knife can come out
	Rewards: { Reward }, -- everything that can come out, one by one: made below from the three above
}
export type Drop = { Id: number, Chance: number }
export type Knives = { Chance: number, Ids: { number } } -- the chance of any knife at all; which one, and in which of the crate's wraps, is equally likely
export type Shown = { Name: string, Weapon: string, Model: string, Wrap: Skins.Wrap, Rarity: Rarities.Rarity, Info: string }

local function wrap(id: number, chance: number): Drop
	return { Id = id, Chance = chance }
end

local GUNS = {}
local KNIVES = {}
for id, weapon in Skins.Weapons do
	table.insert(if weapon.Knife then KNIVES else GUNS, id)
end
table.sort(GUNS)
table.sort(KNIVES)

local CrateConfig = {}

-- TODO(owner): each ProductId is a developer product made in the Creator Dashboard. Leave them at 0 until
-- skins have been seen working in a real match: Roblox doesn't allow selling random items that do nothing.
CrateConfig.List = {
	{
		Id = "camo",
		Name = "CAMO CRATE",
		Description = "Field-issue patterns for every gun. No knives in this one.",
		Image = "rbxassetid://128904746257003",
		Color = Color3.fromRGB(122, 158, 92),
		Points = 500,
		ProductId = 0, -- TODO(owner)
		Guns = GUNS,
		Wraps = { wrap(1, 45), wrap(2, 30), wrap(3, 20), wrap(4, 5) },
		Rewards = {},
	},
	{
		Id = "classics",
		Name = "CLASSICS CRATE",
		Description = "Wraps from plain carbon to molten lava, and very rarely a knife.",
		Image = "rbxassetid://110272581397227",
		Color = Color3.fromRGB(96, 122, 224),
		Points = 1000,
		ProductId = 0, -- TODO(owner)
		Guns = GUNS,
		Wraps = {
			wrap(8, 23.7), wrap(9, 22),
			wrap(10, 16), wrap(11, 14),
			wrap(12, 9), wrap(13, 7), wrap(14, 5),
			wrap(15, 2), wrap(16, 1),
		},
		Knives = { Chance = 0.3, Ids = KNIVES },
		Rewards = {},
	},
	{
		Id = "hardened",
		Name = "HARDENED CRATE",
		Description = "Heat-treated steel, none of it common, and very rarely a knife.",
		Image = "rbxassetid://119956303271875",
		Color = Color3.fromRGB(222, 150, 70),
		Points = 1500,
		ProductId = 0, -- TODO(owner)
		Guns = GUNS,
		Wraps = { wrap(5, 59.4), wrap(6, 30), wrap(7, 10) },
		Knives = { Chance = 0.6, Ids = KNIVES },
		Rewards = {},
	},
} :: { Crate }

for _, crate in CrateConfig.List do
	local function add(weapon: number, wrapId: number, chance: number)
		table.insert(crate.Rewards, { Type = "skin", Id = Skins.id(weapon, wrapId), Chance = chance })
	end
	for _, drop in crate.Wraps do
		for _, gun in crate.Guns do
			add(gun, drop.Id, drop.Chance / #crate.Guns)
		end
	end
	local knives = crate.Knives
	if knives then
		for _, knife in knives.Ids do
			for _, drop in crate.Wraps do
				add(knife, drop.Id, knives.Chance / (#knives.Ids * #crate.Wraps))
			end
		end
	end
end

local RewardTypes: { [string]: (Reward) -> Shown } = {
	skin = function(reward)
		local skin = Skins.All[reward.Id]
		local weapon, on = skin.Weapon :: Skins.Weapon, skin.Wrap :: Skins.Wrap
		return {
			Name = on.Name,
			Weapon = weapon.Name,
			Model = weapon.Model,
			Wrap = on,
			Rarity = Rarities[skin.Rarity],
			Info = if weapon.Knife then "KNIFE" else "WEAPON SKIN",
		}
	end,
}

-- 45%, 1.33%, 0.0111%
function CrateConfig.percent(chance: number): string
	return `{string.format("%.3g", chance)}%`
end

-- What a reward is called and looks like.
function CrateConfig.describe(reward: Reward): Shown
	return RewardTypes[reward.Type](reward)
end

CrateConfig.ById = {} :: { [string]: Crate }
CrateConfig.ByProduct = {} :: { [number]: Crate }

-- A mistake in the list stops the menu here, rather than selling crates with the wrong odds on them.
for _, crate in CrateConfig.List do
	assert(not CrateConfig.ById[crate.Id], `Two crates are called {crate.Id}`)
	CrateConfig.ById[crate.Id] = crate
	if crate.ProductId ~= 0 then
		assert(not CrateConfig.ByProduct[crate.ProductId], `Two crates have the product {crate.ProductId}`)
		CrateConfig.ByProduct[crate.ProductId] = crate
	end
	local total = 0
	for _, reward in crate.Rewards do
		assert(reward.Chance > 0 and CrateConfig.describe(reward).Rarity, `{crate.Id} has a bad reward`)
		total += reward.Chance
	end
	assert(math.abs(total - 100) < 1e-6, `The chances in {crate.Id} add up to {total}, not 100`)
end

return CrateConfig
