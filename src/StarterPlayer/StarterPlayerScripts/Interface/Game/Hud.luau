-- The in-game HUD's one ScreenGui. It is drawn in Studio as StarterGui.MainHud; this makes the copy the player
-- uses and hands out its parts by name, so each HUD module (TopBar, Minimap, InventoryHud, GunHud, ...) is a
-- component that fills in its own part. A part the design doesn't have is nil from `find`, and the module
-- builds its own plain one instead.
--
-- The copy is made here, not by Roblox: the game has no character between rounds, and Roblox only copies
-- StarterGui on spawning (and again on every respawn). Roblox's own copies are removed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))

local NAME = "MainHud"

local Hud = {}

local gui: ScreenGui? = nil

local function make(): ScreenGui
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local template = StarterGui:WaitForChild(NAME, 15)
	if not template then
		warn("StarterGui.MainHud is missing: the HUD is built by code")
	end
	local copy = if template then template:Clone() :: ScreenGui else Instance.new("ScreenGui")
	copy.Name = "HUD"
	copy.ResetOnSpawn = false
	copy.Enabled = true
	copy.IgnoreGuiInset = true
	copy.DisplayOrder = 3
	for _, part in copy:GetChildren() do
		if part:IsA("GuiObject") then
			part.Visible = false -- the sample drawing; each module shows what it has
		end
	end
	copy.Parent = playerGui
	-- any button in the design behaves like the menu's: it springs on hover and press
	for _, object in copy:GetDescendants() do
		if object:IsA("GuiButton") then
			Button.animate(object)
		end
	end
	-- Roblox's own copy would show the sample over the real one
	local function drop(child: Instance)
		if child.Name == NAME then
			child:Destroy()
		end
	end
	playerGui.ChildAdded:Connect(drop)
	for _, child in playerGui:GetChildren() do
		drop(child)
	end
	return copy
end

-- The ScreenGui (empty if the design isn't in StarterGui).
function Hud.gui(): ScreenGui
	if not gui then
		gui = make()
	end
	return gui :: ScreenGui
end

-- A named part of `parent`. Glitch puts each text label in a "<name>Wrap" frame, so a label is looked for in there too.
function Hud.child(parent: Instance, name: string): Instance?
	local found = parent:FindFirstChild(name)
	if found then
		return found
	end
	local wrap = parent:FindFirstChild(name .. "Wrap")
	return wrap and wrap:FindFirstChild(name)
end

-- A part by its path from the top ("TopBar.ScoreLeft"), or nil. `Hud.gui()` first, so a missing design is nil.
function Hud.find(path: string): Instance?
	local at: Instance? = Hud.gui()
	for name in string.gmatch(path, "[^%.]+") do
		at = at and Hud.child(at, name)
	end
	return at
end

-- Whether the match HUD (the top bar, the minimap and the loadout) may show yet: in a match, once the player
-- has picked (locked in) their agent. Without matches nobody picks, so it always may.
function Hud.picked(): boolean
	if not (FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED) then
		return true
	end
	return Players.LocalPlayer:GetAttribute("Locked") == true
end

-- A part that has to be there for the module to work.
function Hud.need(path: string): Instance
	local found = Hud.find(path)
	assert(found, `StarterGui.MainHud has no {path}`)
	return found
end

return Hud
