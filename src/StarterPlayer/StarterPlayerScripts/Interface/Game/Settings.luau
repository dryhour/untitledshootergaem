-- Settings: a button at the top right that opens a panel in the middle of the screen, over a darkened game as
-- the shop is, with sliders for the volumes (Shared/Volume), the mouse sensitivity (looking, aiming down sights, and the cursor on a
-- placement map) and the minimap, switches for what is only on or off, and the way to the crosshair editor
-- (CrosshairEditor) and the keybind editor (KeybindEditor), each of which takes the panel's place. A slider's value can also be typed in exactly: click the number. They are saved (SettingsService) and come back next time.
-- The mouse has to be free (V) to click it; locking it again, or clicking outside the panel, closes it. It grows
-- out sideways as it opens (Pop).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local CrosshairSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrosshairSettings"))
local VignetteSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VignetteSettings"))
local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))
local MinimapSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MinimapSettings"))
local ViewmodelSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ViewmodelSettings"))
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)
local Parts = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Parts"))
local Pop = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Pop"))
local Style = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Crates"):WaitForChild("Style"))
local Hud = require(script.Parent.Hud)
local CrosshairEditor = require(script.Parent:WaitForChild("CrosshairEditor"))
local KeybindEditor = require(script.Parent:WaitForChild("KeybindEditor"))

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SHEER = 0.4 -- how see-through the black boxes are (the panel, and the Settings button)
local SAVE_AFTER = 1 -- seconds without a change before they are sent to be saved
local WIDTH = 420 -- of the panel
local SLIDER_ROW, TOGGLE_ROW = 52, 34 -- how tall each is
local FLIP = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- of a switch
local ROOM = 0.8 -- of the screen's height it can have, on a short screen (it scrolls then)

local Settings = {}

local networker: any = nil
local saveId = 0
local loaded = false -- the saved ones have come (or there were none): only then is anything saved

local panel: ScrollingFrame
local content = 0 -- how tall everything in the panel is; while it is built, where the next thing goes
local shade: ScreenGui
local gui: ScreenGui
local button: TextButton

type Slider = {
	key: string, -- what it is called when saved
	track: Frame,
	fill: Frame,
	knob: Frame,
	value: TextBox,
	hitbox: TextButton,
	min: number,
	max: number,
	read: () -> number,
	write: (number) -> (),
	show: (number) -> string,
	parse: (string) -> number?,
}
local sliders: { Slider } = {}
local dragging: Slider? = nil

type Toggle = {
	key: string, -- what it is called when saved
	read: () -> boolean,
	write: (boolean) -> (),
	show: (boolean) -> (),
}
local toggles: { Toggle } = {}

local focused = true -- the game's window is the one in front
local function applyMute()
	Volume.mute(ComfortSettings.mutefocus and not focused)
end

