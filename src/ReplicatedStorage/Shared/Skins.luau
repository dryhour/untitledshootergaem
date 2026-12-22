-- Skins: a weapon with a wrap on it, saved in a player's data as one number, weapon * 100 + wrap.
-- So never reuse or change the id of a weapon or of a wrap; new ones get the next number (wraps up to 99).
export type Wrap = { Name: string, Rarity: string, Material: string, Image: string, Knife: string, Rest: Color3?, Grip: boolean? }
export type Weapon = { Name: string, Model: string, Knife: boolean? }
export type Skin = { Name: string, Rarity: string, Weapon: Weapon?, Wrap: Wrap? }

local Skins = {}

-- Material: its MaterialVariant in the game place's MaterialService (in CaseSkins, all on Metal): renaming one there
-- means changing it here too. Image: that variant's ColorMap, for the menu.
-- Knife: the part of a knife it goes on, "Blade" or "Handle". What it covers on a gun is in WeaponModels.
-- Rest: the colour the parts it doesn't cover are given to match; without it they keep their own.
-- Grip: whether it covers a gun's grip too. Only to go against the rule: those without a Rest do, the others colour it.
Skins.Wraps = {
	[1] = { Name = "Green Camo", Rarity = "Common", Material = "GreenCamo", Image = "rbxassetid://128904746257003", Knife = "Handle" },
	[2] = { Name = "Black Camo", Rarity = "Common", Material = "BlackCamo", Image = "rbxassetid://109332329071235", Knife = "Handle" },
	[3] = { Name = "Red Camo", Rarity = "Rare", Material = "RedCamo", Image = "rbxassetid://133186357811158", Knife = "Handle" },
	[4] = { Name = "Hex Camo", Rarity = "Epic", Material = "HexCamo", Image = "rbxassetid://93960399246036", Knife = "Handle" },

	[5] = { Name = "Black Ice", Rarity = "Rare", Material = "Black Ice", Image = "rbxassetid://119869564222439", Knife = "Blade" },
	[6] = { Name = "Obsidian", Rarity = "Epic", Material = "Obsidian", Image = "rbxassetid://94491558899110", Knife = "Blade" },
	[7] = { Name = "Case Hardened", Rarity = "Legendary", Material = "Hardened", Image = "rbxassetid://119956303271875", Knife = "Blade" },

	[8] = { Name = "Carbon", Rarity = "Common", Material = "Carbon", Image = "rbxassetid://132906710007759", Knife = "Handle" },
	[9] = { Name = "White Arctic", Rarity = "Common", Material = "WhiteArctic", Image = "rbxassetid://74234859065492", Knife = "Handle", Rest = Color3.fromRGB(222, 230, 238) },
	[10] = { Name = "Jade Scales", Rarity = "Rare", Material = "JadeScales", Image = "rbxassetid://129208834460378", Knife = "Handle", Rest = Color3.fromRGB(22, 92, 74) },
	[11] = { Name = "Royal Night", Rarity = "Rare", Material = "RoyalNight", Image = "rbxassetid://110272581397227", Knife = "Handle", Rest = Color3.fromRGB(196, 156, 74) },
	[12] = { Name = "Crimson Circuit", Rarity = "Epic", Material = "CrimsonCircut", Image = "rbxassetid://114994012403285", Knife = "Blade", Rest = Color3.fromRGB(112, 18, 28) },
	[13] = { Name = "Violet Nebula", Rarity = "Epic", Material = "VioletNebula", Image = "rbxassetid://71803847398471", Knife = "Blade", Rest = Color3.fromRGB(84, 44, 140) },
	[14] = { Name = "Toxic Venom", Rarity = "Epic", Material = "ToxicVenom", Image = "rbxassetid://117317201257118", Knife = "Blade", Rest = Color3.fromRGB(74, 124, 30) },
	[15] = { Name = "Neon Glitch", Rarity = "Legendary", Material = "NeonGlitch", Image = "rbxassetid://76629635143078", Knife = "Blade", Rest = Color3.fromRGB(20, 150, 170) },
	[16] = { Name = "Molten Lava", Rarity = "Legendary", Material = "MoltenLava", Image = "rbxassetid://131468307002700", Knife = "Blade", Rest = Color3.fromRGB(150, 54, 16) },
} :: { [number]: Wrap }

-- The agents' guns (Agents), and the knives apart from the one everyone starts with (KnifeConfig).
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
} :: { [number]: Weapon }

Skins.KNIFE_SLOT = "Knife"

local KNIFE_RARITY = "Mythic" -- every knife's, whatever is on it

function Skins.id(weapon: number, wrap: number): number
	return weapon * 100 + wrap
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
	return if skin.Weapon.Knife then Skins.KNIFE_SLOT else tostring(id // 100)
end

Skins.ByModel = {} :: { [string]: number } -- weapons' ids

-- Every skin there is, by its id.
Skins.All = {
	[0] = { Name = "Developer Pistol", Rarity = "Common" }, -- the starter: not from a crate
} :: { [number]: Skin }

for weaponId, weapon in Skins.Weapons do
	Skins.ByModel[weapon.Model] = weaponId
	for wrapId, wrap in Skins.Wraps do
		Skins.All[Skins.id(weaponId, wrapId)] = {
			Name = `{wrap.Name} {weapon.Name}`,
			Rarity = if weapon.Knife then KNIFE_RARITY else wrap.Rarity,
			Weapon = weapon,
			Wrap = wrap,
		}
	end
end

return Skins
