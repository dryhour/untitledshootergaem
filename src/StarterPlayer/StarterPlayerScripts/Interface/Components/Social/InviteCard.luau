-- An invite to a party: who from, how long is left, and ACCEPT and DECLINE.
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local PlayerRow = require(script.Parent.PlayerRow)
local Style = require(script.Parent.Parent.Crates.Style)

local InviteCard = {}

function InviteCard.new(invite: any, accept: () -> (), decline: () -> ()): Frame
	local picture = PlayerRow.picture(invite.id, 40)
	picture.Position = UDim2.fromOffset(10, 10)
	local time = New "Frame" {
		Name = "Time",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 2),
	}
	local card = Style.panel {
		Name = "Invite",
		Active = true,
		Size = UDim2.fromOffset(270, 98),
		BackgroundTransparency = 0.15,
		picture,
		Style.text(14, {
			Text = invite.display,
			Position = UDim2.fromOffset(60, 12),
			Size = UDim2.new(1, -70, 0, 18),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
		Style.text(11, {
			Text = "INVITED YOU TO A PARTY",
			TextColor3 = Style.Soft,
			Position = UDim2.fromOffset(60, 31),
			Size = UDim2.new(1, -70, 0, 14),
		}),
		time,
	}
	for index, choice in { { text = "ACCEPT", run = accept }, { text = "DECLINE", run = decline } } do
		Style.button(choice.text, index == 1, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(if index == 1 then 0.25 else 0.75, if index == 1 then 2 else -2, 0, 75),
			Size = UDim2.new(0.5, -16, 0, 28),
			TextSize = 12,
			TextColor3 = if index == 1 then Parts.Black else Parts.White,
			Parent = card,
		}).Activated:Connect(choice.run)
	end
	TweenService:Create(time, TweenInfo.new(math.max(invite.left, 0.1), Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 2) }):Play()
	return card
end

return InviteCard
