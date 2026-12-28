-- How the queue is going, as QueueService says: PLAY's page (Play) and the diamond in the top bar show it. A mode here is
-- called what MapPools calls it: match, practice (the deathmatch), duel (1v1) and gungame.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))

local MatchFound = require(script.Parent.MatchFound)
local Stage = require(script.Parent.Stage)

local ASKS = { match = "toggle", practice = "practice", duel = "duel", gungame = "gungame" } -- what QueueService calls them

local Queue = {
	mode = nil :: string?, -- the one we are in the queue for
	count = 0,
	most = 0,
	leaving = false, -- a match was found
}

local queuedAt: number? = nil
local listeners: { () -> () } = {}

-- `listener` is called whenever any of it changes, and every half second in the queue.
function Queue.changed(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

local function tell()
	for _, listener in listeners do
		listener()
	end
end

-- How long we have been in the queue: "0:42", or nil.
function Queue.time(): string?
	if not queuedAt then
		return nil
	end
	local seconds = math.floor(os.clock() - queuedAt)
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Joins the queue for a mode, or leaves it: the server does the one or the other, whichever we aren't.
function Queue.press(mode: string)
	if Queue.networker then
		Queue.networker:fire(ASKS[mode])
	end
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

-- From the server.
function Queue.state(_self, state: string, queued: number?, most: number?, mode: string?, map: string?)
	local leaving = state == "teleporting"
	if leaving and not Queue.leaving then
		matchFound()
		MatchFound.show(map or "", mode)
	elseif not leaving and Queue.leaving then
		MatchFound.hide()
	end
	Queue.leaving = leaving
	if state == "queued" then
		if Queue.mode ~= (mode or "match") then
			queuedAt = os.clock()
		end
		Queue.mode, Queue.count, Queue.most = mode or "match", queued or 0, most or 0
	else
		Queue.mode, queuedAt = nil, nil
		if state == "failed" then
			Stage.news("COULDN'T TELEPORT, TRY AGAIN", 4)
		end
	end
	tell()
end

-- A line from the party system (invites, joins, who can queue), shown under the bar for a few seconds.
function Queue.message(_self, text: string)
	Stage.news(string.upper(text), 4)
end

function Queue.start(self)
	if not Players.LocalPlayer:WaitForChild("PlayerData", 10) then
		return -- the menu's services aren't in this place
	end
	self.networker = Networker.client.new("QueueService", self)
	while task.wait(0.5) do
		if queuedAt then
			tell()
		end
	end
end

return Queue
