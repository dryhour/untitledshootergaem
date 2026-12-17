-- The line saying how much buy time is left (RoundController).
local Players = game:GetService("Players")

local BuyTimer = {}

local label: TextLabel

local built = false
local function build()
	if built then
		return
	end
	built = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoundHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	label = Instance.new("TextLabel")
	label.Name = "BuyTime"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 146) -- under the bomb's banner
	label.Size = UDim2.fromOffset(600, 24)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Visible = false
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- nil hides it.
function BuyTimer.set(text: string?)
	build()
	label.Visible = text ~= nil
	label.Text = text or ""
end

return BuyTimer
