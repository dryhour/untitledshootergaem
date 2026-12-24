-- Skins: a weapon with a wrap on it, in one of three conditions, saved in a player's data as one number:
-- (condition - 1) * 100000 + weapon * 100 + wrap. So never reuse or change the id of a weapon, a wrap or a condition;
-- new ones get the next number (wraps up to 99, weapons up to 999).
export type Wrap = { Name: string, Rarity: string, Material: string, Image: string, Knife: string, Rest: Color3?, Grip: boolean?, KnifeOnly: boolean? }
export type Weapon = { Name: string, Model: string, Knife: boolean?, Plain: boolean? }
export type Skin = { Name: string, Rarity: string, Weapon: Weapon?, Wrap: Wrap?, Condition: Condition? }
-- How worn a skin is. Chance: in percent, of any skin out of a crate. Material: what is added to the name of the wrap's
-- material: those are copies with a scratched NormalMap, made by tools/skinwear.py (run it after adding a wrap).
export type Condition = { Name: string, Chance: number, Material: string }
export type Counts = { [string]: number } -- how many of each skin someone has, by its id as text

local Skins = {}

-- Material: its MaterialVariant in the game place's MaterialService (in CaseSkins, all on Metal): renaming one there
-- means changing it here too. Image: that variant's ColorMap, for the menu.
-- Knife: the part of a knife it goes on, "Blade" or "Handle". What it covers on a gun is in WeaponModels.
-- Rest: the colour the parts it doesn't cover are given to match; without it they keep their own.
-- Grip: whether it covers a gun's grip too. Only to go against the rule: those without a Rest do, the others colour it.
-- KnifeOnly: crates only give it on knives. The case hardened ones; guns that already have one keep it.
Skins.Wraps = {
	[1] = { Name = "Green Camo", Rarity = "Common", Material = "GreenCamo", Image = "rbxassetid://128904746257003", Knife = "Handle" },
	[2] = { Name = "Black Camo", Rarity = "Common", Material = "BlackCamo", Image = "rbxassetid://109332329071235", Knife = "Handle" },
	[3] = { Name = "Red Camo", Rarity = "Rare", Material = "RedCamo", Image = "rbxassetid://133186357811158", Knife = "Handle" },
	[4] = { Name = "Hex Camo", Rarity = "Epic", Material = "HexCamo", Image = "rbxassetid://93960399246036", Knife = "Handle" },

	[5] = { Name = "Black Ice", Rarity = "Rare", Material = "Black Ice", Image = "rbxassetid://119869564222439", Knife = "Blade", KnifeOnly = true },
	[6] = { Name = "Obsidian", Rarity = "Epic", Material = "Obsidian", Image = "rbxassetid://94491558899110", Knife = "Blade", KnifeOnly = true },
	[7] = { Name = "Case Hardened", Rarity = "Legendary", Material = "Hardened", Image = "rbxassetid://119956303271875", Knife = "Blade", KnifeOnly = true },

	[8] = { Name = "Carbon", Rarity = "Common", Material = "Carbon", Image = "rbxassetid://132906710007759", Knife = "Handle" },
	[9] = { Name = "White Arctic", Rarity = "Common", Material = "WhiteArctic", Image = "rbxassetid://74234859065492", Knife = "Handle", Rest = Color3.fromRGB(222, 230, 238) },
	[10] = { Name = "Jade Scales", Rarity = "Rare", Material = "JadeScales", Image = "rbxassetid://129208834460378", Knife = "Handle", Rest = Color3.fromRGB(22, 92, 74) },
	[11] = { Name = "Royal Night", Rarity = "Rare", Material = "RoyalNight", Image = "rbxassetid://110272581397227", Knife = "Handle", Rest = Color3.fromRGB(196, 156, 74) },
	[12] = { Name = "Crimson Circuit", Rarity = "Epic", Material = "CrimsonCircut", Image = "rbxassetid://114994012403285", Knife = "Blade", Rest = Color3.fromRGB(112, 18, 28) },
	[13] = { Name = "Violet Nebula", Rarity = "Epic", Material = "VioletNebula", Image = "rbxassetid://71803847398471", Knife = "Blade", Rest = Color3.fromRGB(84, 44, 140) },
	[14] = { Name = "Toxic Venom", Rarity = "Epic", Material = "ToxicVenom", Image = "rbxassetid://117317201257118", Knife = "Blade", Rest = Color3.fromRGB(74, 124, 30) },
	[15] = { Name = "Neon Glitch", Rarity = "Legendary", Material = "NeonGlitch", Image = "rbxassetid://76629635143078", Knife = "Blade", Rest = Color3.fromRGB(20, 150, 170) },
	[16] = { Name = "Molten Lava", Rarity = "Legendary", Material = "MoltenLava", Image = "rbxassetid://131468307002700", Knife = "Blade", Rest = Color3.fromRGB(150, 54, 16) },

	[17] = { Name = "Sapphire", Rarity = "Legendary", Material = "Sapphire", Image = "rbxassetid://125101038675781", Knife = "Blade", KnifeOnly = true },
	[18] = { Name = "Red Lava", Rarity = "Legendary", Material = "Red Lava", Image = "rbxassetid://83685288183802", Knife = "Blade", KnifeOnly = true },
	[19] = { Name = "Amber Hardened", Rarity = "Legendary", Material = "Amber Hardened", Image = "rbxassetid://77751362946566", Knife = "Blade", KnifeOnly = true },
	[20] = { Name = "Nuclear Rocks", Rarity = "Legendary", Material = "Nuclear Rocks", Image = "rbxassetid://91772144092753", Knife = "Blade", KnifeOnly = true },

	[21] = { Name = "Red", Rarity = "Common", Material = "Red", Image = "rbxassetid://79236674470704", Knife = "Blade" },
	[22] = { Name = "Blue", Rarity = "Common", Material = "Blue", Image = "rbxassetid://81092274781620", Knife = "Blade" },
	[23] = { Name = "Green", Rarity = "Common", Material = "Green", Image = "rbxassetid://129079497309393", Knife = "Blade" },
	[24] = { Name = "Purple", Rarity = "Common", Material = "Purple", Image = "rbxassetid://107773244041943", Knife = "Blade" },
	[25] = { Name = "Yellow", Rarity = "Common", Material = "Yellow", Image = "rbxassetid://115726097230329", Knife = "Blade" },
	[26] = { Name = "Orange", Rarity = "Common", Material = "Orange", Image = "rbxassetid://91549997335808", Knife = "Blade" },
	[27] = { Name = "Pink", Rarity = "Common", Material = "Pink", Image = "rbxassetid://70862705515642", Knife = "Blade" },
	[28] = { Name = "Cyan", Rarity = "Common", Material = "Cyan", Image = "rbxassetid://92674120466147", Knife = "Blade" },
	[29] = { Name = "White", Rarity = "Common", Material = "White", Image = "rbxassetid://115052054896462", Knife = "Blade" },
	[30] = { Name = "Black", Rarity = "Common", Material = "Black", Image = "rbxassetid://122613511795915", Knife = "Blade" },

	[31] = { Name = "Classic Walnut", Rarity = "Common", Material = "Classic Walnut", Image = "rbxassetid://108084690016368", Knife = "Handle" },
	[32] = { Name = "Dark Oak", Rarity = "Common", Material = "Dark Oak", Image = "rbxassetid://131830668723029", Knife = "Handle" },
	[33] = { Name = "Scarlet Mahogany", Rarity = "Rare", Material = "Scarlet Mahogany", Image = "rbxassetid://100138982669007", Knife = "Handle" },
	[34] = { Name = "Golden Maple", Rarity = "Rare", Material = "Golden Maple", Image = "rbxassetid://80646037313731", Knife = "Handle" },
	[35] = { Name = "Royal Burl", Rarity = "Epic", Material = "Royal Burl", Image = "rbxassetid://90901891403003", Knife = "Handle" },

	[36] = { Name = "Arctic Spill", Rarity = "Rare", Material = "Arctic Spill", Image = "rbxassetid://116419096289465", Knife = "Blade", Rest = Color3.fromRGB(70, 80, 92) },
	[37] = { Name = "Sunset Burst", Rarity = "Rare", Material = "Sunset Burst", Image = "rbxassetid://83558229549597", Knife = "Blade", Rest = Color3.fromRGB(130, 30, 16) },
	[38] = { Name = "Acid Splash", Rarity = "Epic", Material = "Acid Splash", Image = "rbxassetid://120509744469968", Knife = "Blade", Rest = Color3.fromRGB(24, 64, 28) },
	[39] = { Name = "Neon Drip", Rarity = "Legendary", Material = "Neon Drip", Image = "rbxassetid://96285826314860", Knife = "Blade", Rest = Color3.fromRGB(44, 12, 70) },
} :: { [number]: Wrap }

