-- Studio's test mode (FLAGS.ABILITY_TEST_MODE): a list on the left of the screen with every agent's abilities,
-- and a Q and an E button by each that puts it on that key, and along the bottom the gadgets, each straight
-- into the hand (the drone: left-click with it out). Free the mouse (V) to click; the title folds it up.
-- Meanwhile every ability is free (AbilityService). Shows only while the server says we are testing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local AbilityAim = require(script.Parent:WaitForChild("AbilityAim"))
local KillSoundTest = require(script.Parent:WaitForChild("KillSoundTest"))

local ROW = 26
local TOP = 34
local GADGETS = { "Drone", "C4", "BearTrap", "Flash", "Grenade", "Smoke" }

local player = Players.LocalPlayer

local AbilityTest = {}

function AbilityTest.start(_self)
	local entries = {}
	for _, id in Agents.Order do
		local agent = Agents.All[id]
		for _, entry in { agent.Ability, agent.Expensive } do
			if entry.Taken then
				continue -- (a Graverobber's other key: it comes with Graverob)
			end
			table.insert(entries, { item = entry.Item, name = entry.Name, agent = agent.Short })
		end
	end

	for _, entry in Agents.Unassigned do -- made, but no agent has it yet
		table.insert(entries, { item = entry.Item, name = entry.Name, agent = "-" })
	end

	local gui = UI.gui("AbilityTest", 4, player:WaitForChild("PlayerGui"))
	gui.Enabled = false
	local open = Vector2.new(250, TOP + (#entries + 2) * ROW + 8)
	local full = UDim2.new(0, open.X, 1, -316) -- as far down as the screen goes: the rest of the list scrolls
	local panel = UI.panel(gui, { Position = UDim2.fromOffset(16, 300), Size = full })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = open
	limit.Parent = panel
	local title = UI.button(panel, "ABILITY TEST  (hide)", 13, {
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local rows = Instance.new("ScrollingFrame")
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.ScrollBarThickness = 4
	rows.ScrollBarImageColor3 = UI.Text
	rows.Position = UDim2.fromOffset(8, TOP)
	rows.Size = UDim2.new(1, -16, 1, -TOP - 8)
	rows.CanvasSize = UDim2.fromOffset(0, (#entries + 2) * ROW)
	rows.Parent = panel
	UI.list(rows, false, 0)

	local buttons = {}
	for i, entry in entries do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, ROW)
		row.Parent = rows
		UI.text(row, `{entry.agent}  {entry.name}`, 13, { Size = UDim2.new(1, -64, 1, 0) })
		for j, key in { "Q", "E" } do
			local button = UI.button(row, key, 13, {
				Position = UDim2.new(1, -62 + (j - 1) * 32, 0, 2),
				Size = UDim2.fromOffset(28, ROW - 4),
			})
			UI.stroke(button)
			button.Activated:Connect(function()
				AbilityAim.choose(key, entry.item)
			end)
			table.insert(buttons, { button = button, key = key, item = entry.item })
		end
	end

	-- the gadgets
	local heading = Instance.new("Frame")
	heading.BackgroundTransparency = 1
	heading.LayoutOrder = #entries + 1
	heading.Size = UDim2.new(1, 0, 0, ROW)
	heading.Parent = rows
	UI.text(heading, "GADGETS  (into your hand)", 13, { Size = UDim2.new(1, 0, 1, 0) })
	local gadgets = Instance.new("Frame")
	gadgets.BackgroundTransparency = 1
	gadgets.LayoutOrder = #entries + 2
	gadgets.Size = UDim2.new(1, 0, 0, ROW)
	gadgets.Parent = rows
	local width = 1 / #GADGETS
	for i, item in GADGETS do
		local button = UI.button(gadgets, string.upper(item), 11, {
			Position = UDim2.new((i - 1) * width, 1, 0, 2),
			Size = UDim2.new(width, -2, 0, ROW - 4),
		})
		UI.stroke(button)
		button.Activated:Connect(function()
			AbilityAim.testGadget(item)
		end)
	end

	local folded = false
	title.Activated:Connect(function()
		folded = not folded
		rows.Visible = not folded
		panel.Size = if folded then UDim2.fromOffset(open.X, TOP) else full
		title.Text = if folded then "ABILITY TEST  (show)" else "ABILITY TEST  (hide)"
	end)

	KillSoundTest.start(gui, 16 + open.X + 8, 300)

	-- the abilities on our keys now are green
	local function refresh()
		gui.Enabled = player:GetAttribute("AbilityTest") == true
		for _, found in buttons do
			local on = player:GetAttribute("Ability" .. found.key) == found.item
			found.button.BackgroundColor3 = if on then UI.Good else UI.White
			found.button.TextColor3 = if on then UI.White else UI.Text
		end
	end
	player.AttributeChanged:Connect(refresh)
	refresh()
end

return AbilityTest
