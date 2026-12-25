-- Parties: made from the menu's sidebar (Interface/Lobby/Social), or in chat with "/invite name", "/accept name" (the
-- name of whoever invited them) and "/leave". Whoever invited is the leader, and only they invite. QueueService sends a
-- party to the same match, where TeamService puts it on one team.
-- Everyone in a party is in the same server of the menu. A friend who isn't in this one can be invited too: the invite
-- waits in the MemoryStore, every other server is told to look, and accepting it brings them here first.
-- A party that comes back from a match together is put together again (the game's LobbyService says who was in it).
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)
local DataService = require(script.Parent.DataService)
local Friends = require(script.Parent.Friends)

local INVITE_TIME = 60 -- seconds an invite can be accepted for
local FAR_INVITE_TIME = 300 -- the same for a friend who isn't in this server, who may have to join the game first
local GIVE_UP = 20 -- seconds after which someone who is still here may try again
local ARRIVE_TIME = 90 -- seconds someone who accepted has to get to this server
local AGAIN_AFTER = 20 -- seconds before the same player can be invited again
local MOST_INVITES, PER = 10, 60 -- invites one player can send in this many seconds
local TOPIC = "PartyInvites"
local RETRY = 30 -- seconds

-- `job`: the server the inviter is in, when that isn't this one. `accepted`: they are on their way to it.
type Invite = { id: number, name: string, display: string, ends: number, job: string?, accepted: boolean? }

local PartyService = {
	say = nil :: ((Player, string) -> ())?, -- shows a player a line of text; set by QueueService
	changing = nil :: ((Player) -> ())?, -- someone's party is about to change; set by QueueService
}

local parties: { [Player]: { Player } } = {} -- by leader, leader first
local partyOf: { [Player]: Player } = {} -- member -> leader
local invites: { [Player]: { [number]: Invite } } = {} -- invited -> inviter's id
local sent: { [Player]: { [number]: number } } = {} -- inviter -> invited's id -> when (os.clock())
local travelling: { [Player]: boolean } = {} -- off to another server
local cameBack: { [Player]: { [string]: number } } = {} -- from a match in a party: by UserId, whose party each was in

local far = MemoryStoreService:GetHashMap("PartyInvites") -- by the invited's id: their Invites, by the inviter's id

local function say(player: Player, text: string)
	if PartyService.say then
		PartyService.say(player, text)
	end
end

local function groupOf(player: Player): { Player }?
	local leader = partyOf[player] or (if parties[player] then player else nil)
	return if leader then parties[leader] else nil
end

-- Who queues with this player: their party (the leader first), or only them. A list of the caller's own.
function PartyService.members(_self, player: Player): { Player }
	return table.clone(groupOf(player) or { player })
end

-- Whether they are in a party somebody else leads.
function PartyService.isFollower(_self, player: Player): boolean
	return partyOf[player] ~= nil
end

---------------------------------------------------------------------
-- Telling clients

local function partyFor(player: Player): any
	local party = groupOf(player)
	if not party then
		return nil
	end
	local list = {}
	for _, member in party do
		table.insert(list, { id = member.UserId, name = member.Name, display = member.DisplayName })
	end
	return { leader = party[1].UserId, members = list, most = Config.MaxPlayers }
end

local function invitesFor(player: Player): { any }
	local list = {}
	for id, invite in (invites[player] or {}) :: { [number]: Invite } do
		local left = invite.ends - os.time()
		if left > 0 and not invite.accepted then
			table.insert(list, { id = id, name = invite.name, display = invite.display, left = left })
		end
	end
	return list
end

local function tellParty(self, player: Player)
	if player.Parent then
		self.networker:fire(player, "party", partyFor(player))
	end
end

local function tellInvites(self, player: Player)
	if player.Parent then
		self.networker:fire(player, "invites", invitesFor(player))
	end
end

-- Called by the sidebar once it is listening.
function PartyService.ready(_self, player: Player): (any, { any })
	return partyFor(player), invitesFor(player)