-- The agents' guns (Agents), and the knives (KnifeConfig). Plain: the knife everyone starts with. A skin for it is worth
-- what its wrap is, and comes out of crates as the guns' do; only the other knives are rare finds in themselves.
-- Model: its name in Assets.Models.Guns or Knives, and in WeaponModels.
Skins.Weapons = {
	[1] = { Name = "Charlie and Satina USP .45", Model = "Charlie and Satina USP .45" },
	[2] = { Name = "Klobb M4-A1 Tactical", Model = "Klobb M4-A1 TACTICAL" },
	[3] = { Name = "U-100 MK II", Model = "U-100 MK II" },
	[4] = { Name = "Klobb M1911", Model = "Klobb M1911" },
	[5] = { Name = "M1014", Model = "M1014" },
	[6] = { Name = "Forge Tac SCAR H", Model = "Forge Tac SCAR H" },
	[7] = { Name = "Bloxxing Hi-Power", Model = "Bloxxing Hi-Power" },
	[8] = { Name = "Bloxchester 1894", Model = "Bloxchester 1894" },
	[9] = { Name = "Kalash-200", Model = "Kalash-200" },
	[10] = { Name = "Hawk & Little P226", Model = "Hawk & Little P226" },
	[11] = { Name = "1887", Model = "1887" },
	[12] = { Name = "C8-Tactical", Model = "C8-Tactical" },
	[13] = { Name = "Tecci", Model = "Tecci" },
	[14] = { Name = "E22", Model = "E22" },
	[15] = { Name = "AWPer", Model = "AWPer" },

	[101] = { Name = "Skeleton Knife", Model = "Skeleton", Knife = true },
	[102] = { Name = "T-Dagger", Model = "TDagger", Knife = true },
	[103] = { Name = "Karambit", Model = "Karambit", Knife = true },
	[104] = { Name = "Default Knife", Model = "Default", Knife = true, Plain = true },
	[105] = { Name = "Combat Knife", Model = "Combat", Knife = true },
	[106] = { Name = "Butterfly Knife", Model = "Butterfly", Knife = true },
} :: { [number]: Weapon }

