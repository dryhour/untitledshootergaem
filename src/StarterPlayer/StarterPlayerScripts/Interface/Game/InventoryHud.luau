-- The inventory's slots down the right (the first four always, 5 to 7 only with something in them), the two abilities and the shield under them, the pickup prompt
-- and the white of a flashbang. InventoryController and AbilityController fill it in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))

local SLOT_NAMES = { "MAIN", "SIDEARM", "-", "GADGET", "GADGET", "GADGET", "GADGET" }
local ALWAYS = 4 -- slots up to this one are shown even when empty
local ROW = 40
local STATUS_HEIGHT = 26

local InventoryHud = {}

local holder: Frame
local rows: { { frame: Frame, label: TextLabel, stroke: UIStroke } } = {}
local abilities: TextLabel
local prompt: TextLabel
local white: Frame

local built = false

local function build()
	if built then
		return
	end
	built = true
	local gui = UI.gui("Inventory", 3, Players.LocalPlayer:WaitForChild("PlayerGui"))
	holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 1)
	holder.Position = UDim2.new(1, -24, 1, -150)
	holder.Size = UDim2.fromOffset(230, #SLOT_NAMES * ROW + STATUS_HEIGHT)
	holder.Visible = false
	holder.Parent = gui
	for slot, name in SLOT_NAMES do
		local frame = UI.panel(holder, { Position = UDim2.fromOffset(0, (slot - 1) * ROW), Size = UDim2.fromOffset(230, 34) })
		frame.BackgroundTransparency = 0.25
		local stroke = UI.stroke(frame, UI.Line)
		UI.text(frame, tostring(slot), 14, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 14, 1, 0), Font = Enum.Font.GothamBlack })
		UI.text(frame, name, 10, { Position = UDim2.fromOffset(30, 3), Size = UDim2.fromOffset(190, 12), TextColor3 = UI.Muted })
		local label = UI.text(frame, "", 13, {
			Position = UDim2.fromOffset(30, 15),
			Size = UDim2.fromOffset(192, 16),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		rows[slot] = { frame = frame, label = label, stroke = stroke }
	end
	abilities = UI.text(holder, "", 13, {
		Position = UDim2.new(0, 0, 1, -22),
		Size = UDim2.fromOffset(230, 20),
		TextColor3 = UI.White,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	prompt = UI.text(gui, "", 16, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.62, 0),
		Size = UDim2.fromOffset(500, 22),
		TextColor3 = UI.White,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local over = UI.gui("Flash", 50, Players.LocalPlayer:WaitForChild("PlayerGui"))
	over.IgnoreGuiInset = true
	white = Instance.new("Frame")
	white.BackgroundColor3 = Color3.new(1, 1, 1)
	white.BackgroundTransparency = 1
	white.BorderSizePixel = 0
	white.Size = UDim2.fromScale(1, 1)
	white.Parent = over
end

-- What is in each slot, or nil to hide it all; and the pickup prompt.
function InventoryHud.set(slots: { { name: string, active: boolean } }?, pickup: string?)
	build()
	holder.Visible = slots ~= nil
	prompt.Text = pickup or ""
	if not slots then
		return
	end
	-- the rows that show stack up from the line of ability charges at the bottom
	local shown = 0
	for slot in slots do
		if slot <= ALWAYS or slots[slot].name ~= "" then
			shown += 1
		end
	end
	local top = #SLOT_NAMES * ROW - shown * ROW
	local index = 0
	for slot, info in slots do
		local row = rows[slot]
		local visible = slot <= ALWAYS or info.name ~= ""
		row.frame.Visible = visible
		if not visible then
			continue
		end
		row.frame.Position = UDim2.fromOffset(0, top + index * ROW)
		index += 1
		row.label.Text = string.upper(info.name)
		row.frame.BackgroundTransparency = if info.active then 0 else 0.45
		row.stroke.Color = if info.active then UI.Ours else UI.Line
		row.stroke.Thickness = if info.active then 2 else 1
	end
end

-- The line under the slots: ability charges and shield.
function InventoryHud.status(text: string)
	build()
	abilities.Text = text
end

-- Blinded: white for `seconds`, then it clears.
function InventoryHud.flash(seconds: number)
	build()
	white.BackgroundTransparency = 0
	TweenService:Create(white, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.In, 0, false, seconds), {
		BackgroundTransparency = 1,
	}):Play()
end

return InventoryHud
