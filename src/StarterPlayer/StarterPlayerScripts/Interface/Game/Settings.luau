-- Settings: a button at the top right that opens a small panel with sliders for the volume and the mouse
-- sensitivity (looking, and aiming down sights).
-- The mouse has to be free (V) to click it; locking it again closes the panel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)

local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(35, 35, 35)

local Settings = {}

local panel: Frame
local button: TextButton

type Slider = {
	track: Frame,
	fill: Frame,
	knob: Frame,
	value: TextLabel,
	hitbox: TextButton,
	min: number,
	max: number,
	read: () -> number,
	write: (number) -> (),
	show: (number) -> string,
}
local sliders: { Slider } = {}
local dragging: Slider? = nil

local function corner(object: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = object
end

local function label(name: string, text: string, size: number, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = DARK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = panel
	return l
end

local function setSlider(slider: Slider, value: number)
	value = math.clamp(value, slider.min, slider.max)
	slider.write(value)
	local along = (value - slider.min) / (slider.max - slider.min)
	slider.fill.Size = UDim2.fromScale(along, 1)
	slider.knob.Position = UDim2.fromScale(along, 0.5)
	slider.value.Text = slider.show(value)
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
	local value = label(name .. "Value", "", 14, Enum.Font.GothamBold)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -12, 0, top)
	value.Size = UDim2.fromOffset(60, 18)
	value.TextXAlignment = Enum.TextXAlignment.Right

	local track = Instance.new("Frame")
	track.Name = name .. "Slider"
	track.Position = UDim2.fromOffset(12, top + 28)
	track.Size = UDim2.new(1, -24, 0, 8)
	track.BackgroundColor3 = Color3.fromRGB(215, 215, 215)
	track.Parent = panel
	corner(track, UDim.new(1, 0))
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = DARK
	fill.Parent = track
	corner(fill, UDim.new(1, 0))
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = WHITE
	knob.ZIndex = 2
	knob.Parent = track
	corner(knob, UDim.new(1, 0))
	local rim = Instance.new("UIStroke")
	rim.Color = DARK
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
	}
	table.insert(sliders, slider)
	setSlider(slider, slider.read())
end

function Settings.init(_self)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- over the HUD and the mouse hint

	button = Instance.new("TextButton")
	button.Name = "SettingsButton"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -10, 0, 10)
	button.Size = UDim2.fromOffset(100, 34)
	button.BackgroundColor3 = WHITE
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextColor3 = DARK
	button.Text = "Settings"
	button.Parent = gui
	corner(button, UDim.new(0, 6))
	Button.animate(button)

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -10, 0, 52)
	panel.Size = UDim2.fromOffset(240, 92) -- set once the sliders are in
	panel.BackgroundColor3 = WHITE
	panel.Visible = false
	panel.Parent = gui
	corner(panel, UDim.new(0, 6))

	local title = label("Title", "Settings", 18, Enum.Font.GothamBold)
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 22)
	addSlider("Volume", 0, {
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
	})
	addSlider("Sensitivity", 1, {
		min = Sensitivity.MinHip,
		max = Sensitivity.MaxHip,
		read = function()
			return Sensitivity.hip
		end,
		write = function(value)
			Sensitivity.hip = value
			Sensitivity.apply() -- a gun in hand sets it again each frame
		end,
		show = function(value)
			return string.format("%.2fx", value)
		end,
	})
	addSlider("Aim sensitivity", 2, {
		min = Sensitivity.MinAim,
		max = Sensitivity.MaxAim,
		read = function()
			return Sensitivity.aim
		end,
		write = function(value)
			Sensitivity.aim = value
		end,
		show = function(value)
			return string.format("%.2fx", value)
		end,
	})
	panel.Size = UDim2.fromOffset(240, 40 + 52 * #sliders)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function Settings.start(_self)
	button.Activated:Connect(function()
		panel.Visible = not panel.Visible
		dragging = nil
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
			panel.Visible = false
			dragging = nil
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
