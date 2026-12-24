-- The Play and Practice buttons, and the line under the top bar that says how the queue is going.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))

local MatchFound = require(script.Parent.MatchFound)

local Queue = {}

local timer: TextLabel, playLabel: TextLabel
local duelLabel: TextLabel? = nil -- the 1v1 button's text, if the menu has one
local duelText = "1V1"
local gungameLabel: TextLabel? = nil -- the gun game button's text, if the menu has one
local gungameText = "GUN GAME"
local practiceLabel: TextLabel? = nil -- the Practice button's text
local practiceText = "PRACTICE"
local queuedAt: number? = nil
local count, max = 0, 0

local function elapsed(): string
	local seconds = math.floor(os.clock() - (queuedAt :: number))
	return `({count}/{max}) Elapsed Time: {string.format("%d:%02d", seconds // 60, seconds % 60)}`
end

-- The "match found" sound (any Sound with Match in its name, in Assets.Sounds or anywhere in ReplicatedStorage),
-- for a match being found and for going into practice: both are "teleporting".
local function matchFound()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local pool: Instance = (assets and assets:FindFirstChild("Sounds")) or ReplicatedStorage
	local found: Sound? = nil
	for _, item in pool:GetDescendants() do
		if item:IsA("Sound") and item.Name:lower():find("match") then
			found = item
			break
		end
	end
	if found then
		Audio.play("MatchFound", nil, { Sound = found })
	end
end

local wasTeleporting = false
function Queue.state(_self, state: string, queued: number?, most: number?, mode: string?, map: string?)
	if state == "teleporting" and not wasTeleporting then
		matchFound()
		MatchFound.show(map or "")
	elseif state ~= "teleporting" and wasTeleporting then
		MatchFound.hide()
	end
	wasTeleporting = state == "teleporting"
	playLabel.Text = if state == "queued" and (mode == nil or mode == "match") then "UNQUEUE" else "PLAY"
	if practiceLabel then
		practiceLabel.Text = if state == "queued" and mode == "practice" then "CANCEL" else practiceText
	end
	if duelLabel then
		duelLabel.Text = if state == "queued" and mode == "duel" then "CANCEL" else duelText
	end
	if gungameLabel then
		gungameLabel.Text = if state == "queued" and mode == "gungame" then "CANCEL" else gungameText
	end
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

-- A line from the party system (invites, joins, who can queue), shown in the timer for a few seconds.
local noticeId = 0
function Queue.message(_self, text: string)
	noticeId += 1
	local mine = noticeId
	timer.Text = text
	task.delay(4, function()
		if noticeId == mine and not queuedAt and timer.Text == text then
			timer.Text = "Awaiting Queue..."
		end
	end)
end

function Queue.start(self)
	local main = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main")
	local row = main:WaitForChild("Body"):WaitForChild("HomePage"):WaitForChild("LeftFloat"):WaitForChild("Row1Buttons")
	timer = main:WaitForChild("NavBar"):WaitForChild("Timer"):WaitForChild("Label")
	playLabel = row:WaitForChild("PlayButton"):FindFirstChild("Label", true) :: TextLabel -- it may sit inside a frame
	-- PlayTeleport, when it is in the button, is what Play does; and the queue needs the menu's services
	if row.PlayButton:FindFirstChild("PlayTeleport") or not Players.LocalPlayer:WaitForChild("PlayerData", 10) then
		return
	end
	self.networker = Networker.client.new("QueueService", self)

	row.PlayButton.Activated:Connect(function()
		self.networker:fire("toggle")
	end)
	local practice = row:WaitForChild("PracticeButton") :: GuiButton
	practiceLabel = (practice:FindFirstChild("Label", true) or (practice:IsA("TextButton") and practice) or nil) :: any
	if practiceLabel then
		practiceText = practiceLabel.Text
	end
	practice.Activated:Connect(function()
		self.networker:fire("practice")
	end)
	-- the 1v1 button (a button in the menu called ...1v1... or ...Duel...) and the gun game one (...GunGame...), found by name
	task.spawn(function()
		local wired: { [Instance]: boolean } = {}
		for _ = 1, 100 do
			for _, item in main:GetDescendants() do
				local name = item.Name:lower()
				if wired[item] or not item:IsA("GuiButton") then
					continue
				end
				if (name:find("gungame") or name:find("gun game")) then
					gungameLabel = item:FindFirstChild("Label", true) :: TextLabel?
					if gungameLabel then
						gungameText = gungameLabel.Text
					end
					item.Activated:Connect(function()
						self.networker:fire("gungame")
					end)
					wired[item] = true
				elseif (name:find("1v1") or name:find("duel")) then
					duelLabel = item:FindFirstChild("Label", true) :: TextLabel?
					if duelLabel then
						duelText = duelLabel.Text
					end
					item.Activated:Connect(function()
						self.networker:fire("duel")
					end)
					wired[item] = true
				end
			end
			local count = 0
			for _ in wired do
				count += 1
			end
			if count >= 2 then
				return -- both are there
			end
			task.wait(0.1)
		end
		if not next(wired) then
			warn("Queue: no 1v1 button found in the menu")
		end
	end)
	while task.wait(0.5) do
		if queuedAt then
			timer.Text = elapsed()
		end
	end
end

return Queue
