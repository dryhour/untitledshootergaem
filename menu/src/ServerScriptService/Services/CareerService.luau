-- Other players' careers, for the menu's sidebar (Interface/Lobby/Social): their level, and for each game mode their totals
-- and the matches they have played. The game writes the matches down (its HistoryService). Anyone in this server can see a player's level and
-- totals, and which agent they play most; the matches are only ever sent to the player themselves and their friends.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local DataService = require(script.Parent.DataService)
local Friends = require(script.Parent.Friends)
local CareerStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CareerStats"))

local HISTORY_STORE, KEY = "MatchHistory", "User_" -- the game's
local PLAYER_STORE = "PlayerData" -- DataService's
local KEEP = 60 -- seconds what was read is used again for
local GAP = 0.4 -- seconds between one player's requests

local CareerService = {}

type Mode = { totals: any, matches: { any }? }
type Saved = { at: number, level: number, modes: { [string]: Mode } }
local cache: { [number]: Saved } = {}
local asked: { [Player]: number } = {}

local function read(store: string, key: string): (boolean, any)
	return pcall(function()
		return DataStoreService:GetDataStore(store):GetAsync(key)
	end)
end

-- What is saved about a player, or nil if it can't be read. Yields.
local function load(userId: number): Saved?
	local known = cache[userId]
	if known and os.clock() - known.at < KEEP then
		return known
	end
	local ok, history = read(HISTORY_STORE, KEY .. userId)
	if not ok then
		warn(`CareerService: {history}`)
		return nil
	end
	history = if type(history) == "table" then history else {}
	local found, data = read(PLAYER_STORE, tostring(userId))
	local level = if found and type(data) == "table" and data.AccountLevel then data.AccountLevel else 1
	local saved: Saved = { at = os.clock(), level = level, modes = history.modes or {} }
	cache[userId] = saved
	return saved
end

-- Called by the sidebar. Returns { level, friend, most (CareerStats), modes = { [mode] = { totals, matches } } }, where `matches` is only there
-- for a friend (or themselves), or nothing and why not.
function CareerService.view(_self, player: Player, userId: unknown): (any, string?)
	if type(userId) ~= "number" or userId % 1 ~= 0 then
		return nil, "THERE IS NO SUCH PLAYER"
	end
	if asked[player] and os.clock() - asked[player] < GAP then
		return nil, "WAIT A MOMENT AND TRY AGAIN"
	end
	asked[player] = os.clock()
	local friend = userId == player.UserId or Friends.are(player, userId)
	if not friend and not Players:GetPlayerByUserId(userId) then
		return nil, "YOU CAN ONLY SEE FRIENDS AND PLAYERS IN YOUR SERVER"
	end
	local saved = load(userId)
	if not saved then
		return nil, "COULDN'T LOAD THIS CAREER"
	end
	local here = Players:GetPlayerByUserId(userId)
	local level = if here and here:FindFirstChild("PlayerData") then DataService:get(here, "AccountLevel") else saved.level
	local modes: { [string]: Mode } = {}
	for mode, own in saved.modes do
		modes[mode] = { totals = own.totals, matches = if friend then own.matches else nil }
	end
	return { level = level, friend = friend, modes = modes, most = CareerStats.most(saved.modes) }
end

function CareerService.init(self)
	self.networker = Networker.server.new("CareerService", self, { self.view })
	Players.PlayerRemoving:Connect(function(player)
		asked[player] = nil
	end)
	task.spawn(function()
		while task.wait(KEEP) do
			for userId, saved in cache do
				if os.clock() - saved.at >= KEEP then
					cache[userId] = nil
				end
			end
		end
	end)
end

return CareerService
