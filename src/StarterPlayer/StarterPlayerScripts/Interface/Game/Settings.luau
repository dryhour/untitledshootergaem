-- Settings: a button at the top right that opens a panel in the middle of the screen, over a darkened game as
-- the shop is, with sliders for the volume and the mouse
-- sensitivity (looking, aiming down sights, and the cursor on a placement map). Each value can also be typed
-- in exactly: click the number. They are saved (SettingsService) and come back next time.
-- The mouse has to be free (V) to click it; locking it again, or clicking outside the panel, closes it. It grows
-- out sideways as it opens (Pop).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local CrosshairSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrosshairSettings"))
local VignetteSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VignetteSettings"))
local MinimapSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MinimapSettings"))
local KnifeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KnifeConfig"))
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)
local Pop = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Pop"))
local Hud = require(script.Parent.Hud)

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SHEER = 0.4 -- how see-through the black boxes are (the panel, and the Settings button)
local SAVE_AFTER = 1 -- seconds without a change before they are sent to be saved
local WIDTH = 420 -- of the panel
local MARGIN = 120 -- pixels kept free above and below it, on a short screen (it scrolls then)

local Settings = {}

local networker: any = nil
local saveId = 0
local loaded = false -- the saved ones have come (or there were none): only then is anything saved

local panel: ScrollingFrame
local content = 0 -- how tall everything in the panel is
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
		networker:fire("save", values)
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

-- Our own sounds are put in the volume group when they are made (GunSounds, Echo, FootstepController);
-- this catches everything else, such as Roblox's own character sounds.
local function adopt(instance: Instance)
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		instance.SoundGroup = Volume.group()
	end
end

-- One labelled slider, `row` places down the panel (0 is the first).
local function addSlider(name: string, row: number, spec: any)
	local top = 38 + row * 52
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

