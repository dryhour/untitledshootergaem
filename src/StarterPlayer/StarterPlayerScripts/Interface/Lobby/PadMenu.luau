-- The main menu on a controller: one of its buttons is always selected, so the d-pad or the stick moves between them and
-- A presses. (In a match it is Interface/Game/PadMenus.)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))

local EVERY = 0.25 -- seconds between looks

local PadMenu = {}

-- Whether it can still be seen: a page that is closed takes what was selected in it along.
local function showing(object: Instance): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible or at:IsA("LayerCollector") and not at.Enabled then
			return false
		elseif at:IsA("LayerCollector") then
			return true
		end
		at = at.Parent
	end
	return false
end

function PadMenu.start(_self)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	while true do
		task.wait(EVERY)
		local current = GuiService.SelectedObject
		if Keybinds.device() ~= "Pad" then
			if current then
				GuiService.SelectedObject = nil
			end
		elseif not current or not showing(current) then
			GuiService:Select(playerGui)
		end
	end
end

return PadMenu