local function label(name: string, text: string, size: number, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = WHITE
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = panel
	return l
end

-- Sends everything to be saved, SAVE_AFTER seconds after the last change.
local function save()
	if not loaded or not networker then
		return
	end
	saveId += 1
	local id = saveId
	task.delay(SAVE_AFTER, function()
		if id ~= saveId then
			return
		end
		local values = {}
		for _, slider in sliders do
			values[slider.key] = slider.read()
		end
		for _, toggle in toggles do
			values[toggle.key] = toggle.read()
		end
		networker:fire("save", values)
	end)
end

-- The same for the crosshairs.
local crosshairId = 0
local function saveCrosshair()
	if not loaded or not networker then
		return
	end
	crosshairId += 1
	local id = crosshairId
	task.delay(SAVE_AFTER, function()
		if id == crosshairId then
			networker:fire("saveCrosshair", CrosshairSettings.pack(CrosshairSettings.mine))
		end
	end)
end

-- And for the keys.
local keysId = 0
local function saveKeybinds()
	if not loaded or not networker then
		return
	end
	keysId += 1
	local id = keysId
	task.delay(SAVE_AFTER, function()
		if id == keysId then
			networker:fire("saveKeybinds", Keybinds.pack())
		end
	end)
end

local function setSlider(slider: Slider, value: number)
	if value ~= value then
		value = slider.read() -- not a number
	end
	value = math.clamp(value, slider.min, slider.max)
	slider.write(value)
	local along = (value - slider.min) / (slider.max - slider.min)
	slider.fill.Size = UDim2.fromScale(along, 1)
	slider.knob.Position = UDim2.fromScale(along, 0.5)
	slider.value.Text = slider.show(value)
	save()
end

-- A sensitivity, shown with as many decimals as it needs (up to three).
local function exact(value: number): string
	local text = string.format("%.3f", value):gsub("0+$", ""):gsub("%.$", "")
	return text
end

-- Where along the slider the pointer is.
local function slideTo(slider: Slider, x: number)
	local along = math.clamp((x - slider.track.AbsolutePosition.X) / math.max(slider.track.AbsoluteSize.X, 1), 0, 1)
	setSlider(slider, slider.min + (slider.max - slider.min) * along)
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- Our own sounds don't use these (Shared/Audio): it is for what is left, Roblox's own character sounds.
local function adopt(instance: Instance)
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		instance.SoundGroup = Volume.robloxSounds()
	end
end

-- One labelled slider, under what is in the panel already.
local function addSlider(name: string, spec: any)
	local top = content
	content += SLIDER_ROW
	local title = label(name .. "Label", name, 14, Enum.Font.Gotham)
	title.Position = UDim2.fromOffset(12, top)
	title.Size = UDim2.fromOffset(150, 18)
	-- the number: click it to type one in
	local value = Instance.new("TextBox")
	value.Name = name .. "Value"
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -12, 0, top - 2)
	value.Size = UDim2.fromOffset(64, 22)
	value.BackgroundColor3 = BLACK
	value.BackgroundTransparency = 0.5
	value.BorderSizePixel = 0
	value.Font = Enum.Font.GothamBold
	value.TextSize = 14
	value.TextColor3 = WHITE
	value.PlaceholderColor3 = Color3.fromRGB(170, 170, 170)
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.ClearTextOnFocus = true
	value.PlaceholderText = "type"
	value.Text = ""
	value.Parent = panel

	local track = Instance.new("Frame")
	track.Name = name .. "Slider"
	track.Position = UDim2.fromOffset(12, top + 28)
	track.Size = UDim2.new(1, -24, 0, 8)
	track.BackgroundColor3 = WHITE
	track.BackgroundTransparency = 0.75
	track.BorderSizePixel = 0
	track.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = WHITE
	fill.BorderSizePixel = 0
	fill.Parent = track
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = WHITE
	knob.BorderSizePixel = 0
	knob.ZIndex = 2
	knob.Parent = track
	local rim = Instance.new("UIStroke")
	rim.Color = BLACK
	rim.Thickness = 2
	rim.Parent = knob
	-- a taller invisible strip over the slider, so it is easy to grab
	local hitbox = Instance.new("TextButton")
	hitbox.Name = "Grab"
	hitbox.AnchorPoint = Vector2.new(0.5, 0.5)
	hitbox.Position = UDim2.fromScale(0.5, 0.5)
	hitbox.Size = UDim2.new(1, 16, 0, 28)
	hitbox.BackgroundTransparency = 1
	hitbox.AutoButtonColor = false
	hitbox.Text = ""
	hitbox.ZIndex = 3
	hitbox.Parent = track

	local slider: Slider = {
		key = spec.key,
		track = track,
		fill = fill,
		knob = knob,
		value = value,
		hitbox = hitbox,
		min = spec.min,
		max = spec.max,
		read = spec.read,
		write = spec.write,
		show = spec.show,
		parse = spec.parse or tonumber,
	}
	table.insert(sliders, slider)
	setSlider(slider, slider.read())
	value.FocusLost:Connect(function()
		local typed = slider.parse(value.Text)
		setSlider(slider, typed or slider.read()) -- something that isn't a number puts the old one back
	end)
end

-- A slider for one of the volumes of Shared/Volume, saved as `key`.
local function addVolume(name: string, key: string, group: string)
	addSlider(name, {
		key = key,
		min = 0,
		max = 1,
		read = function()
			return Volume.get(group)
		end,
		write = function(value)
			Volume.set(group, value)
		end,
		show = function(value)
			return `{math.round(value * 100)}%`
		end,
		parse = function(text)
			local number = tonumber((string.gsub(text, "%%", "")))
			return if number then number / 100 else nil
		end,
	})
end

-- A heading over the settings under it.
local function addHeader(text: string)
	local heading = label(text .. "Header", text, 12, Enum.Font.GothamBold)
	heading.TextColor3 = Style.Soft
	heading.Position = UDim2.fromOffset(12, content + 6)
	heading.Size = UDim2.new(1, -24, 0, 18)
	content += 30
end

local function setToggle(toggle: Toggle, on: boolean)
	toggle.write(on)
	toggle.show(on)
	save()
end

