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

local SHAPE = 480 / 640 -- of the agents' pictures

function PartyCard.new()
	local card = { pressed = nil :: (() -> ())? }
	local function line(name: string, y: number, color: Color3?): TextLabel -- `y`: from the foot
		return Kit.text(14, { Name = name, TextColor3 = color or Parts.White, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -y), ZIndex = 4 })
	end
	local name, level, state = line("PlayerName", 60), line("Level", 40, Kit.Soft), line("State", 16)
	local portrait = New "ImageLabel" { Name = "Agent", AnchorPoint = Vector2.new(0.5, 0), ScaleType = Enum.ScaleType.Fit, ZIndex = 2 }
	local glow = Kit.wash(Parts.White, 0.75)
	local who = Kit.holder("Who", { Size = scale(1, 1), glow, portrait, Kit.rise(0.5, 0.96), Kit.marks(10), name, level, state })
	local steel = Kit.steel()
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
		for index, label in { name, level, state } do
			label.TextSize = if small then ({ 14, 10, 11 })[index] else ({ 18, 13, 14 })[index]
			label.Position = UDim2.new(0, 6, 1, if small then ({ -36, -23, -8 })[index] else ({ -62, -42, -15 })[index])
			label.Size = UDim2.new(1, -12, 0, label.TextSize + 4)
		end
		-- as high as the card, and cut off at its sides; never the head
		local tall = math.max(size.Y * 1.12, size.X / SHAPE)
		portrait.Position, portrait.Size = UDim2.new(0.5, 0, 0, if small then 4 else 14), offset(math.ceil(tall * SHAPE), math.ceil(tall))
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
		level.Text = if person.level then `LEVEL {person.level}` else ""
		state.Text = if person.leader then "PARTY LEADER" elseif person.you then "READY" else "IN YOUR PARTY"
		state.TextColor3 = Kit.Good
	end
	return card
end

return PartyCard
