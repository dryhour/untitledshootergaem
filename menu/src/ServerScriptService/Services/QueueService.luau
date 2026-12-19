-- The Play and Practice buttons, and parties. Players in this server who queue are sent together to a new server
-- of the game place; Practice sends one player alone. Teleporting doesn't work in Studio.
-- A party is made in chat: "/invite name", and that player types "/accept name" (the name of whoever invited them).
-- Whoever invited is the leader: their Play queues everyone in the party together, and their Practice takes the
-- whole party to the same server. "/leave" leaves a party. The others' buttons do nothing while they are in one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)

local QueueService = {}

local INVITE_TIME = 60 -- seconds an invite can be accepted for
local parties: { [Player]: { Player } } = {} -- by leader, leader first
local partyOf: { [Player]: Player } = {} -- member -> leader
local invites: { [Player]: { [Player]: number } } = {} -- invited -> inviter -> when it runs out

-- The queues are global, kept in MemoryStore for every server of the menu: each queued group (a party, or one
-- player) is an entry, and every server with someone queued looks at them. The one that finds a full
-- enough set claims them, reserves a server of the game place and leaves a ticket for each player, which
-- the player's own server finds and teleports them with. Modes: "match" (anything from MinPlayers to
-- MaxPlayers, waiting Countdown seconds after the minimum) and "duel" (exactly two).
local MODES = {
	match = { most = Config.MaxPlayers },
	duel = { most = 2 }, -- a 1v1 (its maps: MapPools in the game)
	gungame = { most = 2 }, -- the same, as a gun game (a new gun with every kill)
}
local ENTRY_TTL = 15 -- seconds an entry lives without its server refreshing it
local TICKET_TTL = 90
local CLAIM_TTL = 20 -- a claim older than this is stale (that server went away)
local SOLO_WAIT = 15 -- seconds alone in the match queue before a match is made with bots
local TICK = 2.5

type Entry = { mode: string, users: { Player }, key: string, at: number }
local queue: { [Entry]: boolean } = {}
local queuedBy: { [Player]: Entry } = {}
local counts: { [string]: number } = {}

local entries = MemoryStoreService:GetSortedMap("Queue")
local tickets = MemoryStoreService:GetSortedMap("Tickets")

local function say(self, player: Player, text: string)
	self.networker:fire(player, "message", text)
end

local function groupOf(player: Player): { Player }?
	local leader = partyOf[player] or (if parties[player] then player else nil)
	return if leader then parties[leader] else nil
end

-- Sends these players (one server for all of them) to the game place: into a reserved server by its access code
-- or a new one.
local function teleport(self, players: { Player }, mode: string, code: string?, bots: boolean?)
	for _, player in players do
		self.networker:fire(player, "state", "teleporting")
	end
	local options = Instance.new("TeleportOptions")
	if code then
		options.ReservedServerAccessCode = code
	else
		options.ShouldReserveServer = true
	end
	options:SetTeleportData({ mode = mode, map = MODES[mode] and MODES[mode].map, ai = bots })
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, Config.GamePlaceId, players, options)
	if not ok then
		warn(`Teleport failed: {err}`)
		for _, player in players do
			if player.Parent then
				self.networker:fire(player, "state", "failed")
			end
		end
	end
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
	local ok, code = pcall(TeleportService.ReserveServer, TeleportService, Config.GamePlaceId)
	if not ok then
		warn(`Couldn't reserve a server: {code}`)
		for _, got in claimed do
			release(got, job)
		end
		return
	end
	for _, item in claimed do
		for _, id in item.value.users do
			pcall(tickets.SetAsync, tickets, tostring(id), { code = code, mode = mode }, TICKET_TTL)
		end
		pcall(entries.RemoveAsync, entries, item.key)
	end
end

-- Whoever of ours has a ticket goes now.
local function collect(self)
	local byCode: { [string]: { players: { Player }, mode: string } } = {}
	for player, entry in queuedBy do
		local ok, ticket = pcall(tickets.GetAsync, tickets, tostring(player.UserId))
		if ok and ticket then
			pcall(tickets.RemoveAsync, tickets, tostring(player.UserId))
			local group = byCode[ticket.code] or { players = {}, mode = ticket.mode }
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
		teleport(self, group.players, group.mode, code)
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
		local ok, code = pcall(TeleportService.ReserveServer, TeleportService, Config.GamePlaceId)
		if not ok then
			warn(`Couldn't reserve a server: {code}`)
			release(own, if game.JobId ~= "" then game.JobId else "studio")
			continue
		end
		local players = table.clone(entry.users)
		leaveQueue(self, players[1]) -- out of the queue, here and in the MemoryStore
		teleport(self, players, "match", code, true)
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

