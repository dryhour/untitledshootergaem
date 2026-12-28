-- Puts the menu's guis on screen. The main menu is built from code (Stage, and the pages in it). Any others drawn in StarterGui
-- are copied over: Roblox only does that when a character spawns, and there is none here.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Home = require(script.Parent.Home)
local Play = require(script.Parent.Play)
local Stage = require(script.Parent.Stage)

local OLD = "MainMenu" -- the menu before this one is still drawn there
local BAND = "Topbar" -- and the dark band it had along the top: Stage draws its own

local Menu = {}

function Menu.init(_self)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local before = playerGui:FindFirstChild(OLD)
	if before then
		before:Destroy()
	end
	local screen, shades = Stage.build()
	Home.build().Parent = Stage.body
	Play.build().Parent = Stage.body
	shades.Parent = playerGui
	screen.Parent = playerGui
	for _, gui in StarterGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Name ~= OLD and gui.Name ~= BAND and not playerGui:FindFirstChild(gui.Name) then
			local copy = gui:Clone()
			copy.ResetOnSpawn = false
			copy.Parent = playerGui
		end
	end
end

return Menu
