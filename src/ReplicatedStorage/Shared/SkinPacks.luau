-- Which pack each wrap belongs to, for finding skins by it (Interface/Components/Crates/SkinFilters). In the order they are
-- offered. A new wrap goes in one of these, or in a pack of its own; until then it is in OTHER.
export type Pack = { Name: string, Wraps: { number } } -- by their ids in Skins.Wraps

local SkinPacks = { OTHER = "Other" }

SkinPacks.List = {
	{ Name = "Camo", Wraps = { 1, 2, 3, 4 } },
	{ Name = "Hardened", Wraps = { 5, 6, 7, 17, 18, 19, 20 } },
	{ Name = "Classics", Wraps = { 8, 9, 10, 11, 12, 13, 14, 15, 16 } },
	{ Name = "Colors", Wraps = { 21, 22, 23, 24, 25, 26, 27, 28, 29, 30 } },
	{ Name = "Wood", Wraps = { 31, 32, 33, 34, 35 } },
	{ Name = "Splatter", Wraps = { 36, 37, 38, 39 } },
	{ Name = "Dragon Scales", Wraps = { 40, 41, 42, 43, 44, 45, 46, 47, 48, 49 } },
	{ Name = "Waifus", Wraps = { 50, 51, 52, 53, 54, 55, 56, 57, 58, 59 } },
} :: { Pack }

local of: { [number]: string } = {}
for _, pack in SkinPacks.List do
	for _, wrap in pack.Wraps do
		assert(not of[wrap], `The wrap {wrap} is in two packs`)
		of[wrap] = pack.Name
	end
end

-- The name of the pack a wrap is in.
function SkinPacks.of(wrap: number): string
	return of[wrap] or SkinPacks.OTHER
end

return SkinPacks
