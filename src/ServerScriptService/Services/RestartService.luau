-- Restarting the game for everyone here, on the same map or another: for admins, from the Settings panel or the commands
-- "reload" and "changemap"; and in quickplay, when another map has won the vote (MatchService).
-- Much of the game reads its map once, as it starts, so nothing is swapped here: everyone goes
-- together to a new server of the same mode, which starts from nothing (scores, credits, and flags changed by command).
-- Studio can't teleport: there, reload starts the match over on the spot, and changemap only says what to do instead.
-- While they are on their way workspace has the attribute Restarting: no match starts (MatchService), and leaving isn't
-- kept as a loss (HistoryService).
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Parties = require(script.Parent.Parent.Modules.Parties)
local MatchService = require(script.Parent.MatchService)

local GIVE_UP = 20 -- seconds after which, for anyone still here, the game goes on here
local TRIES = 3 -- times each player is sent, when it goes wrong on the way
local MATCH_TIME = 3 * 60 * 60 -- and how long a match can be gone back to at most
local LISTING_TIME = 120 -- seconds the menu's queue knows a new deathmatch for; from then on it keeps that up itself

local RestartService = { networker = nil :: any }

local busy = false
local tries: { [Player]: number } = {} -- everyone on their way

-- The menu's queue sends more players into a deathmatch by its listing (QueueService): the new server takes over ours.
-- A match has one of its own, for whoever loses their connection (RejoinService).
local function moveListing(code: string, serverId: string, map: string, going: { Player })
	if FLAGS.MODE == "match" then
		pcall(function()
			MemoryStoreService:GetHashMap("Matches"):SetAsync(serverId, { code = code, map = map, ai = FLAGS.AI_ENABLED }, MATCH_TIME)
		end)
		return
	end
	if (FLAGS.MODE ~= "practice" and FLAGS.MODE ~= "quickplay") or game.PrivateServerId == "" then
		return
	end
	local ok, problem = pcall(function()
		local quick = FLAGS.MODE == "quickplay"
		local listings = MemoryStoreService:GetSortedMap(if quick then "Quickplays" else "Deathmatches")
		local old = listings:GetAsync(game.PrivateServerId)
		if old then
			local new: any = { code = code, map = map, players = #going }
			if quick then -- they have their places there until they arrive, as the menu's queue keeps them (QuickplayService)
				new.players, new.coming, new.open = 0, {}, true
				for _, player in going do
					new.coming[tostring(player.UserId)] = os.time()
				end
			end
			listings:SetAsync(serverId, new, LISTING_TIME)
			listings:RemoveAsync(game.PrivateServerId)
		end
	end)
	if not ok then
		warn(`RestartService: couldn't move the deathmatch's listing: {problem}`)
	end
end

local function goOnHere()
	table.clear(tries)
	busy = false
	workspace:SetAttribute("Restarting", nil)
end

-- Sends everyone to a new server on `map`. Returns what happened, in words.
local function move(map: string): string
	local going = Players:GetPlayers()
	local parties: { [string]: number } = {} -- by UserId, whose party they are in (as the menu's queue says it)
	for _, player in going do
		tries[player] = 1
		local leader = Parties.leader(player)
		if leader then
			parties[tostring(player.UserId)] = leader
		end
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	-- what the menu sends too (Server.server); mapChosen: this map, even if FLAGS.MAP names another
	options:SetTeleportData({ mode = FLAGS.MODE, map = map, mapChosen = true, ai = FLAGS.AI_ENABLED, parties = parties })
	MatchService:halt() -- called off: nobody wins or loses it
	local ok, result = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, going, options)
	if not ok then
		goOnHere()
		return `Couldn't send everyone to the new server: {result}`
	end
	task.spawn(moveListing, result.ReservedServerAccessCode, result.PrivateServerId, map, going)
	task.delay(GIVE_UP, goOnHere)
	return `Restarting on {map}.`
end

-- Restarts the game. `map`: the name of the one to play next, or nil for the same one. Returns what happened, in words.
function RestartService.restart(_self, map: string?): string
	if busy then
		return "It is restarting already."
	elseif FLAGS.MODE == "tutorial" then
		return `The tutorial can't be restarted like this: use "tutorial".`
	elseif map and not table.find(CurrentMap.names(), map) then
		return `There is no map called {map}.`
	end
	local current = CurrentMap.get()
	local wanted = map or (current and current.Name)
	if not wanted then
		return "There is no map to restart."
	end
	if RunService:IsStudio() then
		if map and current and map ~= current.Name then
			return `Studio can't open a new server: set MAP = "{map}" in Shared/FLAGS and press Play again.`
		elseif not MatchService:isPlaying() then
			return "Studio can't open a new server, and no match is going on to start over: stop and press Play again."
		end
		MatchService:halt()
		MatchService:start(nil)
		return "The match starts over."
	end
	busy = true
	workspace:SetAttribute("Restarting", true)
	return move(wanted)
end

-- Called by the Settings panel's admin buttons.
function RestartService.ask(self, player: Player, map: any): string
	if player:GetAttribute("Admin") ~= true then
		return "Only admins can do that."
	end
	return self:restart(if type(map) == "string" then map else nil)
end

function RestartService.init(self)
	self.networker = Networker.server.new("RestartService", self, { self.ask })
	MatchService.changeMap = function(map: string)
		local said = self:restart(map)
		if not busy then
			warn(`The vote's map: {said}`) -- (it goes on here)
		end
	end
	TeleportService.TeleportInitFailed:Connect(function(player, _result, message, placeId, options)
		local count = tries[player]
		if not count then
			return -- somewhere else (LobbyService, TutorialService)
		end
		warn(`RestartService: couldn't send {player.Name}: {message}`)
		if count < TRIES then
			tries[player] = count + 1
			task.wait(count)
			if player.Parent and tries[player] then
				pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player }, options)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		tries[player] = nil
	end)
end

return RestartService
