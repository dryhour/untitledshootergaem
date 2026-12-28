-- The bar on the right edge of the menu, and how it opens. Closed, only a strip with its name shows, or the `rail` it is given
-- (Menu/Rail) while shape() says how wide that is.
--   Mouse: it opens when the mouse comes near the edge and closes when it has left the bar. The area that keeps it open
--     reaches further than the one that opens it, and both take a moment, so it doesn't flicker at the edge.
--   Touch: a wider tab is pressed to open it; pressing it again, or anywhere else, closes it.
--   Gamepad: Y opens and closes it, B closes it.
-- Sidebar.new(gui), where `gui` is all of the screen, scaled by Parts.pixels, returns { content (put things in it), badge(text), isOpen(), hold(on) (stays as it is),
-- onMoved (called with whether it is open now, and how wide it is) }.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Style = require(script.Parent.Parent.Crates.Style)

local Sidebar = {}

local TOP = 66 -- pixels taken by the bar along the top of the menu, until shape() says
local WIDTH = 330
local STRIP, TAB = 18, 40 -- how much shows when closed; wider for a finger. (The pages leave 20 free.)
local NEAR = 34 -- the mouse this close to the edge opens it
local AWAY = 28 -- and this far outside the open bar closes it
local OPEN_AFTER, CLOSE_AFTER = 0.06, 0.22 -- seconds it has to be there first
local SLIDE = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

function Sidebar.new(gui: GuiObject, rail: GuiObject?)
	local open, held = false, false
	local asked = false -- opened by a button elsewhere: it stays until the mouse has been in it
	local top, wide = TOP, nil :: number?
	local self = { onMoved = nil :: ((boolean, number) -> ())? }

	local content = New "ScrollingFrame" {
		Name = "Content",
		Position = UDim2.fromOffset(14, 12),
		Size = UDim2.new(1, -20, 1, -20),
		BackgroundTransparency = 1,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false, -- so a gamepad can't get to it while it is closed
		New "UIListLayout" { Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder },
		New "UIPadding" { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 12) },
	}
	self.content = content
	local label = Style.text(11, {
		Name = "Label",
		Text = "SOCIAL",
		Rotation = -90,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(200, 16),
	})
	local strip = New "TextButton" {
		Name = "Strip",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Selectable = false, -- Y opens it
		Size = UDim2.new(0, STRIP, 1, 0),
		label,
	}
	if rail then
		rail.Visible = false
		rail.Parent = strip
	end
	local away = New "TextButton" { -- everywhere else, while it was opened by pressing
		Name = "Away",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = gui,
	}
	local bar = Style.panel {
		Name = "Sidebar",
		Active = true,
		Position = UDim2.new(1, -STRIP, 0, TOP),
		Size = UDim2.new(0, WIDTH, 1, -TOP),
		BackgroundTransparency = 0.45,
		ZIndex = 2,
		Parent = gui,
		content,
		strip,
	}

	local function byMouse(): boolean
		return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end

	local badge = ""
	local function name()
		local text = if badge == "" then "SOCIAL" else `SOCIAL  •  {badge}`
		label.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then `{text}  (Y)` else text
	end

	local function place()
		name()
		local shown = wide or if UserInputService.PreferredInput == Enum.PreferredInput.Touch then TAB else STRIP
		label.Visible = wide == nil
		if rail then
			rail.Visible = wide ~= nil
		end
		bar.Size = UDim2.new(0, WIDTH, 1, -top)
		strip.Size = UDim2.new(0, shown, 1, 0)
		TweenService:Create(bar, SLIDE, {
			Position = UDim2.new(1, if open then -WIDTH else -shown, 0, top),
			BackgroundTransparency = if open then 0.12 elseif wide then 1 else 0.45,
		}):Play()
		TweenService:Create(label, TweenInfo.new(0.15), { TextTransparency = if open then 1 else 0 }):Play()
		away.Visible = open and (asked or not byMouse())
		local line = bar:FindFirstChildOfClass("UIStroke")
		if line then
			line.Enabled = open or wide == nil
		end
		strip.Visible = not open
	end

	local function set(now: boolean)
		if now == open then
			return
		end
		open = now
		asked = asked and now
		if open then
			content.Visible = true
		else
			task.delay(SLIDE.Time, function()
				if not open then
					content.Visible = false
				end
			end)
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(bar) then
				GuiService.SelectedObject = nil
			end
		end
		place()
		if self.onMoved then
			self.onMoved(open, WIDTH)
		end
	end

	strip.Activated:Connect(function()
		set(true)
	end)
	away.Activated:Connect(function()
		set(false)
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)

	local mouse = Players.LocalPlayer:GetMouse()
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if held or not byMouse() then
			since = 0
			return
		end
		local right = gui.AbsolutePosition.X + gui.AbsoluteSize.X
		local top = bar.AbsolutePosition.Y
		local reach = (if open then WIDTH + AWAY else NEAR) * Parts.pixels()
		local there = mouse.X >= right - reach and mouse.Y >= top - (if open then AWAY else 0)
		if asked then
			if not there then
				since = 0
				return
			end
			asked, away.Visible = false, false
		end
		if there == open then
			since = 0
			return
		end
		since += dt
		if since >= (if there then OPEN_AFTER else CLOSE_AFTER) then
			since = 0
			set(there)
		end
	end)

	local context = Instance.new("InputContext")
	context.Name = "SocialContext"
	local function action(name: string, key: Enum.KeyCode, pressed: () -> ())
		local new = Instance.new("InputAction")
		new.Name = name
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = new
		new.Parent = context
		new.Pressed:Connect(pressed)
	end
	action("Toggle", Enum.KeyCode.ButtonY, function()
		if held then
			return
		end
		set(not open)
		if open then
			GuiService:Select(content)
		end
	end)
	action("Close", Enum.KeyCode.ButtonB, function()
		if not held then
			set(false)
		end
	end)
	context.Parent = gui

	-- What the strip says after its name.
	function self.badge(text: string)
		badge = text
		name()
	end

	-- Where it starts, and how much of it shows while it is closed; without that, the strip.
	function self.shape(newTop: number, newWide: number?)
		top, wide = newTop, newWide
		place()
	end

	function self.open()
		if not held and not open then
			asked = byMouse()
			set(true)
		end
	end

	function self.isOpen(): boolean
		return open
	end

	-- While something is over the menu, neither the mouse nor a button moves it.
	function self.hold(on: boolean)
		held = on
	end

	place()
	return self
end

return Sidebar
