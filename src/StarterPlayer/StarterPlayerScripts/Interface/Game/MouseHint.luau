-- Shown while the mouse is unlocked (MouseController): the hint, and the button that lets the cursor move.
local Players = game:GetService("Players")

local Hud = require(script.Parent.Hud)

local MouseHint = {}

local modal: TextButton, hint: TextLabel

local built = false
local function build()
	if built then
		return
	end
	built = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "MouseHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- While a Modal button is visible, Roblox lets the cursor move even in first person.
	modal = Instance.new("TextButton")
	modal.Name = "Unlock"
	modal.Modal = true
	modal.Visible = false
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(1, 1)
	modal.Parent = gui

	-- MainHud's (see Hud), or a plain one when the design has none
	local designed = Hud.find("MouseHint")
	if designed and designed:IsA("TextLabel") then
		hint = designed
		hint.Visible = false
		return
	end
	hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.Visible = false
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0, 78) -- under the match's top bar (TopBar)
	hint.Size = UDim2.fromOffset(300, 28)
	hint.BackgroundColor3 = Color3.new(0, 0, 0)
	hint.BackgroundTransparency = 0.45
	hint.Font = Enum.Font.GothamBold
	hint.TextSize = 14
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.Text = "MOUSE UNLOCKED  ·  V TO LOCK"
	hint.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = hint
end

function MouseHint.set(free: boolean)
	build()
	modal.Visible = free
	hint.Visible = free
end

function MouseHint.init(_self)
	build()
end

return MouseHint