-- A switch, for what is only ever on or off. Clicking anywhere along its row flips it.
local function addToggle(name: string, key: string, read: () -> boolean, write: (boolean) -> ())
	local row = Instance.new("TextButton")
	row.Name = name .. "Toggle"
	row.Position = UDim2.fromOffset(0, content)
	row.Size = UDim2.new(1, 0, 0, TOGGLE_ROW)
	row.BackgroundTransparency = 1
	row.AutoButtonColor = false
	row.Text = ""
	row.Parent = panel
	local title = label(name .. "Label", name, 14, Enum.Font.Gotham)
	title.Position = UDim2.fromOffset(12, 0)
	title.Size = UDim2.new(1, -82, 1, 0)
	title.Parent = row
	-- the same switch as the crosshair editor's
	local switch = Instance.new("Frame")
	switch.Name = "Switch"
	switch.AnchorPoint = Vector2.new(1, 0.5)
	switch.Position = UDim2.new(1, -13, 0.5, 0)
	switch.Size = UDim2.fromOffset(46, 22)
	switch.BorderSizePixel = 0
	switch.Parent = row
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Transparency = 0.6
	stroke.Parent = switch
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = WHITE
	knob.BorderSizePixel = 0
	knob.Parent = switch

	local toggle: Toggle = {
		key = key,
		read = read,
		write = write,
		show = function(on)
			TweenService:Create(switch, FLIP, {
				BackgroundColor3 = if on then Style.Good else BLACK,
				BackgroundTransparency = if on then 0.1 else 0.5,
			}):Play()
			TweenService:Create(knob, FLIP, { Position = UDim2.new(if on then 1 else 0, if on then -12 else 12, 0.5, 0) }):Play()
		end,
	}
	table.insert(toggles, toggle)
	toggle.show(read())
	row.Activated:Connect(function()
		setToggle(toggle, not toggle.read())
	end)
	content += TOGGLE_ROW
end

-- A switch for one of ComfortSettings.
local function addComfort(name: string, key: string)
	local values = ComfortSettings :: { [string]: boolean }
	addToggle(name, key, function()
		return values[key]
	end, function(on)
		values[key] = on
		applyMute() -- one of them is about the sound
	end)
end

