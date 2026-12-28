-- A button that is a picture, with its name over the foot of it: the modes, CASES and LOCKER on the home page, and the modes
-- on PLAY.
--   Tile.new({ id, name, note (small), noteColor, over (the note is over the name, not under it), line (in place of the
--     note, which goes in the corner; and all of it on the left), picture, color (behind a picture that isn't cropped) })
--   tile.fit(size, words, small): how big it is, and how big its name; tile.pick(on): the white line round the one that is picked.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local Tile = {}

local RIM = 3
local PALE = Color3.fromRGB(223, 226, 231)
local BLACK = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)

function Tile.new(info: any)
	local left = info.line ~= nil
	local side = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	local name = Kit.text(28, { Name = "Label", Text = info.name, TextXAlignment = side, AnchorPoint = Vector2.new(0, 1), ZIndex = 4 })
	name.FontFace = BLACK
	local note = Kit.text(15, { Name = "Note", Text = info.note or "", TextColor3 = info.noteColor or PALE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(0, 1), ZIndex = 4 })
	local line = Kit.text(15, { Name = "Line", Text = info.line or "", TextColor3 = PALE, Visible = left, AnchorPoint = Vector2.new(0, 1), ZIndex = 4 })
	line.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Medium)
	local picture = New "ImageLabel" {
		Name = "Picture",
		Image = info.picture or "",
		ScaleType = if info.color then Enum.ScaleType.Fit else Enum.ScaleType.Crop,
		Size = scale(1, 1),
		ZIndex = 2,
	}
	local edge, rim = Kit.rim(RIM)
	local place, button = Kit.pressable(info.id or "Tile", {
		BackgroundColor3 = if info.color then Parts.White else Parts.Black,
		BackgroundTransparency = if info.color then 0 else 0.45,
		ClipsDescendants = true,
		New "UIGradient" { Rotation = 60, Color = ColorSequence.new(info.color or Parts.White, if info.color then Color3.fromRGB(18, 19, 24) else Parts.White) },
		picture,
		Kit.rise(0.3, 0.84),
		Kit.marks(11),
		name,
		note,
		line,
		edge,
	})
	if left then -- the words are on the left: dark there too
		New "Frame" { Name = "Left", Size = scale(1, 1), BackgroundColor3 = Kit.Night, ZIndex = 3, Parent = button, New "UIGradient" { Transparency = Parts.fade(0, 0.25, 0.75, 1, 1, 1) } }
	end
	local tile = { frame = place, button = button, note = note, name = name }

	function tile.fit(size: Vector2, words: number, small: boolean)
		place.Size = offset(math.floor(size.X), math.floor(size.Y))
		rim.Thickness = if small then 2 else RIM
		local pad, less = if small then 10 else 20, if small then 10 else 14
		local foot = if small then 8 else 16
		local across = UDim2.new(1, -pad * 2, 0, less + 4)
		name.TextSize, note.TextSize, line.TextSize = words, less, less
		name.Size, note.Size, line.Size = UDim2.new(1, -pad * 2, 0, words), across, across
		local under = left or info.note ~= nil and not info.over
		note.Position = UDim2.new(0, pad, 1, if info.over then -foot - words - 2 else -foot)
		line.Position = UDim2.new(0, pad, 1, -foot)
		name.Position = UDim2.new(0, pad, 1, if under then -foot - less - 8 else -foot + 2)
		if info.color then
			picture.Position, picture.Size = scale(0.04, 0.05), scale(0.92, if small then 0.66 else 0.72)
		end
	end
	function tile.pick(on: boolean)
		rim.Color = if on then Parts.White else Parts.Line
		rim.Transparency = if on then 0 else Kit.Faint
	end
	return tile
end

return Tile
