-- Quickplay (FLAGS.MODE "quickplay"): the menu's queue sends people straight into one that is going on, by its listing
-- (QueueService, "Quickplays"). The listing is the queue's, as it has the access code; this keeps it up, with how many
-- people are here. The match itself is MatchService's.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)

local EVERY = 10 -- seconds between saying how many people are here
local TTL = 60 -- and until a listing nobody keeps up is gone

local QuickplayService = {}

local function list()
	if workspace:GetAttribute("Restarting") then
		return -- a new server is taking over (RestartService)
	end
	local ok, problem = pcall(function()
		MemoryStoreService:GetSortedMap("Quickplays"):UpdateAsync(game.PrivateServerId, function(old: any, sort)
			if not old then
				return nil
			end
			old.players = #Players:GetPlayers()
			return old, sort
		end, TTL)
	end)
	if not ok then
		warn(`Couldn't list the quickplay: {problem}`)
	end
end

function QuickplayService.init(_self)
	if FLAGS.MODE ~= "quickplay" or RunService:IsStudio() or game.PrivateServerId == "" then
		return
	end
	task.spawn(function()
		while true do
			task.wait(EVERY)
			list()
		end
	end)
end

return QuickplayService
