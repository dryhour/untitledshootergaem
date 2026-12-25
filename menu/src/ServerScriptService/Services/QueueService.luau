-- The Play and Practice buttons. Players in this server who queue are sent together to a new server of the game place;
-- Practice (deathmatch) waits PRACTICE_WAIT seconds for others, then joins a deathmatch that is running and has room,
-- or starts one. Teleporting doesn't work in Studio.
-- The leader of a party (PartyService) queues everyone in it together, so they go to the same server. The others' buttons do nothing while they are in one.
-- Whoever has sat out rounds of matches (the game's AfkService) can't queue for one until their ban is over, nor can their party.
-- Someone who lost their connection in the middle of a match goes straight back to it as they join (the game's RejoinService).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)
local MapPools = require(ReplicatedStorage.Shared.MapPools)
local MapViews = require(ReplicatedStorage.Shared.MapViews)
local PartyService = require(script.Parent.PartyService)

local QueueService = {}

-- The queues are global, kept in MemoryStore for every server of the menu: each queued group (a party, or one
-- player) is an entry, and every server with someone queued looks at them. The one that finds a full
-- enough set claims them, reserves a server of the game place and leaves a ticket for each player, which
-- the player's own server finds and teleports them with. Modes: "match" (anything from MinPlayers to
-- MaxPlayers, waiting Countdown seconds after the minimum), "practice" (from one to MaxPlayers, after PRACTICE_WAIT)
-- and "duel" (exactly two).
local MODES = {
	match = { most = Config.MaxPlayers },
	practice = { most = Config.MaxPlayers },
	duel = { most = 2 }, -- a 1v1 (its maps: MapPools in the game)
	gungame = { most = 2 }, -- the same, as a gun game (a new gun with every kill)
}
local ENTRY_TTL = 15 -- seconds an entry lives without its server refreshing it
local TICKET_TTL = 90
local CLAIM_TTL = 20 -- a claim older than this is stale (that server went away)
local SOLO_WAIT = 15 -- seconds alone in the match queue before a match is made with bots
local PRACTICE_WAIT = 10 -- seconds the deathmatch queue waits for others
local OPEN_TTL = 60 -- a new deathmatch server's listing, until the server keeps it up itself (DeathmatchService)
local MATCH_TTL = 3 * 60 * 60 -- how long after it began a match can be gone back to at most
local BAN_STORE, BAN_KEY = "QueueBans", "User_" -- the game's
local TICK = 2
local FADE = 1 -- seconds the map's screen gets to fade in (Interface/Lobby/MatchFound) before anyone is teleported

type Entry = { mode: string, users: { Player }, key: string, at: number }
local queue: { [Entry]: boolean } = {}
local queuedBy: { [Player]: Entry } = {}
local counts: { [string]: number } = {}
local sending: { [Player]: boolean } = {} -- on their way: their buttons do nothing
local checking: { [Player]: boolean } = {} -- being looked up in the bans

local entries = MemoryStoreService:GetSortedMap("Queue")
local tickets = MemoryStoreService:GetSortedMap("Tickets")
local deathmatches = MemoryStoreService:GetSortedMap("Deathmatches") -- running ones, by PrivateServerId
local matches = MemoryStoreService:GetHashMap("Matches") -- the same for matches: { code, map, ai }, for the server itself (RejoinService)
local rejoin = MemoryStoreService:GetHashMap("Rejoin") -- by UserId, the match they are in: the server's entry in Matches

local function say(self, player: Player, text: string)
	self.networker:fire(player, "message", text)
end

-- The map a new server of that mode is to play: chosen here, so that everyone sees it on the way there.
local function pickMap(mode: string): string
	local pool = MapPools[mode] or {}
	if #pool == 0 then -- any
		pool = {}
		for name in MapViews.All do
			table.insert(pool, name)
		end
	end
	return pool[math.random(#pool)]
end

local function failed(self, player: Player)
	if sending[player] then
		sending[player] = nil
		self.networker:fire(player, "state", "failed")
	end
end

-- Sends these players (one server for all of them) to the game place: into a reserved server by its access code
-- or a new one. `map` is the one that server plays, if others were told of it already.
local function teleport(self, everyone: { Player }, mode: string, code: string?, bots: boolean?, map: string?)
	local playing = map or pickMap(mode)
	for _, player in everyone do
		sending[player] = true
		self.networker:fire(player, "state", "teleporting", 0, 0, mode, playing)
	end
	task.wait(FADE)
	local players = {}
	for _, player in everyone do
		if player.Parent then
			table.insert(players, player)
		end
	end
	if #players == 0 then
		return
	end
	local options = Instance.new("TeleportOptions")
	if code then
		options.ReservedServerAccessCode = code
	else
		options.ShouldReserveServer = true
	end
	-- who is in a party, by UserId, and whose: the game puts them on one team (its TeamService)
	local parties: { [string]: number } = {}
	for _, player in players do
		local party = PartyService:members(player)
		if #party > 1 then
			parties[tostring(player.UserId)] = party[1].UserId
		end
	end
	options:SetTeleportData({ mode = mode, map = playing, ai = bots, parties = parties })
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, Config.GamePlaceId, players, options)
	if not ok then
		warn(`Teleport failed: {err}`)
		for _, player in players do
			failed(self, player)
		end
	end
end

-- Has the server of a new match know how it can be gone back to.
local function listMatch(serverId: string, code: string, map: string, ai: boolean?)
	local ok, err = pcall(matches.SetAsync, matches, serverId, { code = code, map = map, ai = ai }, MATCH_TTL)
	if not ok then
		warn(`Couldn't list the match: {err}`)
	end
end

-- "4 MIN", "2 H 10 MIN"
local function howLong(seconds: number): string
	local minutes = math.ceil(seconds / 60)
	if minutes < 60 then
		return `{minutes} min`
	end
	return if minutes % 60 == 0 then `{minutes // 60} h` else `{minutes // 60} h {minutes % 60} min`
end

-- Whether one of these can't queue for a match yet, and if so everyone in the group is told why. Yields.
local function banned(self, users: { Player }): boolean
	for _, user in users do
		local ok, data = pcall(function()
			return DataStoreService:GetDataStore(BAN_STORE):GetAsync(BAN_KEY .. user.UserId)
		end)
		local left = if ok and type(data) == "table" and type(data.ends) == "number" then data.ends - os.time() else 0
		if left > 0 then
			for _, other in users do
				local who = if other == user then "You are" else `{user.DisplayName} is`
				say(self, other, `{who} banned from matches for {howLong(left)} for being AFK`)
			end
			return true
		end
	end
	return false
end

-- Takes whoever's group is queued out of the queue; whether it was in.
local function leaveQueue(self, player: Player): boolean
	local entry = queuedBy[player]
	if not entry then
		return false
	end
	queue[entry] = nil
	for _, member in entry.users do
		queuedBy[member] = nil
		if member ~= player and member.Parent then
			self.networker:fire(member, "state", "idle")
		end
	end
	task.spawn(pcall, entries.RemoveAsync, entries, entry.key)
	return true
end

local function enter(self, users: { Player }, mode: string)
	local entry: Entry = { mode = mode, users = users, key = tostring(users[1].UserId), at = os.time() }
	queue[entry] = true
	local ids = {}
	for _, user in users do
		queuedBy[user] = entry
		table.insert(ids, user.UserId)
	end
	task.spawn(function()
		local ok, err = pcall(entries.SetAsync, entries, entry.key, { mode = mode, users = ids, at = entry.at }, ENTRY_TTL, entry.at)
		if not ok then
			warn(`Couldn't join the queue: {err}`)
		end
	end)
	for _, user in users do
		self.networker:fire(user, "state", "queued", #users, MODES[mode].most, mode)
	end
end

-- From the entries nobody has claimed: a set of them to send off together, oldest first, or nothing yet.
local function choose(list: { any }, mode: string): { any }?
	local info = MODES[mode]
	local picked, people = {}, 0
	local oldest = math.huge
	for _, item in list do
		local value = item.value
		if value.mode == mode and (not value.claim or os.time() - value.claimAt > CLAIM_TTL) then
			if people + #value.users <= info.most then
				table.insert(picked, item)
				people += #value.users
				oldest = math.min(oldest, value.at)
				if people == info.most then
					break
				end
			end
		end
	end
	counts[mode] = people
	if mode == "practice" then
		return if people > 0 and (people == info.most or os.time() - oldest >= PRACTICE_WAIT) then picked else nil
	end
	if mode ~= "match" then -- a 1v1 of either kind
		return if people == 2 then picked else nil
	end
	if people >= Config.MinPlayers and (people == info.most or os.time() - oldest >= Config.Countdown) then
		return picked
	end
	return nil
end

local function claim(item: any, job: string): boolean
	local ok, result = pcall(entries.UpdateAsync, entries, item.key, function(old, sort)
		if old and (not old.claim or os.time() - old.claimAt > CLAIM_TTL) then
			old.claim, old.claimAt = job, os.time()
			return old, sort
		end
		return nil
	end, ENTRY_TTL)
	return ok and result ~= nil and result.claim == job
end

local function release(item: any, job: string)
	pcall(entries.UpdateAsync, entries, item.key, function(old, sort)
		if old and old.claim == job then
			old.claim, old.claimAt = nil, nil
			return old, sort
		end
		return nil
	end, ENTRY_TTL)
end

-- A running deathmatch with room for this many more, with their places taken: its access code and map.
local function joinRunning(people: number): (string?, string?)
	local ok, list = pcall(deathmatches.GetRangeAsync, deathmatches, Enum.SortDirection.Ascending, 200)
	for _, item in if ok then list else {} do
		local function room(value: any): boolean
			return value ~= nil and value.open ~= false and value.players + people <= Config.MaxPlayers
		end
		if not room(item.value) then
			continue
		end
		local took, value = pcall(deathmatches.UpdateAsync, deathmatches, item.key, function(old, sort)
			if not room(old) then
				return nil
			end
			old.players += people
			return old, sort
		end, OPEN_TTL)
		if took and value then
			return value.code, value.map
		end
	end
	return nil, nil
end

-- Looks for a set to send off; if there is one, claims it, reserves a server and leaves everyone a ticket.
local function matchmake(self, mode: string, list: { any })
	local picked = choose(list, mode)
	if not picked then
		return
	end
	local job = if game.JobId ~= "" then game.JobId else "studio"
	local claimed = {}
	for _, item in picked do
		if claim(item, job) then
			table.insert(claimed, item)
		else
			for _, got in claimed do
				release(got, job)
			end
			return
		end
	end
	local people = 0
	for _, item in claimed do
		people += #item.value.users
	end
	local code: string?, map: string?
	if mode == "practice" then
		code, map = joinRunning(people)
	end
	if not code then
		local ok, made, serverId = pcall(TeleportService.ReserveServer, TeleportService, Config.GamePlaceId)
		if not ok then
			warn(`Couldn't reserve a server: {made}`)
			for _, got in claimed do
				release(got, job)
			end
			return
		end
		code, map = made, pickMap(mode)
		if mode == "practice" then
			local listing = { code = code, map = map, players = people }
			pcall(deathmatches.SetAsync, deathmatches, serverId, listing, OPEN_TTL)
		elseif mode == "match" then
			listMatch(serverId, code :: string, map :: string)
		end
	end
	for _, item in claimed do
		for _, id in item.value.users do
			pcall(tickets.SetAsync, tickets, tostring(id), { code = code, mode = mode, map = map }, TICKET_TTL)
		end
		pcall(entries.RemoveAsync, entries, item.key)
	end
end

-- Whoever of ours has a ticket goes now.
local function collect(self)
	local byCode: { [string]: { players: { Player }, mode: string, map: string? } } = {}
	for player, entry in queuedBy do
		local ok, ticket = pcall(tickets.GetAsync, tickets, tostring(player.UserId))
		if ok and ticket then
			pcall(tickets.RemoveAsync, tickets, tostring(player.UserId))
			local group = byCode[ticket.code] or { players = {}, mode = ticket.mode, map = ticket.map }
			byCode[ticket.code] = group
			table.insert(group.players, player)
			local index = table.find(entry.users, player)
			if index then
				table.remove(entry.users, index)
			end
			queuedBy[player] = nil
			if #entry.users == 0 then
				queue[entry] = nil
			end
		end
	end
	for code, group in byCode do
		task.spawn(teleport, self, group.players, group.mode, code, nil, group.map)
	end
end

-- Anyone who has waited SOLO_WAIT seconds for a match with nobody else in the queue gets a match of their own, with
-- bots in the other places (the main game mode only). `list` is the queue as the last look found it.
local function soloFill(self, list: { any })
	for entry in queue do
		if entry.mode ~= "match" or os.time() - entry.at < SOLO_WAIT then
			continue
		end
		local own, others = nil, 0
		for _, item in list do
			if item.value.mode == "match" then
				if item.key == entry.key then
					own = item
				elseif not item.value.claim or os.time() - item.value.claimAt > CLAIM_TTL then
					others += 1
				end
			end
		end
		if not own or others > 0 or not claim(own, if game.JobId ~= "" then game.JobId else "studio") then
			continue
		end
		local ok, code, serverId = pcall(TeleportService.ReserveServer, TeleportService, Config.GamePlaceId)
		if not ok then
			warn(`Couldn't reserve a server: {code}`)
			release(own, if game.JobId ~= "" then game.JobId else "studio")
			continue
		end
		local players = table.clone(entry.users)
		leaveQueue(self, players[1]) -- out of the queue, here and in the MemoryStore
		local map = pickMap("match")
		task.spawn(listMatch, serverId, code, map, true)
		task.spawn(teleport, self, players, "match", code, true, map)
	end
end

local function tick(self)
	if next(queue) == nil then
		return
	end
	for entry in queue do
		pcall(entries.UpdateAsync, entries, entry.key, function(old, sort)
			if old then
				return old, sort
			end
			return nil
		end, ENTRY_TTL)
	end
	local ok, list = pcall(entries.GetRangeAsync, entries, Enum.SortDirection.Ascending, 200)
	if ok then
		table.clear(counts)
		for mode in MODES do
			matchmake(self, mode, list)
		end
		soloFill(self, list)
	end
	collect(self)
	for entry in queue do
		for _, user in entry.users do
			self.networker:fire(user, "state", "queued", math.max(counts[entry.mode] or 0, #entry.users), MODES[entry.mode].most, entry.mode)
		end
	end
end

function QueueService.toggle(self, player: Player)
	if sending[player] then
		return
	end
	if PartyService:isFollower(player) then
		say(self, player, "Only the party leader can queue")
		return
	end
	local before = queuedBy[player]
	if leaveQueue(self, player) then
		self.networker:fire(player, "state", "idle")
		if before and before.mode == "match" then
			return -- it was the match queue: that press is just leaving it
		end
	end
	if checking[player] then
		return
	end
	checking[player] = true
	local stopped = banned(self, PartyService:members(player))
	checking[player] = nil
	-- (things may have changed while that was looked up)
	if stopped or not player.Parent or sending[player] or queuedBy[player] or PartyService:isFollower(player) then
		return
	end
	enter(self, PartyService:members(player), "match")
end

-- Someone has joined: if they lost their connection in a match that is still going on, back they go. Not if they came from the
-- game: then they left it themselves, or it is over.
local function backToMatch(self, player: Player)
	local known, data = pcall(player.GetJoinData, player)
	if known and data and data.SourcePlaceId == Config.GamePlaceId then
		return
	end
	local ok, found = pcall(rejoin.GetAsync, rejoin, tostring(player.UserId))
	if not ok or type(found) ~= "table" or type(found.code) ~= "string" or not player.Parent or sending[player] then
		return
	end
	leaveQueue(self, player)
	teleport(self, { player }, "match", found.code, found.ai, found.map)
end

-- The 1v1 button: a party of two goes straight to a server of their own; alone, you wait in the global queue for
-- someone else to press it. Both end up on the map Scrims, in a server nobody else can join.
local function versus(self, player: Player, mode: string)
	if sending[player] then
		return
	end
	if PartyService:isFollower(player) then
		say(self, player, "Only the party leader can start a 1v1")
		return
	end
	local before = queuedBy[player]
	if leaveQueue(self, player) then
		self.networker:fire(player, "state", "idle")
		if before and before.mode == mode then
			return
		end
	end
	local group = PartyService:members(player)
	if #group > 2 then
		say(self, player, "A 1v1 is for a party of two or fewer")
	elseif #group == 2 then
		local ok, code = pcall(TeleportService.ReserveServer, TeleportService, Config.GamePlaceId)
		if not ok then
			say(self, player, "Couldn't make a server, try again")
			return
		end
		teleport(self, group, mode, code)
	else
		enter(self, group, mode)
	end
end

function QueueService.duel(self, player: Player)
	versus(self, player, "duel")
end

function QueueService.gungame(self, player: Player)
	versus(self, player, "gungame")
end

function QueueService.practice(self, player: Player)
	if sending[player] then
		return
	end
	if PartyService:isFollower(player) then
		say(self, player, "Only the party leader can start practice")
		return
	end
	local before = queuedBy[player]
	if leaveQueue(self, player) then
		self.networker:fire(player, "state", "idle")
		if before and before.mode == "practice" then
			return -- that press is just leaving it
		end
	end
	enter(self, PartyService:members(player), "practice")
end

function QueueService.init(self)
	self.networker = Networker.server.new("QueueService", self, { self.toggle, self.practice, self.duel, self.gungame })
	PartyService.say = function(player: Player, text: string)
		say(self, player, text)
	end
	PartyService.changing = function(player: Player)
		if leaveQueue(self, player) and player.Parent then
			self.networker:fire(player, "state", "idle")
		end
	end
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick, self)
			if not ok then
				warn(`Queue: {err}`)
			end
		end
	end)
	-- it began, and then they couldn't go after all
	TeleportService.TeleportInitFailed:Connect(function(player)
		failed(self, player)
	end)
	Players.PlayerAdded:Connect(function(player)
		backToMatch(self, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(backToMatch, self, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		leaveQueue(self, player)
		sending[player] = nil
		checking[player] = nil
	end)
end

return QueueService
