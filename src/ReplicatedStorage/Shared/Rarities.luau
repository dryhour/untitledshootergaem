-- The rarity tiers, and how each looks. To add one: add it here, and name it in Skins.
export type Rarity = { Name: string, Order: number, Color: Color3, Glow: number }

local Rarities: { [string]: Rarity } = {
	-- Order: least rare first. Glow: how strong the light behind a revealed reward is, 0 to 1.
	Common = { Name = "COMMON", Order = 1, Color = Color3.fromRGB(176, 184, 196), Glow = 0.25 },
	Rare = { Name = "RARE", Order = 2, Color = Color3.fromRGB(77, 148, 255), Glow = 0.45 },
	Epic = { Name = "EPIC", Order = 3, Color = Color3.fromRGB(178, 92, 255), Glow = 0.65 },
	Legendary = { Name = "LEGENDARY", Order = 4, Color = Color3.fromRGB(255, 184, 51), Glow = 0.9 },
	Mythic = { Name = "MYTHIC", Order = 5, Color = Color3.fromRGB(255, 64, 84), Glow = 1 }, -- the knives
}

return Rarities
