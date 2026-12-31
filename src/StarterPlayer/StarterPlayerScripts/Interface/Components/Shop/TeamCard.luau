-- One of your team in the shop: their credits, agent and best gun; or the gun they ask for, with a button to buy it
-- for them.
--   card.set({ name, credits, agent, gun, model }); card.ask(what, cost) (nil for nothing; no cost, no button)
--   card.onGift
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local CreditText = require(script.Parent.Parent.CreditText)
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ModelView = require(script.Parent.Parent.ModelView)

export type Member = { name: string, credits: string, agent: string, gun: string, model: Instance? }

local TeamCard = {}

function TeamCard.new(order: number)
	local playerName: TextLabel = Parts.shopText(13, {
		Name = "PlayerName",
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromScale(0.05, 0.0857),
		Size = UDim2.fromScale(0.55, 0.2571),
	})
	local credits: TextLabel = Parts.shopText(13, {
		Name = "Credits",
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.6, 0.0857),
		Size = UDim2.fromScale(0.35, 0.2571),
	})
	local agent: TextLabel = Parts.shopText(11, {
		Name = "Agent",
		TextColor3 = Parts.Muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromScale(0.05, 0.3429),
		Size = UDim2.fromScale(0.9, 0.2),
	})
	local view = ModelView.new(140 / 24, {
		Name = "GunView",
		ImageTransparency = 0.5,
		Position = UDim2.fromScale(0.05, 0.5714),
		Size = UDim2.fromScale(0.9, 0.3714),
	})
	local gift: TextButton = New "TextButton" {
		Name = "Gift",
		FontFace = Parts.Roboto,
		TextSize = 11,
		TextColor3 = Parts.White,
		BackgroundColor3 = Parts.White,
		BackgroundTransparency = 0.85,
		Position = UDim2.fromScale(0.05, 0.6),
		Size = UDim2.fromScale(0.9, 0.32),
		ZIndex = 6,
		Visible = false,
	}
	Button.animate(gift)
	Parts.onScreen(gift, function() -- (a phone's cards are low, and a finger needs more to hit)
		local low = Parts.compact()
		gift.Size = UDim2.fromScale(0.9, if low then 0.46 else 0.32)
		gift.Position = UDim2.fromScale(0.5, if low then 0.75 else 0.76)
	end)
	local card = {
		onGift = nil :: (() -> ())?,
		frame = New "Frame" {
			Name = "PlayerCard",
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.5,
			LayoutOrder = order,
			New "UIStroke" {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Parts.Line,
				LineJoinMode = Enum.LineJoinMode.Miter,
				Thickness = 3.2,
				New "UIGradient" { Transparency = Parts.Middle },
			},
			playerName,
			credits,
			agent,
			view,
			gift,
			Parts.cardGlow(),
			New "UIBlur" {},
		},
	}
	gift.Activated:Connect(function()
		if card.onGift then
			card.onGift()
		end
	end)
	function card.set(member: Member)
		playerName.Text = string.upper(member.name)
		CreditText.put(credits, member.credits)
		agent.Text = string.upper(member.agent)
		view.set(member.model, member.gun)
	end
	function card.ask(what: string?, cost: string?)
		agent.TextColor3 = if what then Parts.White else Parts.Muted
		if what then
			agent.Text = `WANTS {string.upper(what)}`
		end
		gift.Visible = what ~= nil and cost ~= nil
		CreditText.put(gift, `BUY IT FOR THEM {cost or ""}`)
		view.frame.Visible = not gift.Visible
	end
	return card
end

return TeamCard
