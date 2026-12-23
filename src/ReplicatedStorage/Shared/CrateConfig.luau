-- The crates: what each costs and what can come out of it. Shown in the menu in this order.
-- To add a crate, add it to List. To add a kind of reward, add how it is shown to RewardTypes here and how it is
-- given to GRANT in CrateService.
local Rarities = require(script.Parent.Rarities)
local Skins = require(script.Parent.Skins)

-- Chance is in percent. It is both what players are shown and what the server rolls with. A skin's is for all its
-- conditions together: which one it has is rolled after (Skins.Conditions).
export type Reward = { Type: string, Id: number, Chance: number }
export type Crate = {
	Id: string, -- saved in players' data: never change it, whatever the crate is called now
	Name: string,
	Description: string,
	Image: string, -- what the crate is wrapped in
	Color: Color3,
	Points: number, -- its price in Seige Points
	ProductId: number, -- its developer product, for buying it with Robux; 0 = not sold for Robux
	Guns: { number }, -- the guns its wraps come on, and the default knife (Skins.Weapons), each as likely as the others
	Wraps: { Drop }, -- how likely each wrap is (Skins.Wraps), on whichever gun
	Knives: Knives?, -- without it no knife can come out
	Rewards: { Reward }, -- everything that can come out, one by one: made below from the three above
}
export type Drop = { Id: number, Chance: number }
-- The chance of any knife at all. Which one, and in which wrap, is equally likely: the crate's own Wraps and these, which are only for knives.
export type Knives = { Chance: number, Ids: { number }, Wraps: { number } }
export type Shown = { Name: string, Weapon: string, Model: string, Wrap: Skins.Wrap, Rarity: Rarities.Rarity, Info: string, Condition: Skins.Condition? }

local function wrap(id: number, chance: number): Drop
	return { Id = id, Chance = chance }
end

local KNIFE_CHANCE = 0.7 -- of any knife, the same in every crate. Changing it, change the common wraps to suit: each crate adds up to 100

local GUNS = {}
local KNIVES = {}
for id, weapon in Skins.Weapons do
	table.insert(if weapon.Knife and not weapon.Plain then KNIVES else GUNS, id)
end
table.sort(GUNS)
table.sort(KNIVES)

local CrateConfig = {
	Announced = { Mythic = true } :: { [string]: boolean }, -- the rarities every server's chat is told about: the knives
	AnnounceAfter = 7, -- seconds after opening, when the menu has shown it to the player themselves
}

-- TODO(owner): each ProductId is a developer product made in the Creator Dashboard. Leave them at 0 until
-- skins have been seen working in a real match: Roblox doesn't allow selling random items that do nothing.
CrateConfig.List = {
	{
		Id = "camo",
		Name = "CASE 1",
		Description = "Camo, walnut and splatter. Its rare knives can be Case Hardened or Amber Hardened.",
		Image = "rbxassetid://77751362946566",
		Color = Color3.fromRGB(222, 150, 70),
		Points = 500,
		ProductId = 0, -- TODO(owner)
		Guns = GUNS,
		Wraps = {
			wrap(1, 65.6 / 6), wrap(2, 65.6 / 6), wrap(21, 65.6 / 6), wrap(23, 65.6 / 6), wrap(30, 65.6 / 6), wrap(31, 65.6 / 6), -- common
			wrap(3, 8), wrap(33, 8), wrap(36, 8), -- rare
			wrap(4, 4), wrap(38, 4), -- epic
			wrap(39, 1.7), -- legendary
		},
		Knives = { Chance = KNIFE_CHANCE, Ids = KNIVES, Wraps = { 7, 19 } },
		Rewards = {},
	},
	{
		Id = "classics",
		Name = "CASE 2",
		Description = "Carbon, scales and molten lava. Its rare knives can be Red Lava or Nuclear Rocks.",
		Image = "rbxassetid://83685288183802",
		Color = Color3.fromRGB(196, 62, 52),
		Points = 1000,
		ProductId = 0, -- TODO(owner)
		Guns = GUNS,
		Wraps = {
			wrap(8, 12.94), wrap(22, 12.94), wrap(26, 12.94), wrap(28, 12.94), wrap(32, 12.94), -- common
			wrap(10, 11), wrap(34, 11), -- rare
			wrap(14, 5), wrap(35, 5), -- epic
			wrap(16, 2.6), -- legendary
		},
		Knives = { Chance = KNIFE_CHANCE, Ids = KNIVES, Wraps = { 18, 20 } },
		Rewards = {},
	},
	{
		Id = "hardened",
		Name = "CASE 3",
		Description = "Neon, nebula and arctic white. Its rare knives can be Sapphire, Obsidian or Black Ice.",
		Image = "rbxassetid://125101038675781",
		Color = Color3.fromRGB(74, 122, 224),
		Points = 1500,
		ProductId = 0, -- TODO(owner)
		Guns = GUNS,
		Wraps = {
			wrap(9, 11.98), wrap(24, 11.98), wrap(25, 11.98), wrap(27, 11.98), wrap(29, 11.98), -- common
			wrap(11, 11.5), wrap(37, 11.5), -- rare
			wrap(12, 6.5), wrap(13, 6.5), -- epic
			wrap(15, 3.4), -- legendary
		},
		Knives = { Chance = KNIFE_CHANCE, Ids = KNIVES, Wraps = { 17, 6, 5 } },
		Rewards = {},
	},
} :: { Crate }

