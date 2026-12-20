-- The strip along the bottom of a shop card: what it is, and its price (or that you own it).
--   `low`: the price under the name, for the tall armor cards, instead of beside it. `setLow` changes it.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local Footer = {}

local LOW = UDim.new(0.5, 0)
local BESIDE = UDim.new(0.1, 0)

function Footer.new(low: boolean?)
	local itemName: TextLabel = Parts.shopText(11, {
		Name = "ItemName",
		TextScaled = true,
		Size = UDim2.fromScale(1, 1),
		Parts.padding(0.05, 0.3, 0, 0.5),
	})
	local space: UIPadding = if low then Parts.padding(0.3, 0.05, 0.5, 0.05) else Parts.padding(0.3, 0.1, 0.1, 0.2)
	local price: TextLabel = Parts.shopText(11, {
		Name = "Price",
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromScale(1, 1),
		space,
	})
	local frame = New "Frame" {
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 0.75,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.2),
		New "UIGradient" { Rotation = 81, Transparency = Parts.fade(0, 0, 1, 1) },
		Parts.dots(UDim2.fromScale(0.06, 0.2), 0.64, New "UIGradient" { Transparency = Parts.fade(0, 1, 0.5021, 0.7869, 1, 1) }),
		itemName,
		price,
	}
	local function setLow(on: boolean)
		space.PaddingTop = if on then LOW else BESIDE
		space.PaddingBottom = UDim.new(if on then 0 else 0.2, 0)
	end
	return { frame = frame, itemName = itemName, price = price, setLow = setLow }
end

return Footer