function Settings.init(_self)
	gui = Instance.new("ScreenGui")
	gui.Name = "SettingsGui"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- over the HUD and the mouse hint

	button = Instance.new("TextButton")
	button.Name = "SettingsButton"
	button.AnchorPoint = Vector2.new(1, 0)
	button.BackgroundColor3 = BLACK -- a see-through black box, as the kill feed's rows under it
	button.BackgroundTransparency = SHEER
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextColor3 = WHITE
	button.Text = "Settings"
	local function placeButton()
		-- on a phone it is up beside Roblox's own buttons, big enough for a finger, with the kill feed's room for ours
		local above = Parts.compact() and Keybinds.device() == "Touch"
		local inset = GuiService:GetGuiInset().Y
		-- (sized here rather than with a UIScale, which Button.animate would take for its own)
		local big = Parts.pixels()
		button.Size = if above then UDim2.fromOffset(96, 42) else UDim2.fromOffset(100 * big, 34 * big)
		button.TextSize = 16 * big
		-- (Button.animate moves its anchor to the middle, so this goes by wherever the anchor is)
		local top = if above then math.min(6 - inset, 10) else 10
		local anchor = button.AnchorPoint
		button.Position = UDim2.new(
			1,
			-10 - (1 - anchor.X) * button.Size.X.Offset,
			0,
			top + anchor.Y * button.Size.Y.Offset
		)
	end
	Parts.onScreen(gui, placeButton)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeButton)
	Keybinds.onChanged(placeButton)
	button.Parent = gui
	Button.animate(button)
	placeButton()

	panel = Instance.new("ScrollingFrame")
	panel.BorderSizePixel = 0
	panel.ScrollBarThickness = 5
	panel.ScrollBarImageColor3 = WHITE
	panel.ScrollingDirection = Enum.ScrollingDirection.Y
	panel.AutomaticCanvasSize = Enum.AutomaticSize.None
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, 92) -- set once the sliders are in
	panel.BackgroundColor3 = BLACK
	panel.BackgroundTransparency = SHEER
	panel.Visible = false
	Parts.fit().Parent = panel
	panel.Parent = gui

	local title = label("Title", "Settings", 18, Enum.Font.GothamBold)
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 22)
	content = 38
	addHeader("SOUND")
	addVolume("Master volume", "volume", "Master")
	addVolume("Music", "music", "Music")
	addVolume("Sound effects", "sfx", "SFX")
	addVolume("Ambient", "ambient", "Ambient")
	addVolume("Interface", "ui", "UI")
	addHeader("LOOKING")
	addSlider("Sensitivity", {
		key = "hip",
		min = Sensitivity.MinHip,
		max = Sensitivity.MaxHip,
		read = function()
			return Sensitivity.hip
		end,
		write = function(value)
			Sensitivity.hip = value
			Sensitivity.apply() -- a gun in hand sets it again each frame
		end,
		show = exact,
	})
	addSlider("ADS sensitivity", {
		key = "aim",
		min = Sensitivity.MinAim,
		max = Sensitivity.MaxAim,
		read = function()
			return Sensitivity.aim
		end,
		write = function(value)
			Sensitivity.aim = value
		end,
		show = exact,
	})
	addSlider("Map sensitivity", {
		key = "map",
		min = Sensitivity.MinMap,
		max = Sensitivity.MaxMap,
		read = function()
			return Sensitivity.map
		end,
		write = function(value)
			Sensitivity.map = value
		end,
		show = exact,
	})
	addHeader("MINIMAP")
	addSlider("Map zoom", {
		key = "mapzoom",
		min = MinimapSettings.MinZoom,
		max = MinimapSettings.MaxZoom,
		read = function()
			return MinimapSettings.zoom
		end,
		write = function(value)
			MinimapSettings.zoom = value
		end,
		show = function(value)
			return `{math.round(value)}`
		end,
	})
	addSlider("Map size", { -- how big the minimap in the corner is
		key = "mapsize",
		min = MinimapSettings.MinSize,
		max = MinimapSettings.MaxSize,
		read = function()
			return MinimapSettings.size
		end,
		write = function(value)
			MinimapSettings.size = value
		end,
		show = function(value)
			return `{math.round(value * 100)}%`
		end,
		parse = function(text)
			local number = tonumber((string.gsub(text, "%%", "")))
			return if number and number > 3 then number / 100 else number
		end,
	})
	addToggle("Map follows you", "mapmode", function() -- off: the whole map, held still
		return MinimapSettings.zoomed
	end, function(on)
		MinimapSettings.zoomed = on
	end)
	addHeader("GAMEPLAY")
	addSlider("Weapon left / right", { -- of what is in our hands, from where it is held by itself
		key = "viewside",
		min = ViewmodelSettings.MinSide,
		max = ViewmodelSettings.MaxSide,
		read = function()
			return ViewmodelSettings.side
		end,
		write = function(value)
			-- easy to put back in the middle
			ViewmodelSettings.side = if math.abs(value) < ViewmodelSettings.MaxSide * 0.03 then 0 else value
		end,
		show = function(value)
			local percent = math.round(value / ViewmodelSettings.MaxSide * 100)
			return if math.abs(percent) < 3 then "0" else tostring(percent)
		end,
		parse = function(text)
			local number = tonumber(text)
			return if number then number / 100 * ViewmodelSettings.MaxSide else nil
		end,
	})
	addComfort("Reload by itself when empty", "autoreload")
	addComfort("Mouse wheel changes weapon", "scrollswap")
	addComfort("Mute when the game isn't in focus", "mutefocus")
	addHeader("HUD")
	addComfort("Fade out the loadout", "fadeloadout")
	addComfort("Hitmarker", "hitmarker")
	addComfort("HUD moves with the camera", "hudsway")
	addComfort("HUD glitch effect", "hudglitch")
	addComfort("Show FPS and ping", "performance")
	addHeader("SCREEN EFFECTS")
	addToggle("Vignette", "vignette", function()
		return VignetteSettings.enabled
	end, function(on)
		VignetteSettings.enabled = on
	end)
	addComfort("Headshot kill flash", "headflash")
	-- under them, the way to the two editors
	Style.button("EDIT CROSSHAIR", true, {
		Name = "EditCrosshair",
		Position = UDim2.fromOffset(12, content + 4),
		Size = UDim2.new(1, -24, 0, 34),
		Parent = panel,
	}).Activated:Connect(function()
		dragging = nil
		Pop.close(panel)
		CrosshairEditor:setOpen(true)
	end)
	content += 42
	Style.button("EDIT KEYBINDS", true, {
		Name = "EditKeybinds",
		Position = UDim2.fromOffset(12, content + 4),
		Size = UDim2.new(1, -24, 0, 34),
		Parent = panel,
	}).Activated:Connect(function()
		dragging = nil
		Pop.close(panel)
		KeybindEditor:setOpen(true)
	end)
	content += 50
	panel.CanvasSize = UDim2.fromOffset(0, content)

	-- behind it, a screen of its own that darkens the whole game (as the shop's does); clicking it closes the panel
	shade = Instance.new("ScreenGui")
	shade.Name = "SettingsShade"
	shade.ResetOnSpawn = false
	shade.DisplayOrder = gui.DisplayOrder - 1
	shade.ScreenInsets = Enum.ScreenInsets.None
	shade.Enabled = false
	local dark = Instance.new("TextButton")
	dark.Name = "Background"
	dark.Text = ""
	dark.AutoButtonColor = false
	dark.BackgroundColor3 = Color3.new(0, 0, 0)
	dark.BackgroundTransparency = 0.5
	dark.BorderSizePixel = 0
	dark.Size = UDim2.fromScale(1, 1)
	dark.Parent = shade
	local blur = Instance.new("UIBlur")
	blur.Strength = Enum.UIBlurStrength.Medium
	blur.Parent = dark
	dark.Activated:Connect(function()
		Settings:setOpen(false)
	end)

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	CrosshairEditor:build(gui, saveCrosshair, function()
		Settings:setOpen(false)
	end)
	KeybindEditor:build(gui, saveKeybinds, function()
		Settings:setOpen(false)
	end)
	shade.Parent = playerGui
	gui.Parent = playerGui
end

-- Opens or closes the panel.
function Settings.setOpen(_self, open: boolean)
	dragging = nil
	shade.Enabled = open
	if open then
		-- all of it, or as much as the screen has room for, and it scrolls
		local room = workspace.CurrentCamera.ViewportSize.Y * ROOM / Parts.pixels()
		Pop.open(panel, UDim2.fromOffset(WIDTH, math.clamp(room, math.min(content, 150), content)))
	else
		Pop.close(panel)
		CrosshairEditor:setOpen(false)
		KeybindEditor:setOpen(false)
	end
end

function Settings.isOpen(): boolean
	return shade ~= nil and shade.Enabled
end

-- What is open of it: the panel, or the editor in its place.
function Settings.panel(): GuiObject
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") and child ~= button and child.Visible then
			return child
		end
	end
	return panel
end

-- Called by SettingsService: what they saved last time (nil for each one they never changed).
function Settings.loaded(_self, values: any)
	if typeof(values) == "table" then
		for _, slider in sliders do
			local value = values[slider.key]
			if type(value) == "number" then
				setSlider(slider, value)
			end
		end
		for _, toggle in toggles do
			local value = values[toggle.key]
			if type(value) == "boolean" then
				setToggle(toggle, value)
			end
		end
		if values.keybinds then
			Keybinds.unpack(values.keybinds)
		end
		local saved = CrosshairSettings.unpack(values.crosshair)
		if saved then
			CrosshairSettings.mine = saved
			CrosshairEditor:refresh()
		end
	end
	loaded = true
end

function Settings.start(self)
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
		applyMute()
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
		applyMute()
	end)
	task.spawn(function() -- it waits for SettingsService
		networker = Networker.client.new("SettingsService", self)
		networker:fire("ready")
	end)
	button.Activated:Connect(function()
		self:setOpen(not shade.Enabled)
	end)
	-- on a controller, the d-pad moves the slider that is selected
	UserInputService.InputBegan:Connect(function(input)
		local way = if input.KeyCode == Enum.KeyCode.DPadRight then 1 elseif input.KeyCode == Enum.KeyCode.DPadLeft then -1 else 0
		for _, slider in if way ~= 0 then sliders else {} do
			if GuiService.SelectedObject == slider.hitbox then
				setSlider(slider, math.clamp(slider.read() + way * (slider.max - slider.min) / 20, slider.min, slider.max))
			end
		end
	end)
	for _, slider in sliders do
		slider.hitbox.NextSelectionLeft, slider.hitbox.NextSelectionRight = slider.hitbox, slider.hitbox
		slider.value.Selectable = false
		slider.hitbox.InputBegan:Connect(function(input)
			if isPress(input) then
				dragging = slider
				slideTo(slider, input.Position.X)
			end
		end)
	end
	UserInputService.InputChanged:Connect(function(input)
		local moved = input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
		if dragging and moved then
			slideTo(dragging, input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			dragging = nil
		end
	end)
	MouseController:onChanged(function(free)
		if not free then
			self:setOpen(false)
		end
	end)
	-- gone while the shop (or agent select) covers the HUD, so it doesn't show over it
	RunService.Heartbeat:Connect(function()
		local covered = Hud.covered == true
		if gui.Enabled == covered then
			gui.Enabled = not covered
			if covered then
				self:setOpen(false)
			end
		end
	end)

	for _, root in { workspace, SoundService, Players.LocalPlayer:WaitForChild("PlayerGui") } do
		for _, d in root:GetDescendants() do
			adopt(d)
		end
		root.DescendantAdded:Connect(adopt)
	end
end

return Settings
