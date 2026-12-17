-- Puts the menu's guis on screen. Roblox only copies StarterGui over when a character spawns, and there is none
-- here.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Menu = {}

function Menu.init(_self)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	StarterGui:WaitForChild("MainMenu")
	for _, gui in StarterGui:GetChildren() do
		if gui:IsA("ScreenGui") and not playerGui:FindFirstChild(gui.Name) then
			local copy = gui:Clone()
			copy.ResetOnSpawn = false
			copy.Parent = playerGui
		end
	end
end

return Menu