end

---------------------------------------------------------------------
-- Invites to other servers

-- Changes a player's invites in the MemoryStore. Yields; returns whether it worked.
local function updateFar(userId: number, change: ({ [string]: Invite }) -> ()): boolean
	local ok, problem = pcall(far.UpdateAsync, far, tostring(userId), function(old: any)
		local list = if type(old) == "table" then old else {}
		for id, invite in list do
			if invite.ends <= os.time() then
				list[id] = nil
			end
		end
		change(list)
		return list
	end, FAR_INVITE_TIME)
	if not ok then
		warn(`PartyService: {problem}`)
	end
	return ok
end

local function forget(player: Player, inviterId: number, invite: Invite?)
	if invites[player] then
		invites[player][inviterId] = nil
	end
	if invite and invite.job then
		task.spawn(updateFar, player.UserId, function(list)
			list[tostring(inviterId)] = nil
		end)
	end
end

---------------------------------------------------------------------
-- Parties

function PartyService.leave(self, player: Player)
	local party = groupOf(player)
	if not party then
		return
	end
	local leader = party[1]
	cameBack[player] = nil -- so the rest of it, still arriving, doesn't bring them back in
	if PartyService.changing then
		PartyService.changing(player)
	end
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
			say(member, `{player.DisplayName} left the party. {newLeader.DisplayName} is the leader`)
		end
	else
		for _, member in party do
			say(member, "The party was disbanded")
		end
	end
	for _, member in party do
		tellParty(self, member)
	end
	say(player, "You left the party")
	tellParty(self, player)
end

-- Puts the player in the inviter's party, both being here. The caller has checked that they were invited.
local function join(self, player: Player, inviter: Player)
	if groupOf(player) then
		say(player, "Leave your party first")
		return
	end
	if partyOf[inviter] then
		say(player, "They are not the leader any more")
		return
	end
	local party = parties[inviter]
	if party and #party >= Config.MaxPlayers then
		say(player, "That party is full")
		return
	end
	if PartyService.changing then -- they queue again with the new one
		PartyService.changing(inviter)
		PartyService.changing(player)
	end
	if not party then
		party = { inviter }
		parties[inviter] = party
	end
	table.insert(party :: { Player }, player)
	partyOf[player] = inviter
	cameBack[player] = nil
	for _, member in party :: { Player } do
		say(member, `{player.DisplayName} joined the party`)
		tellParty(self, member)
	end
end

