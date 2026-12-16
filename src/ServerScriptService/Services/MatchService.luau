-- With FLAGS.MATCHES_ENABLED, plays whole matches, made of RoundService's rounds:
--   lobby: nobody has a body until someone types MatchConfig.StartWord in chat (MatchController sends it)
--   select: everyone picks an agent (Shared/Agents) and locks it in; a team can't have one twice
--   playing: rounds until a team has won MatchConfig.RoundsToWin, with sides swapped at half time and overtime
--   ended: who won, for a few seconds, then the lobby again
-- It also keeps everyone's credits and what they have bought, and sells them more (the shop, B on the client).
-- Whoever is alive when a round ends keeps what they have; the dead start again from their free gun.
-- The two teams are squads 1 and 2; which one is attacking changes, and player.Team follows it.
-- What everyone can see is in player attributes: Squad, Agent, Locked, Credits and Guns (names, with commas).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared.Agents)
local Attachments = require(Shared.Attachments)
local Config = require(Shared.MatchConfig)
local FLAGS = require(Shared.FLAGS)
local Shop = require(Shared.Shop)
local Networker = require(ReplicatedStorage.Packages.Networker)

local AttachmentService = require(script.Parent.AttachmentService)
local BombService = require(script.Parent.BombService)
local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local LoadoutService = require(script.Parent.LoadoutService)
local RoundService = require(script.Parent.RoundService)
local TeamService = require(script.Parent.TeamService)

-- Which side won, for each way a round can end. "restart" isn't here: nobody wins it, and it is played again.
local WINNER = {
	defused = "Defenders",
	attackersDead = "Defenders",
	timeUp = "Defenders",
	defendersDead = "Attackers",
	exploded = "Attackers",
}

type Phase = "lobby" | "select" | "playing" | "ended"
-- One of their guns: the attachment on it in each slot (slot → Shop key), and what of it was bought this round
-- (the gun itself, its attachments by key), which can still be sold back for what it cost.
type Gun = { fitted: { [string]: string }, fresh: boolean, parts: { [string]: boolean } }
type Member = {
	squad: number,
	hover: string?, -- the agent they are looking at, before locking in
	agent: string?, -- once locked in
	credits: number,
	guns: { [number]: Gun }, -- by place in their agent's Guns; the first is always there
	grenade: boolean,
	grenadeFresh: boolean?, -- bought this round
}

local phase: Phase = "lobby"
local members: { [Player]: Member } = {}
local selectEnds = 0 -- workspace:GetServerTimeNow()
local buyEnds, roundEnds = 0, 0
local scores = { 0, 0 }
local history: { { squad: number, side: string, how: string } } = {} -- each round that was won, in order
local attacking = 1 -- the squad attacking
local losses = { 0, 0 } -- rounds lost in a row
local roundOver = false
local lastWinner = 0 -- the squad that won the round that just ended; 0 for nobody
local planted = false
local winner = 0 -- of the match, once it has ended
local fielded = { false, false } -- squads that have had anyone in this match

local MatchService = {}

local function newGun(fresh: boolean): Gun
	return { fitted = {}, fresh = fresh, parts = {} }
end

local function startOver(member: Member)
	member.guns = { newGun(false) }
	member.grenade = false
	member.grenadeFresh = false
end

local function gunsOf(member: Member): { any }
	local agent = member.agent and Agents.All[member.agent]
	return if agent then agent.Guns else {}
end

-- The tool of theirs that is this gun, in hand or in the backpack.
local function toolFor(player: Player, gun: string): Tool?
	for _, place in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, tool in if place then place:GetChildren() else {} do
			if tool:IsA("Tool") and tool:GetAttribute("GunType") == gun then
				return tool
			end
		end
	end
	return nil
end

-- Puts on the tool the attachments that should be on it, and takes off the rest (so a gun starts with
-- iron sights, not the sight its model comes with).
local function fit(tool: Tool, gunName: string, gun: Gun)
	for _, slot in Attachments.Slots do
		local key = gun.fitted[slot]
		local name = key and Shop.attachmentFor(gunName, key)
		if name then
			AttachmentService:attach(tool, name)
		else
			AttachmentService:detach(tool, slot)
		end
	end
end

local function sideName(squad: number): string
	return if squad == attacking then "Attackers" else "Defenders"
