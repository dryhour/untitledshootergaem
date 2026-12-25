-- The frame rate and the ping, small, beside the Settings button. Settings turns it on (ComfortSettings).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Parts = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Parts"))
local Hud = require(script.Parent.Hud)

local EVERY = 0.5 -- seconds between new numbers

local Performance = {}

function Performance.start(_self)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "PerformanceGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.Name = "Numbers"
	label.AnchorPoint = Vector2.new(1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.6
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Text = ""
	label.Parent = gui
	local function place() -- left of the Settings button, wherever that is
		local above = Parts.compact() and Keybinds.device() == "Touch"
		local big = Parts.pixels()
		label.TextSize = 12 * big
		label.Size = if above then UDim2.fromOffset(70, 42) else UDim2.fromOffset(70 * big, 34 * big)
		label.Position = if above
			then UDim2.new(1, -114, 0, math.min(6 - GuiService:GetGuiInset().Y, 10))
			else UDim2.new(1, -10 - 108 * big, 0, 10)
	end
	Parts.onScreen(label, place)
	Keybinds.onChanged(place)
	gui.Parent = player:WaitForChild("PlayerGui")

	local frames, since = 0, os.clock()
	RunService.PreRender:Connect(function()
		gui.Enabled = ComfortSettings.performance and not Hud.covered
		frames += 1
		local passed = os.clock() - since
		if passed >= EVERY then
			label.Text = `{math.round(frames / passed)} FPS\n{math.round(player:GetNetworkPing() * 1000)} MS`
			frames, since = 0, os.clock()
		end
	end)
end

return Performance
