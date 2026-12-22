-- A reward: the weapon with its wrap on, what it is called and its condition, and a bar in its rarity's colour.
--   RewardTile.new(reward, size, props, bare, flat) -> { frame, draw(on) }: `reward` is what CrateConfig.describe gives.
--   draw(false) takes the weapon away until draw(true), for tiles that can't be seen.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Style = require(script.Parent.Style)
local WeaponView = require(script.Parent.WeaponView)

local RewardTile = {}

local TEXT = 46 -- pixels at the bottom for the names

-- `bare`: without the names. `flat`: see WeaponView.
function RewardTile.new(reward: any, size: Vector2, props: { [string]: any }, bare: boolean?, flat: boolean?)
	local room = Vector2.new(size.X - 16, size.Y - 14 - (if bare then 0 else TEXT))
	local view = WeaponView.new(room.X / room.Y, {
		Position = UDim2.fromOffset(8, 7),
		Size = UDim2.fromOffset(room.X, room.Y),
		ZIndex = 2,
	}, flat)
	local frame = New "Frame" {
		Name = "Reward",
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Color3.fromRGB(26, 28, 33),
		New "Frame" {
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = reward.Rarity.Color,
			New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0.95, 1, 0.55) },
		},
		New "Frame" {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 5),
			BackgroundColor3 = reward.Rarity.Color,
			ZIndex = 3,
		},
		view.frame,
	}
	if reward.Condition then
		Style.text(12, {
			Name = "Condition",
			Text = string.upper(reward.Condition.Name),
			TextColor3 = Style.Soft,
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.fromOffset(100, 16),
			ZIndex = 3,
			Parent = frame,
		})
	end
	if not bare then
		Style.text(14, {
			Name = "Title",
			Text = reward.Name,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -27),
			Size = UDim2.new(1, -20, 0, 18),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
			Parent = frame,
		})
		Style.text(12, {
			Name = "Weapon",
			Text = reward.Weapon,
			TextColor3 = Style.Soft,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -11),
			Size = UDim2.new(1, -20, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
			Parent = frame,
		})
	end
	for key, value in props do
		frame[key] = value
	end
	local function draw(on: boolean)
		view.set(if on then reward else nil)
	end
	return { frame = frame, draw = draw }
end

return RewardTile
