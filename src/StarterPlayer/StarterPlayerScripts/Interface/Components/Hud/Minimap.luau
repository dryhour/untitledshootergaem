-- The minimap's panel, with the marks Interface/Game/Minimap copies and moves about on it: `cone` (a view cone) and
-- `marker` (a character), and `scan`, the line that goes down it.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local GREEN = Color3.fromRGB(0, 170, 0)
local PALE_GREEN = Color3.fromRGB(170, 255, 127)
local EDGE = Color3.fromRGB(185, 185, 185)

local Minimap = {}

local function viewCone(): Frame
	return New "Frame" {
		Name = "ViewConeHolder",
		AnchorPoint = MIDDLE,
		BackgroundTransparency = 1,
		Position = scale(0.5, 0.5),
		Size = scale(0.1, 0.1),
		ZIndex = 2,
		Visible = false,
		Parts.aspect(),
		New "Frame" {
			Name = "ViewConeRing",
			AnchorPoint = MIDDLE,
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.6,
			Position = scale(0.5, 0.5),
			Rotation = 88,
			Size = scale(1, 1),
			New "UIStroke" {
				StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize,
				Thickness = 0.2,
				New "UIGradient" { Transparency = Parts.fade(0, 0, 0.6612, 0, 1, 1), Type = Enum.GradientType.Radial },
			},
			New "UICorner" { CornerRadius = UDim.new(1, 0) },
			New "Frame" {
				Name = "ViewConeClip",
				AnchorPoint = MIDDLE,
				BackgroundTransparency = 1,
				Position = scale(0.5, 0.5),
				Rotation = -13,
				Size = scale(5, 5),
				New "ImageLabel" {
					Name = "ViewConeImage",
					Image = "rbxassetid://12402902689",
					ImageColor3 = Color3.fromRGB(221, 255, 233),
					AnchorPoint = Vector2.new(0, 0.5),
					Size = scale(1, 1),
					ZIndex = 0,
					New "UIGradient" { Rotation = -90, Transparency = Parts.fade(0, 0, 1, 1) },
				},
			},
		},
		New "ImageLabel" {
			Name = "Glow",
			Image = "rbxassetid://6673021984",
			AnchorPoint = MIDDLE,
			Position = scale(0.5, 0.5),
			Size = scale(4, 4),
		},
	}
end

function Minimap.new()
	local cone = viewCone()
	local marker: Frame = New "Frame" {
		Name = "PlayerMarkerHolder",
		AnchorPoint = MIDDLE,
		BackgroundTransparency = 1,
		Position = scale(0.5, 0.5),
		Size = scale(0.1, 0.1),
		Visible = false,
		Parts.aspect(),
		New "Frame" {
			Name = "PlayerMarker",
			AnchorPoint = MIDDLE,
			Position = scale(0.5, 0.5),
			Rotation = 45,
			Size = scale(1, 1),
			Parts.outline(0.1, { Color = Parts.Black }),
		},
	}
	local scan: Frame = New "Frame" {
		Name = "ScanLine",
		BackgroundColor3 = PALE_GREEN,
		BackgroundTransparency = 0.9,
		Size = scale(1, 0.3),
		ZIndex = 3,
		New "Frame" {
			Name = "ScanEdge",
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = Color3.fromRGB(0, 204, 0),
			BackgroundTransparency = 0.95,
			Position = scale(0, 1),
			Size = UDim2.new(1, 0, 0, 2),
		},
		New "UIGradient" { Rotation = -90, Transparency = Parts.fade(0, 0, 0.4863, 1, 1, 1) },
	}
	local frame: Frame = New "Frame" {
		Name = "Minimap",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.55,
		ClipsDescendants = true,
		Size = scale(0.1846, 0.2764),
		Visible = false,
		Parts.outline(0.02, { Color = EDGE, New "UIGradient" { Transparency = Parts.fade(0, 1, 0.2052, 0, 0.4993, 0, 0.7989, 0, 1, 1) } }),
		New "ImageLabel" {
			Name = "Texture",
			Image = "rbxassetid://123310848",
			ImageColor3 = GREEN,
			ImageTransparency = 0.6, -- the grid, under the map picture
			ScaleType = Enum.ScaleType.Tile,
			TileSize = scale(0.16, 0.16),
			Size = scale(1, 1),
			New "UIGradient" { Transparency = Parts.fade(0, 0, 1, 1), Type = Enum.GradientType.Radial },
		},
		Parts.trim({ ImageColor3 = PALE_GREEN, ZIndex = 4, Parts.innerShadow(20, 0.7) }), -- over the map
		Parts.aspect(),
		cone,
		marker,
		scan,
	}
	return { frame = frame, cone = cone, marker = marker, scan = scan }
end

return Minimap