-- Puts someone who has come back from a match with their party in it again, with those of it who are here already.
local function reunite(self, player: Player)
	local ok, data = pcall(player.GetJoinData, player)
	local teleport = if ok and data and data.SourcePlaceId == Config.GamePlaceId then data.TeleportData else nil
	local list = if type(teleport) == "table" then teleport.parties else nil
	local id = tostring(player.UserId)
	local leader = if type(list) == "table" then list[id] else nil
	if not leader or groupOf(player) then
		return
	end
	cameBack[player] = list
	local mate: Player? = nil
	for other, theirs in cameBack do
		if other ~= player and theirs[id] == leader and theirs[tostring(other.UserId)] == leader then
			mate = other
			break
		end
	end
	if not mate then
		return -- the first of them
	end
	local party = groupOf(mate) or { mate }
	if #party >= Config.MaxPlayers then
		return
	end
	if PartyService.changing then
		PartyService.changing(mate)
	end
	parties[party[1]] = nil
	table.insert(party, if player.UserId == leader then 1 else #party + 1, player)
	parties[party[1]] = party
	for _, member in party do
		partyOf[member] = if member == party[1] then nil else party[1]
	end
	for _, member in party do
		tellParty(self, member)
	end
end

-- Why this player can't invite anyone just now, or nil if they can.
local function cantInvite(player: Player, userId: number): string?
	if partyOf[player] then
		return "Only the party leader can invite"
	end
	local party = parties[player]
	if party and #party >= Config.MaxPlayers then
		return "Your party is full"
	end
	local mine = sent[player] or {}
	if mine[userId] and os.clock() - mine[userId] < AGAIN_AFTER then
		return "You have just invited them"
	end
	local count = 0
	for id, at in mine do
		if os.clock() - at > PER then
			mine[id] = nil
		else
			count += 1
		end
	end
	return if count >= MOST_INVITES then "Too many invites, wait a little" else nil
end

local function inviteHere(self, player: Player, other: Player): boolean
	local why = cantInvite(player, other.UserId)
	if not why and groupOf(other) then
		why = `{other.DisplayName} is already in a party`
	end
	if why then
		say(player, why)
		return false
	end
	sent[player] = sent[player] or {}
	sent[player][other.UserId] = os.clock()
	invites[other] = invites[other] or {}
	invites[other][player.UserId] =
		{ id = player.UserId, name = player.Name, display = player.DisplayName, ends = os.time() + INVITE_TIME }
	say(player, `Invited {other.DisplayName}`)
	say(other, `{player.DisplayName} invited you to a party`)
	tellInvites(self, other)
	return true
end

-- Invites whoever has this UserId: anyone in this server, or a friend who isn't. Yields. Returns whether they were
-- invited, and whether they are somewhere else.
function PartyService.invite(self, player: Player, userId: unknown): (boolean, boolean)
	if type(userId) ~= "number" or userId % 1 ~= 0 or userId == player.UserId then
		return false, false
	end
	local other = Players:GetPlayerByUserId(userId)
	if other then
		return inviteHere(self, player, other), false
	end
	local why = cantInvite(player, userId)
	if why then
		say(player, why)
		return false, true
	end
	-- counted before anything yields, so asking many times at once doesn't get round the limit
	sent[player] = sent[player] or {}
	sent[player][userId] = os.clock()
	if not Friends.are(player, userId) then
		say(player, "You can only invite friends from outside this server")
		return false, true
	end
	local invite: Invite =
		{ id = player.UserId, name = player.Name, display = player.DisplayName, ends = os.time() + FAR_INVITE_TIME, job = game.JobId }
	local ok = updateFar(userId, function(list)
		list[tostring(player.UserId)] = invite
	end)
	if not ok then
		if sent[player] then
			sent[player][userId] = nil
		end
		say(player, "Couldn't send that invite, try again")
		return false, true
	end
	if not RunService:IsStudio() then
		pcall(MessagingService.PublishAsync, MessagingService, TOPIC, userId)
	end
	say(player, "Invite sent")
	return true, true
end

-- Takes a player to the server of whoever invited them; `arrive` there puts them in the party.
local function travel(self, player: Player, invite: Invite)
	travelling[player] = true
	say(player, `Joining {invite.display}...`)
	local ok = updateFar(player.UserId, function(list)
		local saved = list[tostring(invite.id)] or table.clone(invite)
		saved.accepted, saved.ends = true, os.time() + ARRIVE_TIME
		list[tostring(invite.id)] = saved
	end)
	if ok and player.Parent then
		if PartyService.changing then
			PartyService.changing(player)
		end
		DataService:saveNow(player) -- the other server may load it before this one has saved it on their way out
		local options = Instance.new("TeleportOptions")
		options.ServerInstanceId = invite.job :: string
		local problem
		ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, options)
		if not ok then
			warn(`PartyService: couldn't take {player.Name} to their party: {problem}`)
		end
		task.delay(GIVE_UP, function()
			travelling[player] = nil
		end)
	end
	if not ok then
		travelling[player] = nil
		forget(player, invite.id, invite)
		say(player, "Couldn't join that party")
	end
end

