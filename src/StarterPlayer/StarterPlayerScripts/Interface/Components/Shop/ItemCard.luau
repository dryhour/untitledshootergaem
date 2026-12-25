-- A gadget or an ability in the shop.
--   card.set(item, name); card.state, card.onBuy and card.onSell as in Card.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local Card = require(script.Parent.Card)
local Footer = require(script.Parent.Footer)

local ItemCard = {}

function ItemCard.new(order: number)
	local footer = Footer.new()
	local icon = ItemIcon.new(UDim2.fromScale(0.5, 0.5), 1, 0.56, 0.62)
	local iconArea = New "Frame" { -- the card above the footer
		Name = "IconArea",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1, 0.8),
		Parts.padding(0.05, 0.05, 0.05, 0.05),
		icon,
	}
	local stroke = Parts.cardStroke(0.49, New "UIGradient" { Rotation = -43, Transparency = Parts.fade(0, 1, 0.5021, 0.377, 1, 1) })
	local button: TextButton = New "TextButton" {
		Name = "Item",
		Text = "",
		LayoutOrder = order,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.55,
		ClipsDescendants = true,
		stroke,
		footer,
		Parts.cardGlow(2.15),
		iconArea,
	}
	local limit: UITextSizeConstraint = New "UITextSizeConstraint" {}
	limit.Parent = footer.itemName
	Parts.onScreen(button, function() -- a phone's cards are low: more of them for the words
		local low = Parts.compact()
		footer.frame.Size = UDim2.fromScale(1, if low then 0.3 else 0.2)
		iconArea.Size = UDim2.fromScale(1, if low then 0.7 else 0.8)
		local space = footer.itemName:FindFirstChildOfClass("UIPadding") :: UIPadding
		space.PaddingTop = UDim.new(if low then 0.1 else 0.3, 0)
		space.PaddingBottom = UDim.new(if low then 0.1 else 0.3, 0)
		space.PaddingRight = UDim.new(if low then 0.4 else 0.5, 0)
		limit.MaxTextSize = if low then 13 else 100
	end)
	local card = Card.new(button, stroke, footer.price) :: any
	local state = card.state
	function card.state(text: string, look: Card.Look)
		state(text, look)
		footer.setLow(#text > 6) -- "SELL +150" doesn't fit beside the name
	end
	function card.set(item: string, name: string)
		button.Name = item
		icon.set(item, name)
		footer.itemName.Text = string.upper(name)
	end
	return card
end

return ItemCard
