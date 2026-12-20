-- The inventory's slots, in a column at the bottom right. Interface/Game/InventoryHud fills them in.
--   loadout.slots[n]: its frame and the parts of it that change.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale

local Loadout = {}

local function slot(number: number, kind: string)
	local gradient: UIGradient = New "UIGradient" { Transparency = Parts.fade(0, 0, 0.2145, 1, 0.5164, 1, 0.7992, 1, 1, 0) }
	local stroke = Parts.outline(0.06, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.66, gradient })
	local texture: ImageLabel = New "ImageLabel" {
		Name = "Texture",
		Image = "rbxassetid://13271935089",
		ImageTransparency = 0.78,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = scale(0.04, 0.2),
		Size = scale(1, 1),
		New "UIGradient" {
			Rotation = 54,
			TileMode = Enum.GradientTileMode.Mirror,
			Transparency = Parts.fade(0, 1, 0.5191, 1, 1, 0.2732),
		},
	}
	local itemName: TextLabel = New "TextLabel" {
		Name = "GunName",
		Text = "",
		FontFace = Parts.Bold,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Size = scale(0.6, 1),
		Parts.aspect(5),
		Parts.padding(0.18, 0, 0, 0),
	}
	local pop = Parts.scale()
	local frame: Frame = New "Frame" {
		Name = `Slot{number}`,
		LayoutOrder = number,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		stroke,
		texture,
		Parts.trim({ New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0, 0.5164, 1, 1, 1) } }),
		New "Frame" {
			Name = "NameRow",
			AnchorPoint = Vector2.new(0, 1),
			BackgroundTransparency = 1,
			Position = scale(0, 1),
			Size = scale(1, 0.7),
			New "Frame" { Name = "Divider", BackgroundTransparency = 1, Size = scale(0.2, 1), Parts.aspect() },
			itemName,
			New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder },
			Parts.padding(0.015, 0, 0.2, 0.2),
		},
		New "TextLabel" {
			Name = "SlotType",
			Text = kind,
			FontFace = Parts.SemiBoldItalic,
			TextScaled = true,
			TextTransparency = 0.37,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Size = scale(1, 0.4),
			New "UIPadding" { PaddingLeft = UDim.new(0.18, 0), PaddingTop = UDim.new(0, 3) },
		},
		New "TextLabel" {
			Name = "SlotKey",
			Text = tostring(number),
			FontFace = Parts.KeyFont,
			TextScaled = true,
			Size = scale(0.18, 1),
			Parts.padding(0.1, 0, 0.15, 0.15),
		},
		Parts.innerShadow(20, 0.7),
		pop,
	}
	return { frame = frame, name = itemName, stroke = stroke, gradient = gradient, texture = texture, scale = pop }
end
export type Slot = typeof(slot(1, ""))

-- `kinds`: what each slot is for, in order.
function Loadout.new(kinds: { string })
	local slots: { Slot } = {}
	local list: Frame = New "Frame" {
		Name = "SlotList",
		BackgroundTransparency = 1,
		Size = scale(1, 1),
		New "UIGridLayout" {
			CellPadding = scale(0, 0.05),
			CellSize = scale(1, 0.2),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}
	for number, kind in kinds do
		slots[number] = slot(number, kind)
		slots[number].frame.Parent = list
	end
	local frame: Frame = New "Frame" {
		Name = "Loadout",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Position = scale(1, 1),
		Size = scale(0.15, 0.5),
		Visible = false,
		Parts.aspect(0.57),
		New "Frame" { Name = "SlotArea", BackgroundTransparency = 1, Size = scale(1, 0.65), list },
	}
	return { frame = frame, slots = slots }
end

return Loadout
