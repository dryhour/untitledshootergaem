-- Quickplay (FLAGS.MODE "quickplay"): the menu's queue sends people straight into one that is going on, by its listing
-- (QueueService, "Quickplays"). The listing is the queue's, as it has the access code; this keeps it up, with how many
-- people are here and who is still on their way (`coming`, by UserId: the os.time() the queue sent them), for as long as the
-- server is there, so that every free place can be joined. The match itself is MatchService's.
-- So that updates reach everyone: once nobody is here or coming the listing isn't open, so whoever plays next gets a new server
-- and this one closes; and every server of the game says its version, as the queue sends nobody to an older one.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)

local EVERY = 10 -- seconds between saying how many people are here
local SOON = 3 -- and at least, when someone has come or gone
local COMING = 45 -- seconds someone on their way has their place for (QueueService's too)
local TTL = 60 -- and until a listing nobody keeps up is gone
local VERSION_TTL = 30 * 24 * 60 * 60 -- and the newest version

local QuickplayService = {}

local known: any = nil -- our listing as it was last, in case the MemoryStore forgets it
local closing = false -- Roblox is about to restart this server

local function list()
	if workspace:GetAttribute("Restarting") then
		return -- a new server is taking over (RestartService)
	end
	local ok, result = pcall(function()
		return MemoryStoreService:GetSortedMap("Quickplays"):UpdateAsync(game.PrivateServerId, function(old: any, sort)
			local listing = old or known
			if not listing then
				return nil
			end
			local coming = {}
			for id, at in listing.coming or {} do
				if os.time() - at < COMING and not Players:GetPlayerByUserId(tonumber(id) :: number) then
					coming[id] = at
				end
			end
			listing.players, listing.coming = #Players:GetPlayers(), coming
			listing.open = not closing and (listing.players > 0 or next(coming) ~= nil)
			listing.version = game.PlaceVersion
			return listing, sort
		end, TTL)
	end)
	if not ok then
		warn(`Couldn't list the quickplay: {result}`)
	elseif result then
		known = result
	end
end

-- Has the menu's queue know the newest version there is.
local function sayVersion()
	for try = 1, 3 do
		local ok, problem = pcall(function()
			MemoryStoreService:GetHashMap("GameVersions"):UpdateAsync("latest", function(old: any)
				return math.max(if type(old) == "number" then old else 0, game.PlaceVersion)
			end, VERSION_TTL)
		end)
		if ok then
			return
		end
		warn(`Couldn't say which version this is: {problem}`)
		task.wait(try * 2)
	end
end

function QuickplayService.init(_self)
	if RunService:IsStudio() then
		return
	end
	task.spawn(sayVersion) -- whatever is played here
	if FLAGS.MODE ~= "quickplay" or game.PrivateServerId == "" then
		return
	end
	local changed = false
	local function change()
		changed = true
	end
	Players.PlayerAdded:Connect(change)
	Players.PlayerRemoving:Connect(change)
	game.ServerRestartScheduled:Connect(function()
		closing = true
		changed = true
	end)
	task.spawn(function()
		while true do
			changed = false
			list()
			local since = os.clock()
			repeat
				task.wait(0.5)
			until os.clock() - since >= (if changed then SOON else EVERY)
		end
	end)
end

return QuickplayService
