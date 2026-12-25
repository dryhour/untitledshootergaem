-- The gun game's line at the top of the screen (your gun's number out of the ladder, and its name), and who won.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared.FLAGS)
local Parts = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components"):WaitForChild("Parts"))

local player = Players.LocalPlayer

local GunGameController = {}

local line: TextLabel, winner: TextLabel

local function refresh()
	local at, most = player:GetAttribute("GunGameLevel"), player:GetAttribute("GunGameMax")
	line.Visible = at ~= nil
	line.Text = `GUN GAME   {at or 0} / {most or 0}`
end

-- Called by GunGameService.
function GunGameController.won(_self, name: string)
	winner.Text = `{name} WINS`
	winner.Visible = true
	task.delay(6, function()
		winner.Visible = false
	end)
end

function GunGameController.init(self)
	if not FLAGS.GUN_GAME then
		return
	end
	self.networker = Networker.client.new("GunGameService", self)
end

function GunGameController.start(_self)
	if not FLAGS.GUN_GAME then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "GunGame"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	local function label(size: number, y: number): TextLabel
		local text = Instance.new("TextLabel")
		text.AnchorPoint = Vector2.new(0.5, 0)
		text.Position = UDim2.new(0.5, 0, 0, y)
		text.Size = UDim2.fromOffset(500, size + 8)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.TextSize = size
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0.4
		Parts.fit().Parent = text
		Parts.onScreen(text, function()
			text.Position = UDim2.new(0.5, 0, 0, if Parts.compact() then y * 0.35 else y * Parts.pixels())
		end)
		text.Parent = gui
		return text
	end
	line = label(18, 70)
	winner = label(40, 130)
	winner.TextColor3 = Color3.fromRGB(255, 215, 80)
	winner.Visible = false
	gui.Parent = player:WaitForChild("PlayerGui")
	player:GetAttributeChangedSignal("GunGameLevel"):Connect(refresh)
	refresh()
end

return GunGameController