-- Accepts an invite from whoever has this UserId.
function PartyService.accept(self, player: Player, inviterId: unknown)
	if type(inviterId) ~= "number" or travelling[player] then
		return
	end
	local invite = invites[player] and invites[player][inviterId]
	if not invite or invite.accepted or os.time() > invite.ends then
		say(player, "That invite has run out")
		tellInvites(self, player)
		return
	end
	if groupOf(player) then
		say(player, "Leave your party first")
		return
	end
	local inviter = Players:GetPlayerByUserId(inviterId)
	if inviter then
		forget(player, inviterId, invite)
		join(self, player, inviter)
	elseif invite.job then
		invites[player][inviterId] = nil
		travel(self, player, invite)
	else
		forget(player, inviterId, invite)
		say(player, `{invite.display} has left`)
	end
	tellInvites(self, player)
end

function PartyService.decline(self, player: Player, inviterId: unknown)
	local invite = type(inviterId) == "number" and invites[player] and invites[player][inviterId]
	if not invite then
		return
	end
	forget(player, inviterId :: number, invite)
	tellInvites(self, player)
	local inviter = Players:GetPlayerByUserId(inviterId :: number)
	if inviter then
		say(inviter, `{player.DisplayName} declined your invite`)
	end
end

-- Finds the invites sent to a player from other servers, or from this one before they came: as they arrive, and
-- when another server says there is a new one. One they have accepted already puts them in the party.
local function collect(self, player: Player)
	local ok, list = pcall(far.GetAsync, far, tostring(player.UserId))
	if not ok or type(list) ~= "table" or not player.Parent then
		return
	end
	local mine = invites[player] or {}
	invites[player] = mine
	for _, invite in list :: { [string]: Invite } do
		local inviter = Players:GetPlayerByUserId(invite.id)
		if invite.ends <= os.time() or travelling[player] then
			continue
		elseif not invite.accepted then
			local known = mine[invite.id]
			local new = not known or known.ends < invite.ends
			mine[invite.id] = invite
			if new then
				say(player, `{invite.display} invited you to a party`)
			end
		elseif invite.job == game.JobId then
			forget(player, invite.id, invite)
			if inviter then
				join(self, player, inviter)
			else
				say(player, `{invite.display} has left`)
			end
		end
	end
	tellInvites(self, player)
end

---------------------------------------------------------------------
-- In chat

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

local function command(self, player: Player, text: string)
	local word, name = text:match("^/(%a+)%s*(.-)%s*$")
	if not word then
		return
	end
	word = word:lower()
	if word == "leave" then
		self:leave(player)
	elseif (word == "invite" or word == "accept") and name ~= "" then
		local other = find(name, player)
		if not other then
			say(player, `No player called {name} here`)
		elseif word == "invite" then
			inviteHere(self, player, other)
		else
			self:accept(player, other.UserId)
		end
	end
end

function PartyService.init(self)
	self.networker = Networker.server.new("PartyService", self, { self.ready, self.invite, self.accept, self.decline, self.leave })
	local function arrive(player: Player)
		player.Chatted:Connect(function(text)
			command(self, player, text)
		end)
		reunite(self, player)
		collect(self, player)
	end
	Players.PlayerAdded:Connect(arrive)
	for _, player in Players:GetPlayers() do
		task.spawn(arrive, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:leave(player)
		invites[player], sent[player], travelling[player], cameBack[player] = nil, nil, nil, nil
		for other, list in invites do
			local invite = list[player.UserId]
			if invite and not invite.job then
				list[player.UserId] = nil
				tellInvites(self, other)
			end
		end
	end)
	TeleportService.TeleportInitFailed:Connect(function(player)
		if travelling[player] then
			travelling[player] = nil
			say(player, "Couldn't join that party: their server may be full")
		end
	end)
	if RunService:IsStudio() then
		return -- a test isn't for the real servers
	end
	task.spawn(function()
		while true do
			local ok = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message: any)
				local player = type(message.Data) == "number" and Players:GetPlayerByUserId(message.Data)
				if player then
					collect(self, player)
				end
			end)
			if ok then
				return
			end
			task.wait(RETRY)
		end
	end)
end

return PartyService
