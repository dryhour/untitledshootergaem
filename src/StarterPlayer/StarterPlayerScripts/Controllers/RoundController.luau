-- Shows how much buy time is left until the TeamWalls drop, with FLAGS.TEAMS_ENABLED. RoundService
-- runs the rounds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local buyEnds = 0 -- workspace:GetServerTimeNow(); the walls drop then too
local label: TextLabel
local refusedUntil = 0 -- os.clock()

local RoundController = { networker = nil :: any }

local function clock(seconds: number): string
	local left = math.ceil(seconds)
	return `{left // 60}:{string.format("%02d", left % 60)}`
end

-- Called by RoundService when a round starts, and when we join.
function RoundController.buying(_self, ends: number)
	buyEnds = ends
end

-- Whether what this player does can't be heard yet: they are on the other team, with the walls still up.
function RoundController.isMuted(_self, other: Player?): boolean
	local own = Players.LocalPlayer.Team
	return other ~= nil and own ~= nil and other.Team ~= own and workspace:GetServerTimeNow() < buyEnds
end

-- Whether it is too early to throw anything. If so, the player is told why nothing happened.
function RoundController.refuseThrow(_self): boolean
	if workspace:GetServerTimeNow() >= buyEnds then
		return false
	end
	refusedUntil = os.clock() + 1.5
	return true
end

-- For SpectateController: we are watching this player now.
function RoundController.watch(self, other: Player)
	self.networker:fire("watch", other)
end

local function update()
	local now = workspace:GetServerTimeNow()
	label.Visible = now < buyEnds
	if os.clock() < refusedUntil then
		label.Text = `NO THROWABLES UNTIL BUY TIME ENDS  ·  {clock(buyEnds - now)}`
	elseif now < buyEnds then
		label.Text = `BUY TIME {clock(buyEnds - now)}`
	end
end

function RoundController.init(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoundHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	label = Instance.new("TextLabel")
	label.Name = "BuyTime"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 146) -- under the bomb's banner
	label.Size = UDim2.fromOffset(600, 24)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Visible = false
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.networker = Networker.client.new("RoundService", self)
end

function RoundController.start(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker:fire("ready")
	RunService.PreRender:Connect(update)
end

return RoundController
