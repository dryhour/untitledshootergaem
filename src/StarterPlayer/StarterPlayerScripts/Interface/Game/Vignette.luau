-- An inset shadow around the screen: the edges are shaded dark, fading out towards the middle. Four soft
-- bands, one along each side, so the corners are the darkest. Settings turns it on and off (VignetteSettings).
-- The same bands in white flash when you kill someone with a headshot, which has a setting of its own (ComfortSettings).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VignetteSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VignetteSettings"))
local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))

local BAND = 0.22 -- how far in each edge's shadow reaches, as a share of the screen's height (width, for the sides)
local DARKEST = 0.35 -- transparency right at the edge (0 is black)
local DISPLAY_ORDER = 2 -- over the world, under the HUD
local FLASH_BAND = 0.34 -- how far in the white flash reaches
local FLASH_EDGE = 0.15 -- its transparency right at the edge, at its brightest
local FLASH_TIME = 0.45 -- seconds it takes to fade

local flashBands: { Frame } = {}
local flashFade: Tween? = nil

local Vignette = {}

-- One band along an edge, fading from `edge` (a transparency) at the edge to nothing.
local function band(parent: Instance, name: string, position: UDim2, anchor: Vector2, size: UDim2, rotation: number, color: Color3, edge: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Active = false
	local fade = Instance.new("UIGradient")
	fade.Rotation = rotation -- 0 fades along X: dark on the left
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, edge),
		NumberSequenceKeypoint.new(0.5, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = frame
	frame.Parent = parent
	return frame
end

-- A screen of four bands, one along each side.
local function build(name: string, reach: number, color: Color3, edge: number, order: number): (ScreenGui, { Frame })
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edges
	gui.DisplayOrder = order
	local bands = {
		band(gui, "Left", UDim2.fromScale(0, 0), Vector2.new(0, 0), UDim2.new(reach * 0.6, 0, 1, 0), 0, color, edge),
		band(gui, "Right", UDim2.fromScale(1, 0), Vector2.new(1, 0), UDim2.new(reach * 0.6, 0, 1, 0), 180, color, edge),
		band(gui, "Top", UDim2.fromScale(0, 0), Vector2.new(0, 0), UDim2.new(1, 0, reach, 0), 90, color, edge),
		band(gui, "Bottom", UDim2.fromScale(0, 1), Vector2.new(0, 1), UDim2.new(1, 0, reach, 0), 270, color, edge),
	}
	return gui, bands
end

-- A white flash around the edges that fades away; another one while it fades starts it over.
function Vignette.flash(_self)
	if #flashBands == 0 then
		return -- not started yet
	end
	if not ComfortSettings.headflash then
		return
	end
	if flashFade then
		flashFade:Cancel()
	end
	local level = Instance.new("NumberValue") -- one tween for all four
	level.Changed:Connect(function(transparency)
		for _, frame in flashBands do
			frame.BackgroundTransparency = transparency
		end
	end)
	for _, frame in flashBands do
		frame.BackgroundTransparency = 0
	end
	local tween = TweenService:Create(level, TweenInfo.new(FLASH_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 })
	flashFade = tween
	tween.Completed:Once(function()
		level:Destroy()
	end)
	tween:Play()
end

function Vignette.start(_self)
	local gui = build("Vignette", BAND, Color3.new(0, 0, 0), DARKEST, DISPLAY_ORDER)
	gui.Enabled = VignetteSettings.enabled
	local flashGui, bands = build("HeadshotFlash", FLASH_BAND, Color3.new(1, 1, 1), FLASH_EDGE, DISPLAY_ORDER + 1)
	for _, frame in bands do
		frame.BackgroundTransparency = 1
	end
	flashBands = bands
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	flashGui.Parent = playerGui
	RunService.PreRender:Connect(function()
		gui.Enabled = VignetteSettings.enabled
	end)
end

return Vignette
