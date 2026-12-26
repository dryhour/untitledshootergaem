-- One key to press, big, in the hints' dark box: a key cap that goes down and up again, and what it does. The tutorial's,
-- beside the waypoint it is for (TutorialHud).
--   prompt.set({ key = "Z", words = "PING", before = "HOLD" }): nil hides it. `before` goes in front of the key, if there is any.
--   prompt.press(time): every frame while it shows.
-- Its `frame` hangs from the middle of its bottom edge.
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local HEIGHT, CAP = 58, 38 -- pixels, on a screen 1080 high or lower
local DEEP = 5 -- how far the cap goes down
local EVERY, DOWN = 1.2, 0.3 -- seconds from one press to the next, and how long it stays down

export type Press = { key: string, words: string, before: string? }

local KeyPrompt = {}

local function row(gap: number): UIListLayout
	return New "UIListLayout" {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	}
end

local function side(right: number): Frame
	return New "Frame" {
		Name = "Side",
		AnchorPoint = Vector2.new(right, 0),
		Position = UDim2.fromScale(right, 0),
		Size = UDim2.new(0, 3, 1, 0),
	}
end

local function words(name: string, order: number): TextLabel
	return New "TextLabel" {
		Name = name,
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Parts.Roboto,
		LayoutOrder = order,
		Size = UDim2.new(0, 0, 1, 0),
		Text = "",
		TextSize = 25,
	}
end

function KeyPrompt.new(parent: Instance)
	local before, after = words("Before", 1), words("Words", 3)
	local cap: TextLabel = New "TextLabel" {
		Name = "Cap",
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		FontFace = Parts.Roboto,
		Size = UDim2.fromOffset(0, CAP),
		Text = "",
		TextColor3 = Parts.Black,
		TextSize = 25,
		ZIndex = 3,
		New "UIPadding" { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) },
	}
	local frame: Frame = New "Frame" {
		Name = "KeyPrompt",
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.4,
		Size = UDim2.fromOffset(0, HEIGHT),
		Visible = false,
		side(0),
		side(1),
		New "Frame" {
			Name = "Inside",
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 0, 1, 0),
			New "UIPadding" { PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 20) },
			row(12),
			before,
			New "Frame" {
				Name = "Key",
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, CAP + DEEP),
				New "Frame" { -- its side, which the cap goes down into
					Name = "Base",
					BackgroundColor3 = Color3.fromRGB(120, 122, 128),
					Position = UDim2.fromOffset(0, DEEP),
					Size = UDim2.new(1, 0, 0, CAP),
					ZIndex = 2,
				},
				cap,
			},
			after,
		},
		New "UIBlur" {},
		Parts.fit(),
	}
	frame.Parent = parent
	return {
		frame = frame,
		set = function(press: Press?)
			frame.Visible = press ~= nil
			if press then
				cap.Text, after.Text = press.key, press.words
				before.Visible = press.before ~= nil
				before.Text = press.before or ""
			end
		end,
		press = function(time: number)
			cap.Position = UDim2.fromOffset(0, if time % EVERY < DOWN then DEEP else 0)
		end,
	}
end

return KeyPrompt
