-- The ranks' badges, from two pictures with twelve places each: Copper 3, 2 and 1, then Bronze, and so on. (Drawn in
-- art/ranks; src/sheets.py there makes the pictures.)
--   RankBadges.show(picture, index, division): puts a badge in an ImageLabel. `index` is the rank's in Ranks.List.
local SHEETS = { "rbxassetid://87291163969417", "rbxassetid://121200455488248" }
local CELL = Vector2.new(256, 341)
local ACROSS, EACH = 4, 12 -- places in a row, and in a picture

local RankBadges = {}

RankBadges.SHEETS = SHEETS
RankBadges.DIVIDED = 6 -- Copper to Diamond have a badge for each division; each rank after those has one

function RankBadges.show(picture: ImageLabel, index: number, division: number?)
	local place = if index <= RankBadges.DIVIDED then index * 3 - (division or 3) else RankBadges.DIVIDED * 2 + index - 1
	local on = place % EACH
	picture.Image = SHEETS[place // EACH + 1]
	picture.ImageRectSize = CELL
	picture.ImageRectOffset = CELL * Vector2.new(on % ACROSS, on // ACROSS)
end

return RankBadges
