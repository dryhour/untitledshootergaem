-- The Play and Practice buttons, and the line under the top bar that says how the queue is going.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local QueueController = {}

local timer: TextLabel, playLabel: TextLabel
local queuedAt: number? = nil
local count, max = 0, 0

local function elapsed(): string
	local seconds = math.floor(os.clock() - (queuedAt :: number))
	return `({count}/{max}) Elapsed Time: {string.format("%d:%02d", seconds // 60, seconds % 60)}`
end

function QueueController.state(_self, state: string, queued: number?, most: number?)
	playLabel.Text = if state == "queued" then "UNQUEUE" else "PLAY"
	if state == "queued" then
		queuedAt = queuedAt or os.clock()
		count, max = queued :: number, most :: number
		timer.Text = elapsed()
		return
	end
	queuedAt = nil
	timer.Text = if state == "teleporting"
		then "Match Found! Teleporting..."
		elseif state == "failed" then "Couldn't teleport, try again"
		else "Awaiting Queue..."
end

function QueueController.start(self)
	local main = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main")
	local row = main:WaitForChild("Body"):WaitForChild("HomePage"):WaitForChild("LeftFloat"):WaitForChild("Row1Buttons")
	timer = main:WaitForChild("NavBar"):WaitForChild("Timer"):WaitForChild("Label")
	playLabel = row:WaitForChild("PlayButton"):WaitForChild("Label")
	self.networker = Networker.client.new("QueueService", self)

	row.PlayButton.Activated:Connect(function()
		self.networker:fire("toggle")
	end)
	row:WaitForChild("PracticeButton").Activated:Connect(function()
		self.networker:fire("practice")
	end)
	while task.wait(0.5) do
		if queuedAt then
			timer.Text = elapsed()
		end
	end
end

return QueueController
