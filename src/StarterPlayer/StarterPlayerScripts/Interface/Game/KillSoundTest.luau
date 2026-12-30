-- In the ability test, beside its list: a button for each set of kill sounds (KillSounds), and below them one for each kill, to see and hear
-- it without shooting anyone. The set chosen stays on for real kills until we leave. The title folds it up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KillSounds = require(Shared:WaitForChild("KillSounds"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local MultiKill = require(script.Parent:WaitForChild("MultiKill"))

local ROW = 26
local TOP = 34
local WIDTH = 190
local PLAYS = { "1", "2", "3", "4", "5", "KNIFE" }

local KillSoundTest = {}

-- On AbilityTest's screen, with its panel's corner `right` pixels across and `top` down.
function KillSoundTest.start(gui: ScreenGui, right: number, top: number)
	local full = UDim2.fromOffset(WIDTH, TOP + (#KillSounds.Sets + 1) * ROW + 12)
	local panel = UI.panel(gui, { Position = UDim2.fromOffset(right, top), Size = full })
	local title = UI.button(panel, "KILL SOUNDS  (hide)", 13, {
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local rows = Instance.new("Frame")
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromOffset(8, TOP)
	rows.Size = UDim2.new(1, -16, 1, -TOP)
	rows.Parent = panel

	local buttons = {}
	local function refresh()
		for name, button in buttons do
			local on = name == KillSounds.current()
			button.BackgroundColor3 = if on then UI.Good else UI.White
			button.TextColor3 = if on then UI.White else UI.Text
		end
	end
	for index, set in KillSounds.Sets do
		local button = UI.button(rows, set.Name, 13, {
			Position = UDim2.fromOffset(0, (index - 1) * ROW + 2),
			Size = UDim2.new(1, 0, 0, ROW - 4),
		})
		UI.stroke(button)
		button.Activated:Connect(function()
			KillSounds.choose(set.Name)
			refresh()
			MultiKill.show(1)
		end)
		buttons[set.Name] = button
	end
	local at = 0
	for index, name in PLAYS do
		local width = if name == "KNIFE" then 49 else 25
		local button = UI.button(rows, name, 12, {
			Position = UDim2.fromOffset(at, #KillSounds.Sets * ROW + 6),
			Size = UDim2.fromOffset(width - 2, ROW - 4),
		})
		UI.stroke(button)
		button.Activated:Connect(function()
			MultiKill.show(if name == "KNIFE" then 1 else index, name == "KNIFE")
		end)
		at += width
	end
	refresh()
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled then
			KillSounds.keepAll()
		end
	end)

	local folded = false
	title.Activated:Connect(function()
		folded = not folded
		rows.Visible = not folded
		panel.Size = if folded then UDim2.fromOffset(WIDTH, TOP) else full
		title.Text = if folded then "KILL SOUNDS  (show)" else "KILL SOUNDS  (hide)"
	end)
end

return KillSoundTest
