-- Shown while the mouse is unlocked (MouseController): the hint, and the button that lets the cursor move.
local Players = game:GetService("Players")

local Hud = require(script.Parent.Hud)

local MouseHint = {}

local modal: TextButton? = nil

-- While a Modal button is visible, Roblox lets the cursor move even in first person.
local function unlocker(): TextButton
	if modal then
		return modal
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MouseHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	local button = Instance.new("TextButton")
	button.Name = "Unlock"
	button.Modal = true
	button.Visible = false
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromOffset(1, 1)
	button.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	modal = button
	return button
end

function MouseHint.set(free: boolean)
	unlocker().Visible = free
	Hud.parts().mouseHint.set(if free then "MOUSE UNLOCKED  ·  V TO LOCK" else nil)
end

function MouseHint.init(_self)
	unlocker()
end

return MouseHint
