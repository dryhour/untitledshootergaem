-- Writes down each player's matches as they end, by game mode (Shared/GameModes): the last KEEP of each, and totals of
-- all of them. The main menu shows them (its CareerService). MatchService says how a match ended, and GunGameService a 1v1
-- or a gun game (both are its ladder of guns; the score is how many of them each got through).
-- Someone who leaves early gets that match as "left", which counts as played but not won.
-- It has a data store of its own, so it can't get in the way of what the menu saves. What is in it, for each player:
--   { modes = { [mode] = { totals = { matches, wins, kills, deaths }, matches = { newest first } } } }
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared.Agents)
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local GameModes = require(Shared.GameModes)
local Roster = require(script.Parent.Parent.Modules.Roster)
local GunGameService = require(script.Parent.GunGameService)
local KillFeedService = require(script.Parent.KillFeedService)
local MatchService = require(script.Parent.MatchService)
local PunishService = require(script.Parent.PunishService)

local STORE, KEY = "MatchHistory", "User_" -- and their UserId; the menu's CareerService reads it
local KEEP = 20 -- of each mode
local TRIES = 3
local CLOSE_TIME = 25 -- seconds the server waits for saves as it closes

local HistoryService = {}

local store: DataStore? = nil
local mode = ""
local stats: { [Player]: { kills: number, deaths: number } } = {} -- in the match going on
local over = false -- a gun game has been won, and the next hasn't started
local saving = 0
local closing = false

local function statsOf(player: Player): { kills: number, deaths: number }
	stats[player] = stats[player] or { kills = 0, deaths = 0 }
	return stats[player]
end

local function save(userId: number, match: any)
	if not store or userId <= 0 then -- (a test player in Studio)
		return
	end
	saving += 1
	for try = 1, TRIES do
		local ok, problem = pcall(store.UpdateAsync, store, KEY .. userId, function(old: any)
			local data = if type(old) == "table" then old else {}
			data.modes = data.modes or {}
			local own = data.modes[mode] or { totals = {}, matches = {} }
			data.modes[mode] = own
			local function count(name: string, amount: number)
				own.totals[name] = (own.totals[name] or 0) + amount
			end
			count("matches", 1)
			count("wins", if match.result == "win" then 1 else 0)
			count("kills", match.kills)
			count("deaths", match.deaths)
			table.insert(own.matches, 1, match)
			while #own.matches > KEEP do
				table.remove(own.matches)
			end
			return data, { userId }
		end)
		if ok then
			break
		end
		warn(`HistoryService: couldn't save a match of {userId}: {problem}`)
		if try < TRIES then
			task.wait(try * 2)
		end
	end
	saving -= 1
end

-- A player's match is over; `won` is nil if they left it.
local function result(player: Player, won: boolean?, mine: number, theirs: number, agent: string?)
	local own = statsOf(player)
	stats[player] = nil
	local map = CurrentMap.get()
	task.spawn(save, player.UserId, {
		at = os.time(),
		map = if map then map.Name else "?",
		result = if won == nil then "left" elseif won then "win" else "loss",
		mine = mine,
		theirs = theirs,
		kills = own.kills,
		deaths = own.deaths,
		agent = if agent and Agents.All[agent] then Agents.All[agent].Name else nil,
	})
end

-- Whether someone leaving now is the server's doing rather than theirs.
local function ending(): boolean
	return closing or PunishService:isClosing()
end

---------------------------------------------------------------------
-- Gun games

-- The guns of the ladder they have got through.
local function guns(player: Player, won: boolean): number
	local level = (player:GetAttribute("GunGameLevel") or 1) :: number
	return if won then (player:GetAttribute("GunGameMax") or level) :: number else level - 1
end

-- The game is over for everyone in `players`; `winner` is nil when `left` left it to the others.
local function gunGameOver(players: { Player }, winner: Player?, left: Player?)
	over = true
	for _, player in players do
		local won = player == winner or (left ~= nil and player ~= left)
		local best = 0
		for _, other in players do
			if other ~= player then
				best = math.max(best, guns(other, other == winner))
			end
		end
		local how: boolean? = won
		if player == left then
			how = nil
		end
		result(player, how, guns(player, player == winner), best)
	end
end

local function watchGunGame()
	GunGameService.onWon = function(winner: Player)
		if over then
			return
		end
		over = true
		task.defer(function() -- once the kill that won it has been counted
			local players = Players:GetPlayers()
			if #players > 1 then -- nobody to beat isn't a win
				gunGameOver(players, winner, nil)
			end
		end)
	end
	GunGameService.onRestart = function()
		over = false
		table.clear(stats)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- (before anyone has been killed there is no game to lose, and an admin restarting it isn't losing: RestartService)
		if over or ending() or next(stats) == nil or workspace:GetAttribute("Restarting") then
			return
		end
		local players = { player }
		for _, other in Players:GetPlayers() do
			if other ~= player then
				table.insert(players, other)
			end
		end
		if #players == 2 then -- a 1v1: it can't go on
			gunGameOver(players, nil, player)
		end
	end)
end

function HistoryService.init(_self)
	mode = tostring(FLAGS.MODE)
	local kept = false
	for _, each in GameModes do
		kept = kept or each.Id == mode
	end
	local matches = FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED
	if not kept or not (matches or FLAGS.GUN_GAME) then
		return
	end
	local ok, found = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
	if ok then
		store = found
	end
	if matches then
		MatchService.onPlaying = function()
			table.clear(stats)
		end
		MatchService.onResult = function(player: Player, won: boolean?, mine: number, theirs: number, agent: string?)
			if won ~= nil or not ending() then
				result(player, won, mine, theirs, agent)
			end
		end
	else
		watchGunGame()
	end
	KillFeedService:onKilled(function(victim: any, killer: any)
		if not victim or (matches and not MatchService:isPlaying()) then
			return
		end
		if not Roster.isBot(victim) and victim.Parent then
			statsOf(victim).deaths += 1
		end
		local enemy = killer and killer ~= victim and (killer.Team == nil or killer.Team ~= victim.Team)
		if enemy and not Roster.isBot(killer) and killer.Parent then
			statsOf(killer).kills += 1
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function() -- after the above has asked for the result
			stats[player] = nil
		end)
	end)
	game:BindToClose(function()
		closing = true
		local deadline = os.clock() + CLOSE_TIME
		while saving > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return HistoryService
