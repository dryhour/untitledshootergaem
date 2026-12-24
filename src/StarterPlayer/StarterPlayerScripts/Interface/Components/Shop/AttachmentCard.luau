-- An attachment under a gun in the shop.
--   card.set(name, model): without a model (a holo sight has none of its own) it shows a sight instead.
--   card.state, card.onBuy and card.onSell as in Card.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ModelView = require(script.Parent.Parent.ModelView)
local Card = require(script.Parent.Card)

local AttachmentCard = {}

function AttachmentCard.new(order: number)
	local itemName: TextLabel = Parts.shopText(12, {
		Name = "ItemName",
		TextScaled = true,
		Position = UDim2.fromScale(0.2959, 0.0882),
		Size = UDim2.fromScale(0.6735, 0.4118),
		New "UITextSizeConstraint" { MaxTextSize = 10 },
	})
	local price: TextLabel = Parts.shopText(11, {
		Name = "Price",
		Position = UDim2.fromScale(0.2959, 0.5294),
		Size = UDim2.fromScale(0.6735, 0.3824),
	})
	local view = ModelView.new(33 / 21, {
		Name = "ItemView",
		ImageTransparency = 0.55,
		Position = UDim2.fromScale(0.0306, 0.1176),
		Size = UDim2.fromScale(0.2245, 0.7647),
	})
	local sight: Frame = New "Frame" {
		Name = "SightIcon",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.0918, 0.2059),
		Size = UDim2.fromScale(0.102, 0.5883),
		New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromRGB(30, 32, 36), Thickness = 2 },
		New "ImageLabel" {
			Name = "Reticle",
			Image = "rbxassetid://8360620314",
			ImageTransparency = 0.51,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Parts.aspect(),
			Parts.scale(1.58),
		},
	}
	local stroke = Parts.cardStroke(0.51, New "UIGradient" { Transparency = Parts.Middle })
	local button: TextButton = New "TextButton" {
		Name = "Attachment",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0.15),
		Parts.scale(),
		sight,
		view,
		itemName,
		price,
		New "UIBlur" {},
		stroke,
	}
	Parts.onScreen(button, function()
		local low = Parts.compact()
		button.Size = UDim2.fromScale(1, if low then 0.175 else 0.15);
		(itemName:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint).MaxTextSize = if low then 13 else 10 * Parts.pixels() -- (a limit doesn't grow with the canvas)
	end)
	local card = Card.new(button, stroke, price) :: any
	function card.set(name: string, model: Instance?)
		itemName.Text = name
		view.set(model, name)
		view.frame.Visible = model ~= nil
		sight.Visible = model == nil
	end
	local state = card.state
	function card.state(text: string, look: Card.Look)
		state(text, look)
		itemName.TextTransparency = if look.off then 0.5 else 0
	end
	return card
end

return AttachmentCard
