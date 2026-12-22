-- Everything that can come out of a crate, with its chance, over whatever is behind. Pressing Close or outside the
-- box takes it away. OddsPanel.show(parent, crate, groups). Each group is a row: { name, info, chance, rarity, and
-- image (a picture) or shown (a reward, whose weapon is shown) }. `note` is the text under them.
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Style = require(script.Parent.Style)
local WeaponView = require(script.Parent.WeaponView)

local OddsPanel = {}

local ROW = 48
local PICTURE = Vector2.new(74, ROW - 10)

function OddsPanel.show(parent: GuiObject, crate: any, groups: { any }, note: string)
	local list = New "ScrollingFrame" {
		Position = UDim2.fromOffset(18, 76),
		Size = UDim2.new(1, -36, 1, -140),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		New "UIListLayout" { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
	}
	for index, group in groups do
		local rarity = group.rarity
		local picture: GuiObject
		if group.shown then
			local view = WeaponView.new(PICTURE.X / PICTURE.Y, {}, true)
			view.set(group.shown)
			picture = view.frame
		else
			picture = New "ImageLabel" { Image = group.image, ScaleType = Enum.ScaleType.Crop }
		end
		picture.Position = UDim2.fromOffset(12, 5)
		picture.Size = UDim2.fromOffset(PICTURE.X, PICTURE.Y)
		New "Frame" {
			Name = "Row",
			LayoutOrder = index,
			Size = UDim2.new(1, -8, 0, ROW),
			BackgroundColor3 = rarity.Color,
			BackgroundTransparency = 0.88,
			Parent = list,
			New "Frame" { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = rarity.Color },
			picture,
			Style.text(14, { Text = group.name, Position = UDim2.fromOffset(98, 7), Size = UDim2.new(1, -170, 0, 18) }),
			Style.text(11, {
				Text = `{rarity.Name}  •  {group.info}`,
				TextColor3 = rarity.Color,
				Position = UDim2.fromOffset(98, 26),
				Size = UDim2.new(1, -170, 0, 14),
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Style.text(16, {
				Text = group.chance,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -90, 0, 0),
				Size = UDim2.new(0, 78, 1, 0),
			}),
		}
	end
	Style.text(12, {
		Text = note,
		LayoutOrder = #groups + 1,
		TextColor3 = Style.Soft,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -8, 0, 0),
		Parent = list,
		New "UIPadding" { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 4) },
	})
	local box = Style.panel {
		Name = "Box",
		Active = true, -- or pressing it would press what is behind
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -20, 0, 220 + #groups * (ROW + 4)),
		BackgroundTransparency = 0.08,
		StrokeColor = crate.Color,
		New "UISizeConstraint" { MaxSize = Vector2.new(500, 560) },
		Style.text(19, { Text = crate.Name, Position = UDim2.fromOffset(18, 16), Size = UDim2.new(1, -36, 0, 24) }),
		Style.text(12, {
			Text = "One of these comes out each time. You can get the same one again.",
			TextColor3 = Style.Soft,
			Position = UDim2.fromOffset(18, 42),
			Size = UDim2.new(1, -36, 0, 18),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		list,
	}
	local scale = New "UIScale" { Scale = 0.92, Parent = box }
	local cover = New "TextButton" {
		Name = "Odds",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = parent,
		box,
	}
	local function close()
		cover:Destroy()
	end
	cover.Activated:Connect(close)
	local button = Style.button("CLOSE", true, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(140, 36),
		Parent = box,
	})
	button.Activated:Connect(close)
	TweenService:Create(cover, TweenInfo.new(0.15), { BackgroundTransparency = 0.45 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

return OddsPanel