end

local function isOver(): boolean
	local a, b = scores[1], scores[2]
	local last = Config.RoundsToWin - 1
	if a >= last and b >= last then
		return math.abs(a - b) >= Config.OvertimeLead
	end
	return a >= Config.RoundsToWin or b >= Config.RoundsToWin
end

local function isOvertime(): boolean
	local last = Config.RoundsToWin - 1
	return scores[1] >= last and scores[2] >= last
end

local function addCredits(member: Member, amount: number)
	member.credits = math.clamp(member.credits + amount, 0, Config.Credits.Max)
end

---------------------------------------------------------------------
-- Telling clients

-- The attributes everyone can read.
local function publish(player: Player)
	local member = members[player]
	if not member then
		for _, name in { "Squad", "Agent", "Locked", "Credits", "Guns" } do
			player:SetAttribute(name, nil)
		end
		return
	end
	local names = {}
	for index, entry in gunsOf(member) do
		if member.guns[index] then
			table.insert(names, entry.Gun)
		end
	end
	player:SetAttribute("Squad", member.squad)
	player:SetAttribute("Agent", member.agent or member.hover)
	player:SetAttribute("Locked", member.agent ~= nil)
	player:SetAttribute("Credits", member.credits)
	player:SetAttribute("Guns", table.concat(names, ","))
end

-- What one player's screen needs; their own things only for themselves.
local function snapshot(player: Player): { [string]: any }
	local member = members[player]
	local mine = nil
	if member then
		local guns = {}
		for index in gunsOf(member) do
			local gun = member.guns[index]
			guns[index] = if gun then { fitted = gun.fitted, fresh = gun.fresh, parts = gun.parts } else false
		end
		mine = {
			squad = member.squad,
			credits = member.credits,
			agent = member.agent,
			guns = guns,
			grenade = member.grenade,
			grenadeFresh = member.grenadeFresh == true,
		}
	end
	return {
		phase = phase,
		players = #Players:GetPlayers(),
		selectEnds = selectEnds,
		buyEnds = buyEnds,
		roundEnds = roundEnds,
		roundOver = roundOver,
		lastWinner = lastWinner,
		planted = planted,
		scores = scores,
		history = history,
		attacking = attacking,
		overtime = isOvertime(),
		winner = winner,
		me = mine,
	}
end

local telling = false
-- Sends everyone the state, once for all the changes made this frame.
function MatchService.tellAll(self)
	if telling then
		return
	end
	telling = true
	task.defer(function()
		telling = false
		for _, player in Players:GetPlayers() do
			publish(player)
			self.networker:fire(player, "changed", snapshot(player))
		end
	end)
end

-- Called by MatchController once it is listening.
function MatchService.ready(self, player: Player)
	publish(player)
	self.networker:fire(player, "changed", snapshot(player))
end

---------------------------------------------------------------------
-- Teams and agents

local function taken(squad: number, agent: string, except: Player?): boolean
	for other, member in members do
		if other ~= except and member.squad == squad and member.agent == agent then
			return true
		end
	end
	return false
end

