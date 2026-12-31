-- The buy phase's panel under the top bar: which round it is and our side over a big BUY PHASE, and the shop's key under it.
--   card.set({ round = 7, side = "ATTACKERS", key = "B", touch = false }): nil closes it. Without a `key` there is no
--     line about the shop. `of`: how many rounds there are, where that is known.
--   card.news(text, color): takes the place of that line for as long as it is given; nil takes it away.
-- It is drawn for a screen 1080 high and grows out of its middle like the notices (Pop).
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Pop = require(script.Parent.Parent.Pop)

local scale = UDim2.fromScale
local offset = UDim2.fromOffset

local WIDTH, HEIGHT = 380, 150
local SMALLEST = 0.66 -- of that, on a small screen: any less and it can't be read
local EDGE = 22 -- pixels in from the sides

export type Phase = { round: number?, of: number?, side: string?, key: string?, touch: boolean }

local BuyCard = {}

local function corner(name: string, right: number, alignment: Enum.TextXAlignment): TextLabel
	return New "TextLabel" {
		Name = name,
		Text = "",
		FontFace = Parts.Roboto,
		TextSize = 20,
		TextTransparency = 0.3,
		TextXAlignment = alignment,
		AnchorPoint = Vector2.new(right, 0),
		Position = UDim2.new(right, if right == 0 then EDGE else -EDGE, 0, 12),
		Size = offset(150, 22),
	}
end

-- A word of the shop's line, as wide as it is.
local function word(name: string, order: number): TextLabel
	local label = New "TextLabel" {
		Name = name,
		Text = "",
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Parts.Roboto,
		LayoutOrder = order,
		Size = offset(0, 30),
		TextSize = 23,
	}
	label:SetAttribute("NoGlitch", true) -- (Glitch would put it in a frame of a fixed width)
	return label
end

function BuyCard.new()
	local round, side = corner("Round", 0, Enum.TextXAlignment.Left), corner("Side", 1, Enum.TextXAlignment.Right)
	local press, key, buy = word("Press", 1), word("Key", 2), word("Buy", 3)
	buy.Text = "TO BUY"
	key.BackgroundColor3 = Parts.White
	key.BackgroundTransparency = 0.1
	key.TextColor3 = Parts.Black
	local pad: UIPadding = New "UIPadding" { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }
	pad.Parent = key
	local shop: Frame = New "Frame" {
		Name = "Shop",
		BackgroundTransparency = 1,
		Position = offset(0, 107),
		Size = UDim2.new(1, 0, 0, 30),
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		},
		press,
		key,
		buy,
	}
	local news: TextLabel = New "TextLabel" {
		Name = "News",
		Text = "",
		FontFace = Parts.Roboto,
		TextScaled = true,
		Position = offset(EDGE, 111),
		Size = UDim2.new(1, -EDGE * 2, 0, 22),
		Visible = false,
	}
	local inside: Frame = New "Frame" {
		Name = "Inside",
		BackgroundTransparency = 1,
		Size = scale(1, 1),
		round,
		side,
		New "TextLabel" {
			Name = "Title",
			Text = "BUY PHASE",
			FontFace = Parts.Roboto,
			TextSize = 58,
			Position = offset(0, 36),
			Size = UDim2.new(1, 0, 0, 56),
		},
		New "Frame" {
			Name = "Line",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 98),
			Size = UDim2.new(1, -EDGE * 2, 0, 1),
			New "UIGradient" { Transparency = Parts.fade(0, 1, 0.5, 0.45, 1, 1) },
		},
		shop,
		news,
	}
	-- what grows: the panel, in the middle of `frame`, which keeps the place and size
	local panel: Frame = New "Frame" {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.45,
		Position = scale(0.5, 0.5),
		Size = offset(WIDTH, HEIGHT),
		Visible = false,
		Parts.trim({ Parts.innerShadow(20, 0.7) }),
		Parts.dots(offset(8, 8), 0.93, New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0, 1, 1) }),
		inside,
		Parts.outline(0.012, { New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0.35, 0.5, 0.9, 1, 0.35) } }),
		New "UIBlur" {},
	}
	local frame: Frame = New "Frame" {
		Name = "BuyCard",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Position = scale(0.5, 0.1),
		Size = offset(WIDTH, HEIGHT),
		Parts.fit(function()
			return math.max(workspace.CurrentCamera.ViewportSize.Y / 1080, SMALLEST)
		end),
		panel,
	}
	local function set(phase: Phase?)
		if not phase then
			Pop.close(panel)
			return
		end
		round.Text = if phase.round then `ROUND {phase.round}{if phase.of then ` OF {phase.of}` else ""}` else ""
		side.Text = phase.side or ""
		press.Text = if phase.touch then "TAP" else "PRESS"
		key.Text = phase.key or ""
		shop.Visible = phase.key ~= nil and not news.Visible
		if not Pop.isOpen(panel) then
			Pop.open(panel, offset(WIDTH, HEIGHT), inside)
		end
	end
	local function say(text: string?, color: Color3?)
		news.Visible = text ~= nil
		if text then
			news.Text = text
			news.TextColor3 = color or Parts.White
			shop.Visible = false
		end
	end
	return {
		frame = frame,
		set = set,
		news = say,
		isOpen = function(): boolean
			return Pop.isOpen(panel)
		end,
	}
end

return BuyCard
