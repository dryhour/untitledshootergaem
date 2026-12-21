-- A gun in the shop: its kind, a picture of it, its name and its price.
--   card.set(kind, name, model); card.state, card.onBuy and card.onSell as in Card.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ModelView = require(script.Parent.Parent.ModelView)
local Card = require(script.Parent.Card)

local GunCard = {}

function GunCard.new()
	local function line(name: string, size: number, y: number, height: number, spec: { [any]: any }?): TextLabel
		local all = spec or {}
		all.Name = name
		all.Position = UDim2.fromScale(0.0612, y)
		all.Size = UDim2.fromScale(0.8776, height)
		return Parts.shopText(size, all)
	end
	local function small(): UITextSizeConstraint
		return New "UITextSizeConstraint" { MaxTextSize = 10 }
	end
	local category = line("Category", 11, 0.0615, 0.1077, { TextScaled = true, small() })
	local gunName = line("GunName", 12, 0.6615, 0.1231, { TextScaled = true, TextTruncate = Enum.TextTruncate.AtEnd, small() })
	local price = line("Price", 14, 0.8154, 0.1385, { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right })
	local view = ModelView.new(131 / 35, {
		Name = "GunView",
		ImageTransparency = 0.55,
		Position = UDim2.fromScale(0.0612, 0.1846),
		Size = UDim2.fromScale(0.8776, 0.4615),
	})
	local stroke = Parts.cardStroke(0.49, New "UIGradient" { Transparency = Parts.Middle })
	local button: TextButton = New "TextButton" {
		Name = "Gun",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0.4),
		Parts.scale(),
		stroke,
		category,
		view,
		gunName,
		price,
		Parts.cardGlow(),
		New "UIBlur" {},
	}
	local card = Card.new(button, stroke, price) :: any
	function card.set(kind: string, name: string, model: Instance?)
		category.Text = string.upper(kind)
		gunName.Text = name
		view.set(model, name)
	end
	return card
end

return GunCard
