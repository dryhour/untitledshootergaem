-- Tells the server that whoever is playing is really there: that they have pressed or moved something lately (AfkService).
-- Once it takes them for AFK it says so on the screen, and that they are in again next round when they are back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local Hud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Hud"))

local EVERY = 3 -- seconds between telling it
local STICK = 0.25 -- how far a thumbstick has to be pushed: a worn one is never quite still
local YELLOW, GREEN = Color3.fromRGB(255, 200, 60), Color3.fromRGB(160, 255, 170)

local player = Players.LocalPlayer

local AfkController = {}

local lastInput = 0 -- os.clock()

local function pushed(input: InputObject): boolean
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Focus or kind == Enum.UserInputType.Accelerometer or kind == Enum.UserInputType.Gyro then
		return false
	end
	if input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2 then
		return Vector2.new(input.Position.X, input.Position.Y).Magnitude > STICK
	end
	return true
end

local function show()
	local state = player:GetAttribute("AFK")
	local notice = Hud.parts().afkNotice
	if state == "away" then
		notice.set("AFK  ·  PRESS ANY KEY", YELLOW)
	elseif state == "back" then
		notice.set("BACK NEXT ROUND", GREEN)
	else
		notice.set(nil)
	end
end

function AfkController.init(self)
	self.networker = Networker.client.new("AfkService", self)
end

function AfkController.start(self)
	if not FLAGS.MATCHES_ENABLED or not FLAGS.TEAMS_ENABLED then
		return
	end
	local told = 0
	local function tell()
		told = os.clock()
		self.networker:fire("active")
	end
	local function heard(input: InputObject)
		if pushed(input) then
			lastInput = os.clock()
			if player:GetAttribute("AFK") == "away" and lastInput - told > 0.5 then
				tell()
			end
		end
	end
	UserInputService.InputBegan:Connect(heard)
	UserInputService.InputChanged:Connect(heard)
	player:GetAttributeChangedSignal("AFK"):Connect(show)
	show()
	while true do
		task.wait(EVERY)
		-- (a key held down since long ago makes no new input)
		if os.clock() - lastInput <= EVERY or #UserInputService:GetKeysPressed() > 0 then
			tell()
		end
	end
end

return AfkController