-- The chance of one knife in one wrap.
function CrateConfig.knifeChance(crate: Crate): number
	local knives = crate.Knives
	return if knives then knives.Chance / (#knives.Ids * (#crate.Wraps + #knives.Wraps)) else 0
end

for _, crate in CrateConfig.List do
	local function add(weapon: number, wrapId: number, chance: number)
		table.insert(crate.Rewards, { Type = "skin", Id = Skins.id(weapon, wrapId), Chance = chance })
	end
	for _, drop in crate.Wraps do
		assert(not Skins.Wraps[drop.Id].KnifeOnly, `{crate.Id} has the wrap {drop.Id} on guns, and it is only for knives`)
		for _, gun in crate.Guns do
			add(gun, drop.Id, drop.Chance / #crate.Guns)
		end
	end
	local knives = crate.Knives
	if knives then
		for _, knife in knives.Ids do
			for _, drop in crate.Wraps do
				add(knife, drop.Id, CrateConfig.knifeChance(crate))
			end
			for _, id in knives.Wraps do
				add(knife, id, CrateConfig.knifeChance(crate))
			end
		end
	end
end

local RewardTypes: { [string]: (Reward, number?) -> Shown } = {
	skin = function(reward, condition)
		local skin = Skins.All[reward.Id]
		local weapon, on = skin.Weapon :: Skins.Weapon, skin.Wrap :: Skins.Wrap
		return {
			Name = on.Name,
			Weapon = weapon.Name,
			Model = weapon.Model,
			Wrap = on,
			Rarity = Rarities[skin.Rarity],
			Info = if weapon.Plain then "KNIFE SKIN" elseif weapon.Knife then "KNIFE" else "WEAPON SKIN",
			Condition = if condition then Skins.Conditions[condition] else nil,
		}
	end,
}

-- 45%, 1.33%, 0.0111%
function CrateConfig.percent(chance: number): string
	return `{string.format("%.3g", chance)}%`
end

-- What a reward is called and looks like, in one of Skins.Conditions if it is given.
function CrateConfig.describe(reward: Reward, condition: number?): Shown
	return RewardTypes[reward.Type](reward, condition)
end

-- The chance of a reward in that condition.
function CrateConfig.chanceIn(reward: Reward, condition: number): number
	return reward.Chance * Skins.Conditions[condition].Chance / 100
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

local conditions = 0
for _, condition in Skins.Conditions do
	conditions += condition.Chance
end
assert(conditions == 100, `The chances of the conditions add up to {conditions}, not 100`)

return CrateConfig
