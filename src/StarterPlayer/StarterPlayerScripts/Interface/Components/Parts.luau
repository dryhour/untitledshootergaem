-- What the HUD's and the shop's components share: fonts, pictures, and the little pieces that come up again and again.
local New = require(script.Parent.New)

local Parts = {}

local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
Parts.Bold = Font.new(GOTHAM, Enum.FontWeight.Bold)
Parts.MediumItalic = Font.new(GOTHAM, Enum.FontWeight.Medium, Enum.FontStyle.Italic)
Parts.SemiBoldItalic = Font.new(GOTHAM, Enum.FontWeight.SemiBold, Enum.FontStyle.Italic)
Parts.Roboto = Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Bold)
Parts.KeyFont = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)

Parts.Black = Color3.new(0, 0, 0)
Parts.White = Color3.new(1, 1, 1)
Parts.Line = Color3.fromRGB(214, 217, 222) -- the shop's strokes
Parts.Muted = Color3.fromRGB(125, 129, 137)

local GLOW = "rbxassetid://6673021984"
local DOTS = "rbxassetid://12516780409"
local TRIM = "rbxassetid://12364106853"

-- A gradient's transparency: time, value, time, value, ...
function Parts.fade(...: number): NumberSequence
	local values = { ... }
	local points = {}
	for i = 1, #values, 2 do
		table.insert(points, NumberSequenceKeypoint.new(values[i], values[i + 1]))
	end
	return NumberSequence.new(points)
end
local fade = Parts.fade

-- Only there in the middle: the gradient of the shop's strokes.
Parts.Middle = fade(0, 1, 0.4993, 0.7377, 1, 1)

function Parts.aspect(ratio: number?): UIAspectRatioConstraint
	return New "UIAspectRatioConstraint" { AspectRatio = ratio or 1 }
end

function Parts.scale(scale: number?): UIScale
	return New "UIScale" { Scale = scale or 1 }
end

-- Padding by scale: left, right, top, bottom.
function Parts.padding(left: number, right: number, top: number, bottom: number): UIPadding
	return New "UIPadding" {
		PaddingLeft = UDim.new(left, 0),
		PaddingRight = UDim.new(right, 0),
		PaddingTop = UDim.new(top, 0),
		PaddingBottom = UDim.new(bottom, 0),
	}
end

-- A sharp-cornered outline whose thickness goes with the size of what it is on. `spec` adds to it.
function Parts.outline(thickness: number, spec: { [any]: any }): UIStroke
	spec.Thickness = thickness
	spec.Color = spec.Color or Parts.White
	spec.LineJoinMode = Enum.LineJoinMode.Miter
	spec.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	return New "UIStroke" (spec)
end

-- The thin outline of the shop's cards.
function Parts.cardStroke(transparency: number, gradient: UIGradient?): UIStroke
	return New "UIStroke" {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Center,
		Color = Parts.Line,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Thickness = 3,
		Transparency = transparency,
		gradient,
	}
end

-- The soft light over a shop card, `scale` times its usual size.
function Parts.cardGlow(scale: number?): ImageLabel
	return New "ImageLabel" {
		Name = "Glow",
		Image = GLOW,
		ImageTransparency = 0.9,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 2),
		ZIndex = 5,
		Parts.aspect(),
		if scale then Parts.scale(scale) else nil,
	}
end

-- The smudge behind a line of text, fading out to both sides.
function Parts.textGlow(color: Color3, transparency: number, scale: number, aspect: number?): ImageLabel
	return New "ImageLabel" {
		Name = "Glow",
		Image = GLOW,
		ImageColor3 = color,
		ImageTransparency = transparency,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Parts.scale(scale),
		New "UIGradient" { Transparency = fade(0, 1, 0.5055, 0, 1, 1) },
		if aspect then Parts.aspect(aspect) else nil,
	}
end

-- The pattern of dots over the whole of a thing, where `gradient` lets it through.
function Parts.dots(tile: UDim2, transparency: number, gradient: UIGradient): ImageLabel
	return New "ImageLabel" {
		Name = "Texture",
		Image = DOTS,
		ImageTransparency = transparency,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = tile,
		Size = UDim2.fromScale(1, 1),
		gradient,
	}
end

-- The corner marks round a panel. `spec` adds to it.
function Parts.trim(spec: { [any]: any }): ImageLabel
	spec.Name = "Trim"
	spec.Image = TRIM
	spec.ImageTransparency = 0.67
	spec.ScaleType = Enum.ScaleType.Slice
	spec.SliceCenter = Rect.new(420, 454, 597, 583)
	spec.SliceScale = 0.06
	spec.AnchorPoint = Vector2.new(0.5, 0.5)
	spec.Position = UDim2.fromScale(0.5, 0.5)
	spec.Size = UDim2.fromScale(1, 1)
	return New "ImageLabel" (spec)
end

-- The dark inner shadow of a panel. `gradient` says where, if not all round.
function Parts.innerShadow(blur: number, transparency: number, gradient: UIGradient?): any
	return New "UIShadow" { BlurRadius = UDim.new(0, blur), Inset = true, Transparency = transparency, gradient }
end

-- A line of the shop's text. `spec` adds to it.
function Parts.shopText(size: number, spec: { [any]: any }): TextLabel
	spec.FontFace = Parts.Roboto
	spec.TextSize = size
	spec.TextXAlignment = spec.TextXAlignment or Enum.TextXAlignment.Left
	return New "TextLabel" (spec)
end

return Parts