function Settings.init(_self)
	gui = Instance.new("ScreenGui")
	gui.Name = "SettingsGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- over the HUD and the mouse hint

	button = Instance.new("TextButton")
	button.Name = "SettingsButton"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -10, 0, 10)
	button.Size = UDim2.fromOffset(100, 34)
	button.BackgroundColor3 = BLACK -- a see-through black box, as the kill feed's rows under it
	button.BackgroundTransparency = SHEER
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextColor3 = WHITE
	button.Text = "Settings"
	button.Parent = gui
	Button.animate(button)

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
	panel.Parent = gui

	local title = label("Title", "Settings", 18, Enum.Font.GothamBold)
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 22)
	addSlider("Volume", 0, {
		key = "volume",
		min = 0,
		max = 1,
		read = function()
			return Volume.master().Volume
		end,
		write = function(value)
			Volume.master().Volume = value
		end,
		show = function(value)
			return `{math.round(value * 100)}%`
		end,
		parse = function(text)
			local number = tonumber((string.gsub(text, "%%", "")))
			return if number then number / 100 else nil
		end,
	})
	addSlider("Sensitivity", 1, {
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
	addSlider("ADS sensitivity", 2, {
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
	addSlider("Map sensitivity", 3, {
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
	addSlider("Map zoom", 4, {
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
	addSlider("Map view", 5, { -- fixed (the whole map, held still) or zoomed (follows you)
		key = "mapmode",
		min = 0,
		max = 1,
		read = function()
			return if MinimapSettings.zoomed then 1 else 0
		end,
		write = function(value)
			MinimapSettings.zoomed = value >= 0.5
		end,
		show = function(value)
			return if value >= 0.5 then "ZOOMED" else "FIXED"
		end,
		parse = function(text)
			local word = string.lower(text)
			if string.find(word, "fix") then
				return 0
			elseif string.find(word, "zoom") or string.find(word, "follow") then
				return 1
			end
			return tonumber(text)
		end,
	})
	addSlider("Map size", 6, { -- how big the minimap in the corner is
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
	-- the crosshair editor
	local function whole(value: number): string
		return tostring(math.round(value))
	end
	addSlider("Crosshair length", 7, {
		key = "xlength",
		min = CrosshairSettings.MinLength,
		max = CrosshairSettings.MaxLength,
		read = function()
			return CrosshairSettings.length
		end,
		write = function(value)
			CrosshairSettings.length = math.round(value)
		end,
		show = whole,
	})
	addSlider("Crosshair thickness", 8, {
		key = "xthick",
		min = CrosshairSettings.MinThickness,
		max = CrosshairSettings.MaxThickness,
		read = function()
			return CrosshairSettings.thickness
		end,
		write = function(value)
			CrosshairSettings.thickness = math.round(value)
		end,
		show = whole,
	})
	addSlider("Crosshair gap", 9, {
		key = "xgap",
		min = CrosshairSettings.MinGap,
		max = CrosshairSettings.MaxGap,
		read = function()
			return CrosshairSettings.gap
		end,
		write = function(value)
			CrosshairSettings.gap = math.round(value)
		end,
		show = whole,
	})
	addSlider("Crosshair opacity", 10, {
		key = "xalpha",
		min = 0,
		max = 1,
		read = function()
			return CrosshairSettings.opacity
		end,
		write = function(value)
			CrosshairSettings.opacity = value
		end,
		show = function(value)
			return `{math.round(value * 100)}%`
		end,
		parse = function(text)
			local number = tonumber((string.gsub(text, "%%", "")))
			return if number then number / 100 else nil
		end,
	})
	addSlider("Crosshair color", 11, {
		key = "xcolor",
		min = 1,
		max = #CrosshairSettings.COLORS,
		read = function()
			return CrosshairSettings.color
		end,
		write = function(value)
			CrosshairSettings.color = math.round(value)
		end,
		show = function(value)
			return CrosshairSettings.COLORS[math.round(value)][1]
		end,
		parse = function(text)
			local word = string.upper(text)
			for index, entry in CrosshairSettings.COLORS do
				if entry[1] == word then
					return index
				end
			end
			return tonumber(text)
		end,
	})
	addSlider("Crosshair dot", 12, {
		key = "xdot",
		min = 0,
		max = 1,
		read = function()
			return if CrosshairSettings.dot then 1 else 0
		end,
		write = function(value)
			CrosshairSettings.dot = value >= 0.5
		end,
		show = function(value)
			return if value >= 0.5 then "ON" else "OFF"
		end,
		parse = function(text)
			local word = string.lower(text)
			if word == "on" then
				return 1
			elseif word == "off" then
				return 0
			end
			return tonumber(text)
		end,
	})
	addSlider("Vignette", 13, {
		key = "vignette",
		min = 0,
		max = 1,
		read = function()
			return if VignetteSettings.enabled then 1 else 0
		end,
		write = function(value)
			VignetteSettings.enabled = value >= 0.5
		end,
		show = function(value)
			return if value >= 0.5 then "ON" else "OFF"
		end,
		parse = function(text)
			local word = string.lower(text)
			if word == "on" then
				return 1
			elseif word == "off" then
				return 0
			end
			return tonumber(text)
		end,
	})
	local knife = 1 -- which of KnifeConfig.Skins; the server (KnifeService) gives it once it is saved
	addSlider("Knife", 14, {
		key = "knife",
		min = 1,
		max = #KnifeConfig.Skins,
		read = function()
			return knife
		end,
		write = function(value)
			knife = math.round(value)
		end,
		show = function(value)
			return string.upper(KnifeConfig.Skins[math.round(value)].Name)
		end,
		parse = function(text)
			local word = string.lower((string.gsub(text, "[%s%-]", "")))
			for index, skin in KnifeConfig.Skins do
				if string.lower((string.gsub(skin.Name, "[%s%-]", ""))) == word then
					return index
				end
			end
			return tonumber(text)
		end,
	})
	content = 40 + 52 * #sliders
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
	shade.Parent = playerGui
	gui.Parent = playerGui
end

-- Opens or closes the panel.
function Settings.setOpen(_self, open: boolean)
	dragging = nil
	shade.Enabled = open
	if open then
		-- all of it, or as much as the screen has room for, and it scrolls
		local room = workspace.CurrentCamera.ViewportSize.Y - MARGIN * 2
		Pop.open(panel, UDim2.fromOffset(WIDTH, math.clamp(room, math.min(content, 150), content)))
	else
		Pop.close(panel)
	end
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
	end
	loaded = true
end

function Settings.start(self)
	task.spawn(function() -- it waits for SettingsService
		networker = Networker.client.new("SettingsService", self)
		networker:fire("ready")
	end)
	button.Activated:Connect(function()
		self:setOpen(not Pop.isOpen(panel))
	end)
	for _, slider in sliders do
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
