-- Someone who loses their connection in the middle of a match is sent straight back to it when they open the game again. The
-- menu does that (its QueueService): here, while the match goes on, each player in it is kept in the MemoryStore map "Rejoin"
-- by UserId, with the server's access code. Only the menu is given that code, so it leaves it in the map "Matches", by the
-- server's PrivateServerId. Whoever left by the door (LobbyService), and everyone once the match is over, is taken out.
local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local MatchService = require(script.Parent.MatchService)

local LOOK_EVERY = 2 -- seconds
local KEEP_EVERY, TTL = 30, 90 -- seconds: entries are written again this often, and gone by themselves this long after the last

local RejoinService = {}

function RejoinService.init(_self)
	if not FLAGS.MATCHES_ENABLED or not FLAGS.TEAMS_ENABLED or RunService:IsStudio() or game.PrivateServerId == "" then
		return
	elseif FLAGS.MODE == "quickplay" then
		return -- (it has no end to come back for: the menu sends them into one again)
	end
	local ok, matches, rejoin = pcall(function()
		return MemoryStoreService:GetHashMap("Matches"), MemoryStoreService:GetHashMap("Rejoin")
	end)
	if not ok then
		warn(`RejoinService: {matches}`)
		return
	end
	local listing: any = nil -- { code, map, ai }, from the menu
	local written: { [number]: number } = {} -- os.clock() when, by UserId
	local closed = false

	local function remove(userId: number)
		written[userId] = nil
		pcall(rejoin.RemoveAsync, rejoin, tostring(userId))
	end

	task.spawn(function()
		while not closed do
			task.wait(LOOK_EVERY)
			local logged = MatchService:logged()
			if not listing and next(logged) then
				local found, value = pcall(matches.GetAsync, matches, game.PrivateServerId)
				listing = if found then value else nil
			end
			if not listing then
				continue
			end
			for userId, entry in table.clone(logged) do
				if entry.quit then
					if written[userId] then
						task.spawn(remove, userId)
					end
				elseif userId > 0 and os.clock() - (written[userId] or -math.huge) >= KEEP_EVERY then
					written[userId] = os.clock()
					task.spawn(pcall, rejoin.SetAsync, rejoin, tostring(userId), listing, TTL)
				end
			end
			for userId in table.clone(written) do
				if not logged[userId] then
					task.spawn(remove, userId)
				end
			end
		end
	end)
	-- a server that has closed can't be gone back to
	game:BindToClose(function()
		closed = true
		local waiting = 0
		for userId in table.clone(written) do
			waiting += 1
			task.spawn(function()
				remove(userId)
				waiting -= 1
			end)
		end
		local deadline = os.clock() + 10
		while waiting > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return RejoinService
