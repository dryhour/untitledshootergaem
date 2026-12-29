-- Quickplay (FLAGS.MODE "quickplay"): the menu's queue sends people straight into one that is going on, by its listing
-- (QueueService, "Quickplays"). The listing is the queue's, as it has the access code; this keeps it up, with how many
-- people are here and who is still on their way (`coming`, by UserId: the os.time() the queue sent them), for as long as the
-- server is there, so that every free place can be joined. The match itself is MatchService's.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)

local EVERY = 10 -- seconds between saying how many people are here
local SOON = 3 -- and at least, when someone has come or gone
local COMING = 45 -- seconds someone on their way has their place for (QueueService's too)
local TTL = 60 -- and until a listing nobody keeps up is gone

local QuickplayService = {}

local known: any = nil -- our listing as it was last, in case the MemoryStore forgets it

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
			return listing, sort
		end, TTL)
	end)
	if not ok then
		warn(`Couldn't list the quickplay: {result}`)
	elseif result then
		known = result
	end
end

function QuickplayService.init(_self)
	if FLAGS.MODE ~= "quickplay" or RunService:IsStudio() or game.PrivateServerId == "" then
		return
	end
	local changed = false
	local function change()
		changed = true
	end
	Players.PlayerAdded:Connect(change)
	Players.PlayerRemoving:Connect(change)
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
