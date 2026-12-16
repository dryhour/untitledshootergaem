-- Settings: a button at the top right that opens a small panel with a volume slider.
-- The mouse has to be free (V) to click it; locking it again closes the panel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Volume = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Volume"))
local MouseController = require(script.Parent.MouseController)

local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(35, 35, 35)

local SettingsController = {}

local panel: Frame, track: Frame, fill: Frame, knob: Frame, percent: TextLabel, hitbox: TextButton
local button: TextButton
local dragging = false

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

local function setVolume(volume: number)
	volume = math.clamp(volume, 0, 1)
	Volume.master().Volume = volume
	fill.Size = UDim2.fromScale(volume, 1)
	knob.Position = UDim2.fromScale(volume, 0.5)
	percent.Text = `{math.round(volume * 100)}%`
end

-- Where along the slider the pointer is (0 to 1).
local function slideTo(x: number)
	setVolume((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1))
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

function SettingsController.init(_self)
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

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -10, 0, 52)
	panel.Size = UDim2.fromOffset(240, 92)
	panel.BackgroundColor3 = WHITE
	panel.Visible = false
	panel.Parent = gui
	corner(panel, UDim.new(0, 6))

	local title = label("Title", "Settings", 18, Enum.Font.GothamBold)
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 22)
	local name = label("VolumeLabel", "Volume", 14, Enum.Font.Gotham)
	name.Position = UDim2.fromOffset(12, 38)
	name.Size = UDim2.fromOffset(120, 18)
	percent = label("VolumeValue", "", 14, Enum.Font.GothamBold)
	percent.AnchorPoint = Vector2.new(1, 0)
	percent.Position = UDim2.new(1, -12, 0, 38)
	percent.Size = UDim2.fromOffset(60, 18)
	percent.TextXAlignment = Enum.TextXAlignment.Right

	track = Instance.new("Frame")
	track.Name = "Slider"
	track.Position = UDim2.fromOffset(12, 66)
	track.Size = UDim2.new(1, -24, 0, 8)
	track.BackgroundColor3 = Color3.fromRGB(215, 215, 215)
	track.Parent = panel
	corner(track, UDim.new(1, 0))
	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = DARK
	fill.Parent = track
	corner(fill, UDim.new(1, 0))
	knob = Instance.new("Frame")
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
	hitbox = Instance.new("TextButton")
	hitbox.Name = "Grab"
	hitbox.AnchorPoint = Vector2.new(0.5, 0.5)
	hitbox.Position = UDim2.fromScale(0.5, 0.5)
	hitbox.Size = UDim2.new(1, 16, 0, 28)
	hitbox.BackgroundTransparency = 1
	hitbox.AutoButtonColor = false
	hitbox.Text = ""
	hitbox.ZIndex = 3
	hitbox.Parent = track

	setVolume(Volume.master().Volume)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function SettingsController.start(_self)
	button.Activated:Connect(function()
		panel.Visible = not panel.Visible
		dragging = false
	end)
	hitbox.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			slideTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		local moved = input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
		if dragging and moved then
			slideTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			dragging = false
		end
	end)
	MouseController:onChanged(function(free)
		if not free then
			panel.Visible = false
			dragging = false
		end
	end)

	for _, root in { workspace, SoundService, Players.LocalPlayer:WaitForChild("PlayerGui") } do
		for _, d in root:GetDescendants() do
			adopt(d)
		end
		root.DescendantAdded:Connect(adopt)
	end
end

return SettingsController
