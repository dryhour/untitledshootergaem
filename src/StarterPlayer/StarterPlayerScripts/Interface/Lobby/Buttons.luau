-- Gives every button in the main menu the button component's hover.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))

local Buttons = {}

function Buttons.start(_self)
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainMenu") :: ScreenGui
	gui.ResetOnSpawn = false -- the screens keep hold of its parts
	local function add(object: Instance)
		if object:IsA("GuiButton") then
			Button.animate(object)
		end
	end
	gui.DescendantAdded:Connect(add)
	for _, object in gui:GetDescendants() do
		add(object)
	end
end

return Buttons
