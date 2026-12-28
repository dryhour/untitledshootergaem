-- The friends panel on the right edge of the menu, and how it opens. Closed, only the `rail` it is given (Menu/Rail) shows, or
-- on a phone, which has no room for that, a tab with its name.
--   Mouse: it opens when the mouse comes near the edge and closes when it has left the panel. The area that keeps it open
--     reaches further than the one that opens it, and both take a moment, so it doesn't flicker at the edge.
--   Touch: the tab is pressed to open it; pressing its X, or anywhere else, closes it.
--   Gamepad: Y opens and closes it, B closes it.
-- Sidebar.new(gui, rail), where `gui` is all of the screen in the menu's pixels (Stage), returns { content (put things in it),
-- badge(text), shape(...), open(), isOpen(), hold(on) (stays as it is), WIDTH and SMALL (of the content, and on a phone),
-- onMoved (called with whether it is open now) }.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)

local Sidebar = {}

Sidebar.WIDTH, Sidebar.SMALL = 394, 276
local NEAR = 34 -- the mouse this close to the edge opens it
local AWAY = 28 -- and this far outside the open panel closes it
local OPEN_AFTER, CLOSE_AFTER = 0.06, 0.22 -- seconds it has to be there first
local SLIDE = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

function Sidebar.new(gui: GuiObject, rail: GuiObject)
	local open, held = false, false
	local asked = false -- opened by a button elsewhere: it stays until the mouse has been in it
	local shut = false -- closed by its X: it stays until the mouse has left the edge
	local width, edge, scale = 446, 24, 1
	local self = { onMoved = nil :: ((boolean) -> ())? }

	local padding = New "UIPadding" { PaddingBottom = UDim.new(0, 12) }
	local layout = New "UIListLayout" { SortOrder = Enum.SortOrder.LayoutOrder }
	local content = New "ScrollingFrame" {
		Name = "Content",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		layout,
		padding,
	}
	self.content = content
	local header = Kit.header()
	header.title.Text = "Friends"
	header.frame.BackgroundTransparency = 0.1
	local corner, cross = Kit.close(36)
	corner.Parent = header.frame
	Button.animate(cross)
	local body = Kit.panel({ Name = "Window", BackgroundTransparency = 0.1, content }, 0.24)
	local panel = Kit.holder("Sidebar", {
		Active = true,
		Position = UDim2.fromScale(1, 0),
		Visible = false, -- so a gamepad can't get to it while it is closed
		ZIndex = 2,
		Parent = gui,
		header.frame,
		body,
	})

	local label = Kit.text(12, {
		Name = "Label",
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
		BackgroundColor3 = Color3.new(0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		Selectable = false, -- Y opens it
		label,
		rail,
		Parent = gui,
	}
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

	local function byMouse(): boolean
		return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end

	local function place(slide: boolean)
		local goal = UDim2.new(1, if open then -width - edge else 10, 0, panel.Position.Y.Offset)
		if slide then
			TweenService:Create(panel, SLIDE, { Position = goal }):Play()
		else
			panel.Position = goal
		end
		away.Visible = open and (asked or not byMouse())
		strip.Visible = not open
	end

	local function set(now: boolean)
		if now == open then
			return
		end
		open = now
		asked = asked and now
		if open then
			panel.Visible = true
		else
			task.delay(SLIDE.Time, function()
				if not open then
					panel.Visible = false
				end
			end)
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(panel) then
				GuiService.SelectedObject = nil
			end
		end
		place(true)
		if self.onMoved then
			self.onMoved(open)
		end
	end

	strip.Activated:Connect(function()
		set(true)
	end)
	away.Activated:Connect(function()
		set(false)
	end)
	cross.Activated:Connect(function()
		shut = true
		set(false)
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		place(false)
	end)

	local mouse = Players.LocalPlayer:GetMouse()
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if held or not byMouse() then
			since = 0
			return
		end
		local right = gui.AbsolutePosition.X + gui.AbsoluteSize.X
		local top = strip.AbsolutePosition.Y
		local reach = (if open then width + edge + AWAY else NEAR) * scale
		local there = mouse.X >= right - reach and mouse.Y >= top - (if open then AWAY * scale else 0)
		if asked then
			if not there then
				since = 0
				return
			end
			asked, away.Visible = false, false
		end
		if shut then
			if there then
				return
			end
			shut = false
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

	-- What the tab says after its name.
	function self.badge(text: string)
		label.Text = if text == "" then "FRIENDS" else `FRIENDS  ·  {text}`
	end

	-- Where it starts, how much shows while it is closed, whether that is the rail, how much the screen is scaled, and
	-- whether it is a phone's.
	function self.shape(top: number, shown: number, railed: boolean, zoom: number, small: boolean)
		scale = zoom
		local inset = if small then 10 else 22
		width, edge = (if small then Sidebar.SMALL else Sidebar.WIDTH) + inset * 2 + 8, if small then 8 else 24
		local tall, gap = if small then 34 else 60, if small then 6 else 10
		panel.Position = UDim2.new(1, 0, 0, top)
		panel.Size = UDim2.new(0, width, 1, -top - (if small then 8 else 28))
		header.frame.Size = UDim2.new(1, 0, 0, tall)
		header.fit(tall, small, false)
		local size = if small then 22 else 36
		corner.Size, corner.Position = UDim2.fromOffset(size, size), UDim2.new(1, -size - (if small then 8 else 24), 0, (tall - size) / 2)
		body.Position, body.Size = UDim2.fromOffset(0, tall + gap), UDim2.new(1, 0, 1, -tall - gap)
		content.Position, content.Size = UDim2.fromOffset(inset, if small then 8 else 20), UDim2.new(1, -inset - 4, 1, if small then -12 else -28)
		padding.PaddingRight = UDim.new(0, inset + 4)
		layout.Padding = UDim.new(0, if small then 10 else 16)
		strip.Position, strip.Size = UDim2.new(1, 0, 0, top), UDim2.new(0, shown, 1, -top)
		strip.BackgroundTransparency = if railed then 1 else 0.45
		label.Visible, rail.Visible = not railed, railed
		place(false)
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

	self.badge("")
	return self
end

return Sidebar