Skins.KNIFE_SLOT = "Knife"

Skins.Conditions = {
	[1] = { Name = "Fine", Chance = 20, Material = "" },
	[2] = { Name = "Worn", Chance = 45, Material = " Worn" },
	[3] = { Name = "Damaged", Chance = 35, Material = " Damaged" },
} :: { [number]: Condition }

local CONDITION = 100000 -- what a condition is worth in an id

local KNIFE_RARITY = "Mythic" -- every knife's but the plain one's, whatever is on it

-- Without a condition: fine.
function Skins.id(weapon: number, wrap: number, condition: number?): number
	return ((condition or 1) - 1) * CONDITION + weapon * 100 + wrap
end

-- The same skin in that condition.
function Skins.inCondition(id: number, condition: number): number
	return (condition - 1) * CONDITION + id % CONDITION
end

-- The condition for a number from 0 up to 100.
function Skins.rollCondition(roll: number): number
	for condition, each in Skins.Conditions do
		roll -= each.Chance
		if roll < 0 then
			return condition
		end
	end
	return #Skins.Conditions
end

-- What someone has out of their saved data, which used to be a list with an id for each copy.
function Skins.counts(saved: any): Counts
	local counts = {}
	if type(saved) == "table" then
		for key, value in saved do
			if type(key) == "number" then
				counts[tostring(value)] = (counts[tostring(value)] or 0) + 1
			else
				counts[key] = value
			end
		end
	end
	return counts
end

-- Whether a wrap covers a part of a weapon, by what WeaponModels says the part is. The menu and the matches both ask this.
function Skins.covers(wrap: Wrap, what: string?): boolean
	if what == "Grip" then
		return if wrap.Grip ~= nil then wrap.Grip else wrap.Rest == nil
	end
	return what == "Wrap" or what == wrap.Knife
end

-- What a skin takes the place on, of which only one can be on at a time: its gun's id (as text), or the knife.
-- Nil for one that can't be put on.
function Skins.slot(id: number): string?
	local skin = Skins.All[id]
	if not skin or not skin.Weapon then
		return nil
	end
	return if skin.Weapon.Knife then Skins.KNIFE_SLOT else tostring(id % CONDITION // 100)
end

Skins.ByModel = {} :: { [string]: number } -- weapons' ids

-- Every skin there is, by its id. There are over two thousand, so each is made the first time it is asked for, and kept.
-- (So looping over this only goes through those asked for already: loop over Weapons, Wraps and Conditions instead.)
Skins.All = (setmetatable({
	[0] = { Name = "Developer Pistol", Rarity = "Common" }, -- the starter: not from a crate
} :: { [number]: Skin }, {
	__index = function(all: any, id: any): Skin?
		if type(id) ~= "number" then
			return nil
		end
		local condition = Skins.Conditions[id // CONDITION + 1]
		local weapon = Skins.Weapons[id % CONDITION // 100]
		local wrap = Skins.Wraps[id % 100]
		if not condition or not weapon or not wrap then
			return nil
		end
		local skin: Skin = {
			Name = `{condition.Name} {wrap.Name} {weapon.Name}`,
			Rarity = if weapon.Knife and not weapon.Plain then KNIFE_RARITY else wrap.Rarity,
			Weapon = weapon,
			Wrap = wrap,
			Condition = condition,
		}
		rawset(all, id, skin)
		return skin
	end,
}) :: any) :: { [number]: Skin }

for weaponId, weapon in Skins.Weapons do
	Skins.ByModel[weapon.Model] = weaponId
end

return Skins
