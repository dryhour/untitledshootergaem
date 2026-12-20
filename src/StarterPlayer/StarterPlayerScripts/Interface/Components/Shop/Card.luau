-- What every card you can buy has: it is a button that buys on a click and sells on a right click, and it shows
-- whether you have it. The cards set `card.onBuy` and `card.onSell`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Parts = require(script.Parent.Parent.Parts)

export type Look = {
	owned: boolean?, -- yours
	bought: boolean?, -- bought this round, so it can be sold
	poor: boolean?, -- costs more than you have
	off: boolean?, -- can't be had yet (an attachment for a gun you don't own)
}

local Card = {}

local OWNED = Color3.fromRGB(105, 225, 165)
local BOUGHT = Color3.fromRGB(125, 185, 255)

function Card.new(button: TextButton, stroke: UIStroke, price: TextLabel)
	local card = { frame = button, onBuy = nil :: (() -> ())?, onSell = nil :: (() -> ())? }
	Button.animate(button)
	button.Activated:Connect(function()
		if card.onBuy then
			card.onBuy()
		end
	end)
	button.MouseButton2Click:Connect(function()
		if card.onSell then
			card.onSell()
		end
	end)
	local base = stroke.Transparency
	-- `text` is the price, or what it is now
	function card.state(text: string, look: Look)
		local tint = if look.bought then BOUGHT elseif look.owned then OWNED else nil
		price.Text = text
		price.TextColor3 = tint or (if look.poor then UI.Theirs else Parts.White)
		price.TextTransparency = if look.off then 0.5 else 0
		stroke.Color = tint or Parts.Line
		stroke.Transparency = if tint then 0 else base
	end
	return card
end

return Card
