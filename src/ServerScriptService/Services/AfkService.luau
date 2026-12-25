-- Whoever does nothing at all for a whole round of a ranked match (GameModes) is AFK. From the next round on they aren't
-- spawned (RoundService) and can only watch, until they press or move something: then they are back in the round after that.
-- Each time counts toward a ban from the ranked queue (MatchConfig.Afk), written down once their match is over or they have
-- left it; the menu's QueueService reads it. What is in the data store for each player: { strikes, last, ends } (os.time()).
-- The player's AFK attribute is "away" while they are, and "back" from doing something until the round they play again.
-- AfkController says when they do something, and shows it.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.MatchConfig)
local FLAGS = require(Shared.FLAGS)
local GameModes = require(Shared.GameModes)
local RoundConfig = require(Shared.RoundConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)

local MatchService = require(script.Parent.MatchService)

local STORE, KEY = "QueueBans", "User_" -- and their UserId; the menu's QueueService reads it
local TRIES = 3
local CLOSE_TIME = 20 -- seconds the server waits for saves as it closes

local AfkService = {}

local store: DataStore? = nil
local idle: { [Player]: boolean } = {} -- in this round from its start, and nothing from them yet
local strikes: { [Player]: number } = {} -- in this match, not written down yet
local startedAt = 0
local saving = 0

local function save(userId: number, count: number)
	if not store or userId <= 0 then
		return
	end
	saving += 1
	for try = 1, TRIES do
		local ok, problem = pcall(store.UpdateAsync, store, KEY .. userId, function(old: any)
			local now = os.time()
			local data = if type(old) == "table" then old else { strikes = 0, last = 0, ends = 0 }
			local before = if now - data.last > Config.Afk.Forget then 0 else data.strikes
			data.strikes = before + count
			data.last = now
			data.ends = math.max(data.ends, now + Config.Afk.Bans[math.min(data.strikes, #Config.Afk.Bans)])
			return data, { userId }
		end)
		if ok then
			break
		end
		warn(`AfkService: couldn't save {userId}: {problem}`)
		task.wait(try * 2)
	end
	saving -= 1
end

local function settle(player: Player)
	local count = strikes[player]
	strikes[player] = nil
	if count then
		task.spawn(save, player.UserId, count)
	end
end

local function roundStarted()
	table.clear(idle)
	startedAt = os.clock()
	for userId, entry in MatchService:logged() do
		local player = Players:GetPlayerByUserId(userId)
		if player and not entry.away then
			if player:GetAttribute("AFK") == "back" then
				player:SetAttribute("AFK", nil)
			end
			idle[player] = player:GetAttribute("AFK") == nil or nil
		end
	end
end

local function roundEnded()
	if os.clock() - startedAt < RoundConfig.BuyTime then
		return -- over before it began
	end
	for player in idle do
		if player.Parent then
			player:SetAttribute("AFK", "away")
			strikes[player] = (strikes[player] or 0) + 1
		end
	end
	table.clear(idle)
end

-- Called by AfkController: they have pressed or moved something.
function AfkService.active(_self, player: Player)
	idle[player] = nil
	if player:GetAttribute("AFK") == "away" then
		player:SetAttribute("AFK", "back")
	end
end

function AfkService.init(self)
	self.networker = Networker.server.new("AfkService", self, { self.active })
	local ranked = false
	for _, mode in GameModes :: { any } do
		ranked = ranked or (mode.Id == FLAGS.MODE and mode.Ranked == true)
	end
	if not ranked or not FLAGS.MATCHES_ENABLED or not FLAGS.TEAMS_ENABLED then
		return
	end
	if not RunService:IsStudio() then -- testing never gets anyone banned
		local ok, found = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
		store = if ok then found else nil
	end
	MatchService.onRoundStarted = roundStarted
	MatchService.onRoundEnded = roundEnded
	MatchService.onOver = function()
		table.clear(idle)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("AFK", nil)
			settle(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		idle[player] = nil
		settle(player)
	end)
	game:BindToClose(function()
		local deadline = os.clock() + CLOSE_TIME
		while saving > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return AfkService