-- Locks them in as `agent`, or the first one their team doesn't have yet (anyone's, if they have them all).
local function lockIn(player: Player, agent: string?)
	local member = members[player]
	if not agent or taken(member.squad, agent, player) then
		agent = nil
		for _, id in Agents.Order do
			if not taken(member.squad, id, player) then
				agent = id
				break
			end
		end
		agent = agent or Agents.Order[math.random(#Agents.Order)]
	end
	member.agent = agent
	member.hover = agent
end

-- Puts everyone on the team of their squad's side.
local function placeTeams()
	for player, member in members do
		player.Neutral = false
		player.Team = Teams:FindFirstChild(sideName(member.squad)) :: Team
	end
end

local function squadOfTeam(player: Player): number
	local deadline = os.clock() + 5
	while player.Parent and not player.Team and os.clock() < deadline do
		task.wait() -- TeamService may not have got to them yet
	end
	return if player.Team and player.Team.Name == sideName(2) then 2 else 1
end

local function join(player: Player)
	if members[player] or phase == "lobby" then
		return
	end
	local member: Member = {
		squad = squadOfTeam(player),
		credits = if isOvertime() then Config.Credits.Overtime else Config.Credits.Start,
		guns = {},
		grenade = false,
	}
	startOver(member)
	members[player] = member
	fielded[member.squad] = true
	if phase ~= "select" then
		lockIn(player, nil) -- too late to choose
	end
	MatchService:tellAll()
end

-- Called by MatchController: they are looking at an agent.
function MatchService.hover(self, player: Player, agent: any)
	local member = members[player]
	if phase ~= "select" or not member or member.agent or typeof(agent) ~= "string" or not Agents.All[agent] then
		return
	end
	member.hover = agent
	self:tellAll()
end

-- Called by MatchController: they lock in the agent they are looking at. There is no changing it after.
function MatchService.lock(self, player: Player)
	local member = members[player]
	if phase ~= "select" or not member or member.agent or not member.hover then
		return
	end
	if taken(member.squad, member.hover, player) then
		self.networker:fire(player, "refused", "A TEAMMATE HAS ALREADY LOCKED IN THAT AGENT")
		return
	end
	member.agent = member.hover
	self:tellAll()
end

---------------------------------------------------------------------
-- Their things

-- Called by LoadoutService each time they spawn, instead of its own guns: what they have.
local function equip(player: Player)
	local member = members[player]
	if phase ~= "playing" or not member then
		return
	end
	for index, entry in gunsOf(member) do
		local gun = member.guns[index]
		local tool = gun and LoadoutService:give(player, entry.Gun)
		if tool and gun then
			fit(tool, entry.Gun, gun)
		end
	end
	if member.grenade then
		GrenadeService:giveOne(player, false)
	end
end

-- Whoever is alive at the end of a round keeps what they still have; the dead start over.
local function keepOrLose()
	for player, member in members do
		if not player:GetAttribute("Alive") then
			startOver(member)
			continue
		end
		for index, entry in gunsOf(member) do
			if index > 1 and not toolFor(player, entry.Gun) then
				member.guns[index] = nil
			end
		end
		member.grenade = false
		for _, place in { player:FindFirstChildOfClass("Backpack"), player.Character } do
			for _, tool in if place then place:GetChildren() else {} do
				if tool:IsA("Tool") and CollectionService:HasTag(tool, "Grenade") then
					member.grenade = true
				end
			end
		end
	end
end

-- Their grenade that hasn't been thrown, in hand or in the backpack.
local function grenadeTool(player: Player): Tool?
	for _, place in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, tool in if place then place:GetChildren() else {} do
			if tool:IsA("Tool") and CollectionService:HasTag(tool, "Grenade") and not tool:GetAttribute("Thrown") then
				return tool
			end
		end
	end
	return nil
end

-- Buys `item` for them, or with `selling` sells it back. `item` is "gun:2" (the second of their agent's guns),
-- "attachment:2:Holo" (an attachment for it, by Shop key), "gadget" or "ability". Only what was bought this
-- round can be sold, for all it cost. An attachment bought for a slot that has one already takes its place;
-- the old one is sold back if it was bought this round, and gone if not.
local function trade(self, player: Player, item: any, selling: boolean)
	local member = members[player]
	if phase ~= "playing" or not member or not member.agent or typeof(item) ~= "string" then
		return
	end
	local function refuse(text: string)
		self.networker:fire(player, "refused", text)
	end
	if roundOver or workspace:GetServerTimeNow() >= buyEnds then
		return refuse(if selling then "YOU CAN ONLY SELL DURING THE BUY PHASE" else "YOU CAN ONLY BUY DURING THE BUY PHASE")
	end
	if not player:GetAttribute("Alive") then
		return refuse("YOU CAN'T BUY WHILE DEAD")
	end
	local OLD = "YOU CAN ONLY SELL WHAT YOU BOUGHT THIS ROUND"
	local agent = Agents.All[member.agent]
	-- Takes `price` from them, less `back` that they get back for something it replaces.
	local function pay(price: number, back: number?): boolean
		local cost = price - (back or 0)
		if member.credits < cost then
			refuse("NOT ENOUGH CREDITS")
			return false
		end
		member.credits -= cost
		return true
	end
	local function refund(price: number)
		member.credits += price -- all of it, even over the most they can have
	end

	local kind, a, b = table.unpack(string.split(item, ":"))
	local index = tonumber(a)
	local entry = index and agent.Guns[index]
	local gun = index and member.guns[index :: number]
	if kind == "gun" and entry and entry.Price then
		if selling then
			if not gun then
				return
			end
			if not gun.fresh then
				return refuse(OLD)
			end
			refund(entry.Price)
			for key in gun.parts do -- bought with it
				refund(Shop.attachment(key).Price)
			end
			member.guns[index :: number] = nil
			local tool = toolFor(player, entry.Gun)
			if tool then
				tool:Destroy()
			end
		else
			if gun then
				return refuse("YOU ALREADY HAVE IT")
			end
			if not pay(entry.Price) then
				return
			end
			gun = newGun(true)
			member.guns[index :: number] = gun
			local tool = LoadoutService:give(player, entry.Gun)
			if tool then
				fit(tool, entry.Gun, gun)
			end
		end
	elseif kind == "attachment" and entry and typeof(b) == "string" then
		local offer = Shop.attachment(b)
		if not gun or not offer or not Shop.attachmentFor(entry.Gun, b) then
			return refuse("BUY THE GUN FIRST")
		end
		local slot = offer.Slot
		if selling then
			if gun.fitted[slot] ~= b then
				return
			end
			if not gun.parts[b] then
				return refuse(OLD)
			end
			refund(offer.Price)
			gun.parts[b] = nil
			gun.fitted[slot] = nil
		else
			if gun.fitted[slot] == b then
				return refuse("YOU ALREADY HAVE IT")
			end
			local old = gun.fitted[slot]
			local back = if old and gun.parts[old] then Shop.attachment(old).Price else 0
			if not pay(offer.Price, back) then
				return
			end
			if old then
				gun.parts[old] = nil
			end
			gun.fitted[slot] = b
			gun.parts[b] = true
		end
		local tool = toolFor(player, entry.Gun)
		if tool then
			fit(tool, entry.Gun, gun)
		end
	elseif kind == "gadget" or kind == "ability" then
		local thing = if kind == "gadget" then agent.Gadget else agent.Ability
		if thing.Item ~= "Grenade" then
			return refuse(`{string.upper(thing.Name)} ISN'T MADE YET`)
		end
		if selling then
			if not member.grenade then
				return
			end
			local tool = grenadeTool(player)
			if not member.grenadeFresh then
				return refuse(OLD)
			elseif not tool then
				return refuse("IT HAS BEEN THROWN")
			end
			tool:Destroy()
			refund(thing.Price)
			member.grenade = false
			member.grenadeFresh = false
		else
			if member.grenade then
				return refuse("YOU ALREADY HAVE IT")
			end
			if not pay(thing.Price) then
				return
			end
			member.grenade = true
			member.grenadeFresh = true
			GrenadeService:giveOne(player, false)
		end
	else
		return
	end
	self:tellAll()
end

-- Called by ShopController: clicking something not bought yet.
function MatchService.buy(self, player: Player, item: any)
	trade(self, player, item, false)
end

-- Called by ShopController: clicking something bought this round.
function MatchService.sell(self, player: Player, item: any)
	trade(self, player, item, true)
end

---------------------------------------------------------------------
-- Playing

-- Called by RoundService when a round starts, before anyone spawns.
local function roundStarted(buy: number, ends: number)
	buyEnds, roundEnds = buy, ends
	roundOver = false
	planted = false
	for _, member in members do -- what was bought last round can't be sold any more
		for _, gun in member.guns do
			gun.fresh = false
			table.clear(gun.parts)
		end
		member.grenadeFresh = false
	end
	MatchService:tellAll()
	task.spawn(function() -- the bomb going down pays every attacker
		while phase == "playing" and not BombService:isOver() do
			if not planted and BombService:isPlanted() then
				planted = true
				for _, member in members do
					if member.squad == attacking then
						addCredits(member, Config.Credits.Plant)
					end
				end
				MatchService:tellAll()
			end
			task.wait(0.2)
		end
	end)
end

-- Called by RoundService as soon as a round is over, with how it ended.
local function roundEnded(how: string)
	roundOver = true
	lastWinner = 0
	local side = WINNER[how]
	if phase ~= "playing" or not side then
		MatchService:tellAll()
		return
	end
	local won = if side == "Attackers" then attacking else 3 - attacking
	scores[won] += 1
	lastWinner = won
	table.insert(history, { squad = won, side = side, how = how })
	for _, member in members do
		if member.squad == won then
			addCredits(member, Config.Credits.Win)
		else
			addCredits(member, math.min(Config.Credits.Loss + Config.Credits.LossBonus * losses[member.squad], Config.Credits.MaxLoss))
		end
	end
	losses[won] = 0
	losses[3 - won] += 1
	keepOrLose()
	MatchService:tellAll()
end

local function onKilled(victim: Player?, killer: Player?)
	local a, b = victim and members[victim], killer and members[killer]
	if phase == "playing" and a and b and a.squad ~= b.squad then
		addCredits(b, Config.Credits.Kill)
		MatchService:tellAll()
	end
end

local function swapSides()
	attacking = 3 - attacking
	placeTeams()
end

-- A team that had players and has none left; then the other one wins. (Alone, you can still play rounds.)
local function emptySquad(): number?
	local counts = { 0, 0 }
	for player, member in members do
		if player.Parent then
			counts[member.squad] += 1
		end
	end
	for squad = 1, 2 do
		if fielded[squad] and counts[squad] == 0 then
			return squad
		end
	end
	return nil
end

function MatchService.play(self)
	-- teams as they are now become the squads
	TeamService:balance()
	attacking = 1
	scores = { 0, 0 }
	losses = { 0, 0 }
	table.clear(history)
	winner = 0
	table.clear(members)
	for _, player in Players:GetPlayers() do
		local member: Member = { squad = squadOfTeam(player), credits = Config.Credits.Start, guns = {}, grenade = false }
		startOver(member)
		members[player] = member
	end
	fielded = { false, false }
	for _, member in members do
		fielded[member.squad] = true
	end
	placeTeams()

	phase = "select"
	selectEnds = workspace:GetServerTimeNow() + Config.SelectTime
	self:tellAll()
	local hurried = false
	while workspace:GetServerTimeNow() < selectEnds do
		local waiting = false
		for _, member in members do
			waiting = waiting or member.agent == nil
		end
		if not waiting and not hurried and next(members) then
			hurried = true
			selectEnds = math.min(selectEnds, workspace:GetServerTimeNow() + Config.LockedDelay)
			self:tellAll()
		end
		task.wait(0.1)
	end
	for player, member in members do
		if not member.agent then
			lockIn(player, member.hover)
		end
	end

	phase = "playing"
	local counted = 0
	while true do
		if isOvertime() then
			for _, member in members do
				member.credits = Config.Credits.Overtime
			end
		end
		self:tellAll()
		RoundService:play()
		local gone = emptySquad()
		if gone then
			winner = 3 - gone -- the other team has nobody left
			break
		end
		if isOver() then
			winner = if scores[1] > scores[2] then 1 else 2
			break
		end
		if #history ~= counted then -- not after a round that was played again
			counted = #history
			if counted == Config.HalfTime then
				swapSides()
				losses = { 0, 0 }
				for _, member in members do -- a fresh start for the second half
					member.credits = Config.Credits.Start
					startOver(member)
				end
			elseif isOvertime() then
				swapSides()
			end
		end
	end

	phase = "ended"
	self:tellAll()
	task.wait(Config.EndTime)
	for _, player in Players:GetPlayers() do
		if player.Character then
			player.Character:Destroy()
		end
		player:SetAttribute("Alive", nil)
	end
	BombService:clear()
	table.clear(members)
	phase = "lobby"
	self:tellAll()
end

-- Called by MatchController when someone types the start word in chat.
function MatchService.start(self, _player: Player)
	if phase ~= "lobby" then
		return
	end
	phase = "select" -- right away, so a second "start" does nothing
	task.spawn(self.play, self)
end

function MatchService.init(self)
	if not FLAGS.MATCHES_ENABLED or not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker = Networker.server.new("MatchService", self, { self.ready, self.start, self.hover, self.lock, self.buy, self.sell })
	LoadoutService.kit = equip
	RoundService.onStart = roundStarted
	RoundService.onEnd = roundEnded
	KillFeedService:onKilled(onKilled)
	Players.PlayerAdded:Connect(function(player)
		join(player)
		self:tellAll() -- the lobby's count
	end)
	Players.PlayerRemoving:Connect(function(player)
		members[player] = nil
		task.defer(self.tellAll, self)
	end)
end

return MatchService
