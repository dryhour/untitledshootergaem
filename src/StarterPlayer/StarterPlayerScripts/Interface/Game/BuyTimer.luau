-- The line saying how much buy time is left (RoundController): MainHud.BuyTimeLabel (see Hud), or a plain one
-- when the design has none.
local Players = game:GetService("Players")

local Hud = require(script.Parent.Hud)

local BuyTimer = {}

local label: TextLabel

local built = false
local function build()
	if built then
		return
	end
	built = true
	local designed = Hud.find("BuyTimeLabel")
	if designed and designed:IsA("TextLabel") then
		label = designed
	else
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
		label.Parent = gui
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
	label.Text = ""
	label.Visible = false
end

local resultText: string? = nil -- a round won or lost, in front of everything else for a while
local resultColor = Color3.new(1, 1, 1)
local resultUntil = 0

-- ROUND WON / ROUND LOST (BombController) in this same line, for `seconds`.
function BuyTimer.result(text: string, color: Color3, seconds: number)
	resultText, resultColor, resultUntil = text, color, os.clock() + seconds
end

-- nil hides it.
function BuyTimer.set(text: string?)
	build()
	if resultText and os.clock() < resultUntil then
		label.Visible = true
		label.Text = resultText
		label.TextColor3 = resultColor
		return
	end
	resultText = nil
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Visible = text ~= nil
	label.Text = text or ""
end

return BuyTimer
