-- The combat report on the right after you die (Components/CombatReport draws it). It stays until it is closed (X, B on
-- a gamepad, or its button) or you are alive again. CombatReportService sends it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Pop = require(Components:WaitForChild("Pop"))
local View = require(Components:WaitForChild("CombatReport"))
local ControlHints = require(Components:WaitForChild("Hud"):WaitForChild("ControlHints"))

local MARGIN = 0.02 -- of the screen's width, from its right edge
local BOTTOM = 0.89 -- how far down its bottom is: over the ammo of whoever is being watched
local SMALLEST = 0.78 -- of its full size, in a small window: any less and it can't be read
local PLACE = UDim2.fromScale(1 - MARGIN, BOTTOM)

local player = Players.LocalPlayer
local gui: ScreenGui
local context: InputContext
local shown: Frame? = nil

local CombatReport = {}

local function close()
	local frame = shown
	if not frame then
		return
	end
	shown = nil
	context.Enabled = false
	Pop.close(frame)
	task.delay(0.3, frame.Destroy, frame)
end

-- Called by CombatReportService.
function CombatReport.show(_self, report: View.Report)
	close()
	local frame = View.new(report, close).frame
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = PLACE -- it grows in from its right edge
	ControlHints.scale(SMALLEST).Parent = frame
	frame.Parent = gui
	shown = frame
	context.Enabled = true
	Pop.open(frame, frame.Size)
end

-- Where its top is on the screen while it shows, for the kill feed to stay above.
function CombatReport.top(): number?
	return if shown then shown.AbsolutePosition.Y else nil
end

function CombatReport.init(self)
	gui = New "ScreenGui" {
		Name = "CombatReport",
		DisplayOrder = 5, -- over the HUD, under the settings and the leaderboard
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}
	gui.Parent = player:WaitForChild("PlayerGui")

	context = New "InputContext" { Name = "CombatReportContext", Enabled = false }
	local action: InputAction = New "InputAction" { Name = "Close", Parent = context }
	for _, key in { "CloseReport", Enum.KeyCode.ButtonB } :: { any } do
		Keybinds.binding(key, action)
	end
	action.Pressed:Connect(close)
	context.Parent = script

	player.CharacterAdded:Connect(close)
	self.networker = Networker.client.new("CombatReportService", self)
end

return CombatReport
