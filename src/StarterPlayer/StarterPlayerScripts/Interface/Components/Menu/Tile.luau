-- A big button with a picture and a checkered footer: the modes, CASES and LOCKER on the home page, and the modes on PLAY.
--   Tile.new({ name, note, noteColor, line (small, under the name), picture, whole (the picture isn't cropped) })
--   tile.fit(size, foot, words): how big it is, how high its footer, and how big its name
--   tile.pick(on): the white line round the one that is picked.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local Tile = {}

local RIM = 4
local LINED = 40 -- a lower footer only has the name

function Tile.new(info: any)
	local name = Kit.text(28, { Name = "Label", Text = info.name })
	local note = Kit.text(16, {
		Name = "Note",
		Text = info.note or "",
		TextColor3 = info.noteColor or Color3.fromRGB(214, 217, 222),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local line = Kit.text(15, { Name = "Line", Text = info.line or "", TextColor3 = Color3.fromRGB(211, 214, 219), Visible = info.line ~= nil })
	line.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)
	local foot = Kit.foot(60)
	New "UIPadding" { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), Parent = Kit.holder("Words", { Size = scale(1, 1), Parent = foot, name, note, line }) }
	local picture = New "ImageLabel" {
		Name = "Picture",
		Image = info.picture or "",
		ScaleType = if info.whole then Enum.ScaleType.Fit else Enum.ScaleType.Crop,
		ZIndex = 2,
	}
	local edge, rim = Kit.rim(RIM)
	local place, button = Kit.pressable(info.id or "Tile", {
		BackgroundTransparency = 0.45,
		ClipsDescendants = true,
		picture,
		foot,
		Kit.marks(10),
		edge,
	})
	if info.whole then
		Parts.cardGlow(1.1).Parent = button
	end
	local tile = { frame = place, button = button, note = note, name = name }

	function tile.fit(size: Vector2, high: number, words: number)
		place.Size = offset(math.floor(size.X), math.floor(size.Y))
		foot.Size = UDim2.new(1, 0, 0, high)
		local space = if info.whole then 14 else RIM
		picture.Position = offset(space, space)
		picture.Size = UDim2.new(1, -space * 2, 1, -high - space - (if info.whole then 8 else 0))
		name.TextSize, note.TextSize = words, math.clamp(math.round(words * 0.6), 13, 19)
		line.Visible = info.line ~= nil and high >= LINED
		name.Size, name.Position = scale(1, 1), scale(0, 0)
		if line.Visible then
			name.Size, name.Position = scale(0.8, 0.56), scale(0, 0.06)
			line.Size, line.Position = scale(0.86, 0.36), scale(0, 0.54)
			line.TextSize = math.clamp(math.round(words * 0.62), 13, 17)
		end
	end
	function tile.pick(on: boolean)
		rim.Color = if on then Parts.White else Parts.Line
		rim.Transparency = if on then 0 else 0.5
	end
	return tile
end

return Tile
