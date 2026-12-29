-- One place in the party on the PLAY page: who is in it, over the agent they play most, with their level at the top; or a +
-- to ask someone.
--   card.set({ id, display, level, agent, leader, you }, or nil when it is empty); card.pressed is called when it is pressed
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local PartyCard = {}

local SHAPE = 480 / 640 -- of the agents' pictures

function PartyCard.new()
	local card = { pressed = nil :: (() -> ())? }
	local function line(name: string, y: number, color: Color3?): TextLabel -- `y`: from the foot
		return Kit.text(14, { Name = name, TextColor3 = color or Parts.White, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -y), ZIndex = 4 })
	end
	local name, state = line("PlayerName", 60), line("State", 16)
	name.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
	local badge, number = Kit.square(30, "1", { Name = "Number", BackgroundTransparency = 0.2 })
	local word = Kit.text(13, { Name = "Word", Text = "LEVEL", TextColor3 = Kit.Soft })
	local level = New "Frame" {
		Name = "Level",
		BackgroundColor3 = Kit.Night,
		ZIndex = 4,
		New "UIGradient" { Transparency = Parts.fade(0, 0.12, 0.55, 0.3, 1, 0.85) },
		badge,
		word,
	}
	local portrait = New "ImageLabel" { Name = "Agent", AnchorPoint = Vector2.new(0.5, 0), ScaleType = Enum.ScaleType.Fit, ZIndex = 2 }
	local glow = Kit.wash(Parts.White, 0.6)
	local who = Kit.holder("Who", { Size = scale(1, 1), glow, portrait, Kit.rise(0.5, 0.96), name, level, state })
	local steel = Kit.black()
	local edge, rim = Kit.rim(3)
	local plus = Kit.square(50, "+", { Name = "Plus", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -16) })
	local ask = Kit.text(14, { Name = "Ask", Text = "INVITE", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 0.5, 22), Size = UDim2.new(1, 0, 0, 20) })
	local place, button = Kit.pressable("Player", {
		ClipsDescendants = true,
		steel,
		who,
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
		for index, label in { name, state } do
			label.TextSize = if small then ({ 14, 11 })[index] else ({ 22, 14 })[index]
			label.Position = UDim2.new(0, 6, 1, if small then ({ -23, -8 })[index] else ({ -38, -16 })[index])
			label.Size = UDim2.new(1, -12, 0, label.TextSize + 4)
		end
		local top, side = if small then 24 else 42, if small then 18 else 30
		level.Size = UDim2.new(1, 0, 0, top)
		badge.Position, badge.Size = offset((top - side) / 2 + 1, (top - side) / 2 + 1), offset(side, side)
		number.TextSize, word.TextSize = if small then 11 else 16, if small then 10 else 14
		word.Position, word.Size = offset(top + (if small then 1 else 2), 1), UDim2.new(1, -top, 1, 0)
		-- as high as the card, and cut off at its sides; never the head
		local tall = math.max(size.Y * 1.12, size.X / SHAPE)
		portrait.Position, portrait.Size = UDim2.new(0.5, 0, 0, if small then 20 else 36), offset(math.ceil(tall * SHAPE), math.ceil(tall))
	end

	function card.set(person: any)
		local there = person ~= nil
		who.Visible, steel.Enabled = there, there
		button.BackgroundColor3, button.BackgroundTransparency = if there then Parts.White else Kit.Night, if there then 0 else 0.42
		plus.Visible, ask.Visible = not there, not there
		rim.Color = if there and person.you then Parts.White else Parts.Line
		rim.Transparency = if there and person.you then 0 else Kit.Faint
		rim.Thickness = if there then 2.5 else 1
		if not there then
			return
		end
		local agent = Agents.All[person.agent]
		portrait.Image = Pictures.Agents[person.agent] or ""
		glow.BackgroundColor3 = if agent then agent.Color else Kit.Soft
		name.Text = if person.you then "YOU" else person.display
		level.Visible = person.level ~= nil
		number.Text = tostring(person.level or "")
		state.Text = if person.leader then "PARTY LEADER" elseif person.you then "READY" else "IN YOUR PARTY"
		state.TextColor3 = Kit.Good
	end
	return card
end

return PartyCard