local function members(player: Player): { Player }
	return groupOf(player) or { player }
end

local function leaveParty(self, player: Player)
	local leader = partyOf[player] or (if parties[player] then player else nil)
	local party = leader and parties[leader]
	if not leader or not party then
		return
	end
	leaveQueue(self, player)
	for _, member in party do
		partyOf[member] = nil
	end
	parties[leader] = nil
	-- the rest stay together under the next one, unless that leaves one alone
	table.remove(party, table.find(party, player))
	if #party >= 2 then
		local newLeader = party[1]
		parties[newLeader] = party
		for _, member in party do
			if member ~= newLeader then
				partyOf[member] = newLeader
			end
			say(self, member, `{player.DisplayName} left the party. {newLeader.DisplayName} is the leader`)
		end
	else
		for _, member in party do
			say(self, member, "The party was disbanded")
		end
	end
	say(self, player, "You left the party")
end

-- Whoever a name in chat means: a player in this server whose name or display name starts with it.
local function find(name: string, except: Player): Player?
	name = name:lower()
	local found: Player? = nil
	for _, player in Players:GetPlayers() do
		if player ~= except then
			if player.Name:lower() == name or player.DisplayName:lower() == name then
				return player
			elseif not found and (player.Name:lower():sub(1, #name) == name or player.DisplayName:lower():sub(1, #name) == name) then
				found = player
			end
		end
	end
	return found
end

local function invite(self, player: Player, name: string)
	local other = find(name, player)
	if not other then
		say(self, player, `No player called {name} here`)
		return
	end
	if partyOf[player] then
		say(self, player, "Only the party leader can invite")
		return
	end
	if groupOf(other) then
		say(self, player, `{other.DisplayName} is already in a party`)
		return
	end
	local party = parties[player]
	if party and #party >= Config.MaxPlayers then
		say(self, player, "Your party is full")
		return
	end
	invites[other] = invites[other] or {}
	invites[other][player] = os.clock() + INVITE_TIME
	say(self, player, `Invited {other.DisplayName}`)
	say(self, other, `{player.DisplayName} invited you to a party. Type /accept {player.Name}`)
end

local function accept(self, player: Player, name: string)
	local inviter = find(name, player)
	local until_ = inviter and invites[player] and invites[player][inviter]
	if not inviter or not until_ or os.clock() > until_ then
		say(self, player, `{name} hasn't invited you (or it ran out)`)
		return
	end
	invites[player][inviter] = nil
	if groupOf(player) then
		say(self, player, "Leave your party first (/leave)")
		return
	end
	if partyOf[inviter] then
		say(self, player, "They are not the leader any more")
		return
	end
	local party = parties[inviter]
	if not party then
		party = { inviter }
		parties[inviter] = party
	end
	if #party >= Config.MaxPlayers then
		say(self, player, "That party is full")
		return
	end
	leaveQueue(self, inviter) -- they queue again with the new one
	table.insert(party, player)
	partyOf[player] = inviter
	for _, member in party do
		say(self, member, `{player.DisplayName} joined the party`)
	end
end

local function command(self, player: Player, text: string)
	local word, rest = text:match("^/(%a+)%s*(.-)%s*$")
	if not word then
		return
	end
	word = word:lower()
	if word == "invite" and rest ~= "" then
		invite(self, player, rest)
	elseif word == "accept" and rest ~= "" then
		accept(self, player, rest)
	elseif word == "leave" then
		leaveParty(self, player)
	end
end

function QueueService.toggle(self, player: Player)
	if partyOf[player] then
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
	enter(self, members(player), "match")
end

-- The 1v1 button: a party of two goes straight to a server of their own; alone, you wait in the global queue for
-- someone else to press it. Both end up on the map Scrims, in a server nobody else can join.
local function versus(self, player: Player, mode: string)
	if partyOf[player] then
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
	local group = members(player)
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
	if partyOf[player] then
		say(self, player, "Only the party leader can start practice")
		return
	end
	leaveQueue(self, player)
	teleport(self, members(player), "practice")
end

function QueueService.init(self)
	self.networker = Networker.server.new("QueueService", self, { self.toggle, self.practice, self.duel, self.gungame })
	local function watch(player: Player)
		player.Chatted:Connect(function(text)
			command(self, player, text)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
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
	Players.PlayerRemoving:Connect(function(player)
		leaveParty(self, player)
		leaveQueue(self, player)
		invites[player] = nil
	end)
end

return QueueService
