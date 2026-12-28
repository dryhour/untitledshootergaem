-- An invite to a party: who from, how long is left, and JOIN and NOT NOW. It is as wide as what it is in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local offset = UDim2.fromOffset

local InviteCard = {}

function InviteCard.new(invite: any, small: boolean, accept: () -> (), decline: () -> ()): Frame
	local high, pad = if small then 88 else 136, if small then 9 else 16
	local head = Kit.head(invite.id, if small then 28 else 48, nil, if small then 9 else 14)
	head.Position = offset(pad, pad)
	local x = if small then 48 else 78
	local time = New "Frame" {
		Name = "Time",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Kit.Good,
		Position = UDim2.new(0, 3, 1, -3),
		Size = UDim2.new(1, -6, 0, 3),
	}
	local edge, rim = Kit.rim(3)
	rim.Color, rim.Transparency = Parts.White, 0
	local card = New "Frame" {
		Name = "Invite",
		Active = true,
		Size = UDim2.new(1, 0, 0, high),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.2,
		Kit.checks(0.94),
		head,
		Kit.text(if small then 13 else 18, {
			Name = "PlayerName",
			Text = invite.display,
			Position = offset(x, if small then 9 else 19),
			Size = UDim2.new(1, -x - pad, 0, if small then 16 else 22),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Kit.text(if small then 10 else 15, {
			Text = "invited you to a party",
			TextColor3 = Kit.Soft,
			Position = offset(x, if small then 25 else 42),
			Size = UDim2.new(1, -x - pad, 0, if small then 13 else 18),
		}),
		time,
		edge,
	}
	for index, choice in { { text = "JOIN", run = accept }, { text = "NOT NOW", run = decline } } do
		local button = Kit.button(choice.text, index == 1, if small then 12 else 17)
		button.frame.Position = UDim2.new((index - 1) * 0.5, if index == 1 then pad else 4, 1, -(if small then 40 else 62))
		button.frame.Size = UDim2.new(0.5, -pad - 4, 0, if small then 29 else 44)
		button.frame.ZIndex = 6
		button.frame.Parent = card
		Button.animate(button.button)
		button.button.Activated:Connect(choice.run)
	end
	TweenService:Create(time, TweenInfo.new(math.max(invite.left, 0.1), Enum.EasingStyle.Linear), { Size = offset(0, 3) }):Play()
	return card
end

return InviteCard
