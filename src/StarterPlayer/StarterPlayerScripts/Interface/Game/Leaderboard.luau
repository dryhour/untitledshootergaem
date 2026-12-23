local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Data = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Leaderboard")
local LeaderboardMock = require(Data:WaitForChild("LeaderboardMock"))
local Components = script.Parent.Parent:WaitForChild("Components")
local Window = require(Components:WaitForChild("Leaderboard"):WaitForChild("Window"))

local PRIORITY = 3000

local Leaderboard = {}

local state: any = nil
local window: any = nil
local context: InputContext
local disconnect: (() -> ())? = nil
local clock: RBXScriptConnection? = nil
local isOpen = false

local function render()
	if isOpen then
		window.set(state:view())
	end
end

local function updateClock()
	window.setTime(state.data.match.endsAt - workspace:GetServerTimeNow())
end

function Leaderboard.setOpen(_self, open: boolean)
	open = open and state ~= nil
	if open == isOpen then
		return
	end
	isOpen = open
	if clock then
		clock:Disconnect()
		clock = nil
	end
	if open then
		render()
		updateClock()
		clock = RunService.PreRender:Connect(updateClock)
	end
	window.setOpen(open)
end

function Leaderboard.setState(self, newState: any)
	if disconnect then
		disconnect()
		disconnect = nil
	end
	state = newState
	context.Enabled = state ~= nil
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, state == nil)
	if state then
		disconnect = state:onChanged(render)
		render()
	else
		self:setOpen(false)
	end
end

local function bindInput()
	context = Instance.new("InputContext")
	context.Name = "LeaderboardContext"
	context.Priority = PRIORITY
	context.Sink = true
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "ShowLeaderboard"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.Name = "KeyboardBinding"
	binding.KeyCode = Enum.KeyCode.Tab
	binding.Parent = action
	context.Parent = script

	action.StateChanged:Connect(function(held)
		Leaderboard:setOpen(held)
	end)
	context:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not context.Enabled then
			Leaderboard:setOpen(false)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		Leaderboard:setOpen(false)
	end)
end

function Leaderboard.init(_self)
	window = Window.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
	bindInput()
end

function Leaderboard.start(self)
	if RunService:IsStudio() then
		local mock = LeaderboardMock.new(Players.LocalPlayer.DisplayName)
		LeaderboardMock.run(mock)
		self:setState(mock)
	end
end

return Leaderboard
