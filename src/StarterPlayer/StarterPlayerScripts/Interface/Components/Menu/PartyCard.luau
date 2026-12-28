-- One place in the party on the PLAY page: who is in it, over the agent they play most, or a + to ask someone.
--   card.set({ id, display, level, agent, leader, you }, or nil when it is empty); card.pressed is called when it is pressed
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local PartyCard = {}

local FOOT = 104
local SHAPE = 480 / 640 -- of the agents' pictures

function PartyCard.new()
	local card = { pressed = nil :: (() -> ())? }
	local name = Kit.text(21, { Name = "PlayerName", TextTruncate = Enum.TextTruncate.AtEnd, Position = offset(16, 14), Size = UDim2.new(1, -76, 0, 24) })
	local level = Kit.text(21, { Name = "Level", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -66, 0, 14), Size = offset(50, 24) })
	local agentName = Kit.text(14, { Name = "Agent", TextColor3 = Kit.Soft, Position = offset(16, 40), Size = UDim2.new(1, -32, 0, 16) })
	local state = Kit.text(16, { Name = "State", Position = offset(16, 66), Size = UDim2.new(1, -32, 0, 20) })
	local foot = Kit.foot(FOOT)
	local words = Kit.holder("Words", { Size = scale(1, 1), Parent = foot, name, level, agentName, state })
	local portrait = New "ImageLabel" { Name = "Agent", ScaleType = Enum.ScaleType.Crop }
	local picture = Kit.holder("Picture", { ClipsDescendants = true, Position = offset(4, 4), ZIndex = 2, portrait })
	local edge, rim = Kit.rim(4)
	local marks = Kit.marks(10)
	local plus = Kit.square(58, "+", { Name = "Plus", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -16) })
	local ask = Kit.text(16, { Name = "Ask", Text = "INVITE", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 0.5, 26), Size = UDim2.new(1, 0, 0, 20) })
	local glow = Parts.cardGlow(1.4)
	local place, button = Kit.pressable("Player", {
		BackgroundTransparency = 0.5,
		ClipsDescendants = true,
		glow,
		picture,
		foot,
		marks,
		edge,
		plus,
		ask,
	})
	button.Activated:Connect(function()
		if card.pressed then
			card.pressed()
		end
	end)
	card.frame, card.button = place, button

	function card.fit(size: Vector2, small: boolean)
		place.Size = offset(math.floor(size.X), math.floor(size.Y))
		local high = if small then 58 else FOOT
		foot.Size = UDim2.new(1, 0, 0, high)
		agentName.Visible = not small
		name.TextSize, level.TextSize = if small then 17 else 21, if small then 17 else 21
		name.Position, level.Position = offset(12, if small then 7 else 14), UDim2.new(1, -62, 0, if small then 7 else 14)
		name.Size = UDim2.new(1, if small then -46 else -76, 0, 24)
		state.Position, state.TextSize = offset(12, if small then 32 else 66), if small then 13 else 16
		agentName.Position = offset(12, 40)
		-- as high as the card, and cut off at its sides; or as wide, and cut off at its foot: never the head
		picture.Size = UDim2.new(1, -8, 1, -high - 4)
		portrait.Size = UDim2.new(1, 0, 0, math.ceil(math.max(size.Y - high - 4, (size.X - 8) / SHAPE)))
	end

	function card.set(who: any)
		local there = who ~= nil
		picture.Visible, foot.Visible, marks.Visible, glow.Visible = there, there, there, there
		plus.Visible, ask.Visible = not there, not there
		rim.Color = if there and who.you then Parts.White else Parts.Line
		rim.Transparency = if not there then 0.8 elseif who.you then 0 else 0.5
		rim.Thickness = if there then 4 else 1
		if not there then
			return
		end
		local agent = Agents.All[who.agent]
		portrait.Image = Pictures.Agents[who.agent] or ""
		name.Text = if who.you then "YOU" else who.display
		level.Text = if who.level then tostring(who.level) else ""
		agentName.Text = if agent then string.upper(agent.Name) else ""
		state.Text = if who.leader then "PARTY LEADER" elseif who.you then "READY" else "IN YOUR PARTY"
		state.TextColor3 = Kit.Good
	end
	return card
end

return PartyCard
