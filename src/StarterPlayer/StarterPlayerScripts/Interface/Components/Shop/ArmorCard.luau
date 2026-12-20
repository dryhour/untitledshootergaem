-- A shield in the shop: how much it soaks up, on a picture of one.
--   card.set(name, amount); card.state, card.onBuy and card.onSell as in Card.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Card = require(script.Parent.Card)
local Footer = require(script.Parent.Footer)

local ArmorCard = {}

function ArmorCard.new(order: number)
	local footer = Footer.new(true)
	local stroke = Parts.cardStroke(0.49)
	local amount: TextLabel = New "TextLabel" {
		Name = "Amount",
		FontFace = Parts.Roboto,
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parts.scale(0.35),
	}
	local button: TextButton = New "TextButton" {
		Name = "Armor",
		Text = "",
		LayoutOrder = order,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.55,
		stroke,
		footer,
		New "ImageLabel" {
			Name = "Shield",
			Image = "rbxassetid://17086063752",
			ImageTransparency = 0.66,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(1, 1),
			amount,
			Parts.aspect(),
			Parts.scale(1.47),
			Parts.cardGlow(),
		},
		Parts.innerShadow(40, 0.5),
	}
	local card = Card.new(button, stroke, footer.price) :: any
	function card.set(name: string, points: number)
		footer.itemName.Text = string.upper(name)
		amount.Text = tostring(points)
	end
	return card
end

return ArmorCard
