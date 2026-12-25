-- The frame rate and the ping, small, beside the Settings button. Settings turns it on (ComfortSettings).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))
local Parts = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Parts"))
local Hud = require(script.Parent.Hud)

local OVER = 0.25 -- seconds: the frame rate is worked out anew every frame, from the frames of the last this long
local EVERY = 0.5 -- seconds between looking at the ping, and at where the Settings button is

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
	local playerGui = player:WaitForChild("PlayerGui")
	local function place() -- left of the Settings button, wherever that is
		local settings = playerGui:FindFirstChild("SettingsGui")
		local button = settings and settings:FindFirstChild("SettingsButton") :: GuiObject?
		if button then
			local at = button.AbsolutePosition - gui.AbsolutePosition
			label.TextSize = 12 * math.min(Parts.pixels(), button.AbsoluteSize.Y / 30)
			label.Size = UDim2.fromOffset(90, button.AbsoluteSize.Y)
			label.Position = UDim2.fromOffset(at.X - 8, at.Y)
		end
	end
	gui.Parent = playerGui

	local times: { number } = {} -- how long each of the last frames took, oldest first
	local total = 0 -- all of those together
	local ping, slowAt = 0, -math.huge
	RunService.PreRender:Connect(function(dt: number)
		-- counted even while hidden, so it is right from the first frame it shows
		table.insert(times, dt)
		total += dt
		while #times > 1 and total - times[1] >= OVER do
			total -= table.remove(times, 1) :: number
		end
		gui.Enabled = ComfortSettings.performance and not Hud.covered
		if not gui.Enabled then
			return
		end
		local now = os.clock()
		if now - slowAt >= EVERY then
			slowAt = now
			ping = math.round(player:GetNetworkPing() * 1000)
			place()
		end
		label.Text = `{math.round(#times / math.max(total, 1e-4))} FPS\n{ping} MS`
	end)
end

return Performance
