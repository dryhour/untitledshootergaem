-- What the keys do for the ability or gadget in hand, or the camera we look through: a row of keys in the hints' dark
-- box (Prompt), just over the abilities at the bottom of the screen.
--   hints.set({ { "F", "DROP" }, ... }, title): nil hides it. The keys are named as they come, and shown as they are now
--   (Keybinds.hint). `title` is what it is about, first in the row.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local ControlHints = {}

local BOTTOM = 0.735 -- how far down the screen its bottom is: over the ability bar, its label and the prompts
local HEIGHT = 34 -- pixels, on a screen 1080 high
local SMALLEST = 0.7 -- of that, on a small screen: any less and it can't be read
local RISE = 0.2 -- how much higher it goes for each time the ability bar is bigger: as tall as that is

-- Keeps something as big as it is drawn on a screen 1080 high, but never under `least` of its size.
function ControlHints.scale(least: number?): UIScale
	return Parts.fit(function()
		return math.max(workspace.CurrentCamera.ViewportSize.Y / 1080, least or SMALLEST)
	end)
end

-- Keeps the bottom of `part` where the hints' is, or `above` it (parts of the screen's height): higher on a short screen,
-- where the ability bar is bigger (Parts.boost). `x`: pixels off the middle.
function ControlHints.place(part: GuiObject, above: number?, x: number?)
	Parts.onScreen(part, function()
		part.Position = UDim2.new(0.5, x or 0, BOTTOM - (Parts.boost() - 1) * RISE - (above or 0) * Parts.boost(), 0)
	end)
end

local function row(gap: number): UIListLayout
	return New "UIListLayout" {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	}
end

local function words(text: string, size: number, color: Color3, order: number): TextLabel
	return New "TextLabel" {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = Parts.Roboto,
		Size = UDim2.fromOffset(0, HEIGHT),
		Text = text,
		TextColor3 = color,
		TextSize = size,
	}
end

-- `position`: where it is, if not over the ability bar.
function ControlHints.new(parent: Instance, position: UDim2?): any
	local function side(right: number): Frame
		return New "Frame" {
			Name = "Side",
			AnchorPoint = Vector2.new(right, 0),
			BackgroundColor3 = Parts.White,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(right, 0),
			Size = UDim2.new(0, 3, 1, 0),
		}
	end
	local inside: Frame = New "Frame" {
		Name = "Inside",
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 0, 1, 0),
		New "UIPadding" { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) },
		row(20),
	}
	local frame: Frame = New "Frame" {
		Name = "ControlHints",
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(0, HEIGHT),
		Visible = false,
		side(0),
		inside,
		side(1),
		New "UIBlur" {},
		ControlHints.scale(),
	}
	if position then
		frame.Position = position
	else
		ControlHints.place(frame)
	end
	frame.Parent = parent

	local title = words("", 19, Parts.White, 0)
	title.Name = "Title"
	title.Parent = inside
	local shown = ""
	local function set(keys: { { string } }?, about: string?)
		frame.Visible = keys ~= nil
		if not keys then
			return
		end
		title.Visible = about ~= nil
		title.Text = about or ""
		local want = ""
		for _, key in keys do
			want ..= Keybinds.hint(key[1]) .. "=" .. key[2] .. ";"
		end
		if want == shown then
			return
		end
		shown = want
		for _, child in inside:GetChildren() do
			if child.Name == "Key" then
				child:Destroy()
			end
		end
		for i, key in keys do
			local cap = words(Keybinds.hint(key[1]), 16, Parts.Black, 1)
			cap.BackgroundColor3 = Parts.White
			cap.BackgroundTransparency = 0.1
			cap.BorderSizePixel = 0
			cap.Size = UDim2.fromOffset(0, 22)
			local pad = New "UIPadding" { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }
			pad.Parent = cap
			local item: Frame = New "Frame" {
				Name = "Key",
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				LayoutOrder = i,
				Size = UDim2.fromOffset(0, HEIGHT),
				row(7),
				cap,
				words(key[2], 17, Parts.White, 2),
			}
			item.Parent = inside
		end
	end
	return { frame = frame, set = set }
end

return ControlHints
