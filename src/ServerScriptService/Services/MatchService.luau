-- With FLAGS.MATCHES_ENABLED, plays whole matches, made of RoundService's rounds:
--   lobby: nobody has a body. The match starts by itself once everyone in the server has loaded in (their
--     Player.Presence is Connected and their MatchController has said their assets are here) and nobody has joined for
--     SETTLE seconds, so a group arriving together all makes it; clients show a loading screen meanwhile
--     (Interface/Game/LoadingScreen). If someone still hasn't after MatchConfig.LoadTime, everyone is sent back to
--     the menu. Typing MatchConfig.StartWord in chat still starts it at once.
--   select: everyone picks an agent (Shared/Agents) and locks it in; a team can't have one twice
--   playing: rounds until a team has won MatchConfig.RoundsToWin, with sides swapped at half time and overtime
--   ended: who won, for a few seconds, then the lobby again
-- It also keeps everyone's credits and what they have bought, and sells them more (the shop, B on the client).
-- The economy is VALORANT's, scaled to our prices (MatchConfig.Credits): a round won or lost pays everyone on
-- the team, a loss more for each one in a row, with less for a survivor who could have saved it; kills and the
-- plant pay too. Each player gets a receipt for what the round paid them.
-- Whoever is alive when a round ends keeps what they have; the dead start again from their free gun, but keep
-- the ability charges (and gadget) they hadn't used.
-- A player can ask for one of their guns (right click in the shop); a teammate can buy it for them,
-- and a bot on their team does so by itself if it can afford it.
-- The two teams are squads 1 and 2; which one is attacking changes, and player.Team follows it.
-- What everyone can see is in player attributes: Squad, Agent, Locked, Credits, Guns (names, with commas) and
-- Wants (the place in their agent's Guns of the one they have asked for).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared.Agents)
local Attachments = require(Shared.Attachments)
local Config = require(Shared.MatchConfig)
local FLAGS = require(Shared.FLAGS)
local GunConfig = require(Shared.GunConfig)
local Shop = require(Shared.Shop)
local Networker = require(ReplicatedStorage.Packages.Networker)

local AttachmentService = require(script.Parent.AttachmentService)
local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local InventoryService = require(script.Parent.InventoryService)
local KillFeedService = require(script.Parent.KillFeedService)
local LobbyService = require(script.Parent.LobbyService)
local LoadoutService = require(script.Parent.LoadoutService)
local RoundService = require(script.Parent.RoundService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)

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
-- `payer`: the teammate who bought it for them, on request (so selling it back pays them back).
type Gun = { fitted: { [string]: string }, fresh: boolean, parts: { [string]: boolean }, payer: Player? }
type Member = {
	squad: number,
	hover: string?, -- the agent they are looking at, before locking in
	agent: string?, -- once locked in
	credits: number,
	guns: { [number]: Gun }, -- by place in their agent's Guns; the first is always there
	extra: { [string]: { gun: string, attached: { [string]: string } } }, -- guns picked up and kept, by slot
	gadget: string?, -- what they have for inventory slot 4 (an Agents Item)
	gadgetFresh: boolean?, -- bought this round, as for the rest here
	ability: boolean?, -- a use of their Q ability
	abilityFresh: boolean?,
	expensive: boolean?, -- and of their E
	expensiveFresh: boolean?,
	armor: string?, -- the shield they have on (a Shop.Armor key), with `shield` points left of it
	shield: number?,
	armorFresh: boolean?,
	request: number?, -- the gun they have asked a teammate for, by place in their agent's Guns
	earned: { kill: number, plant: number }, -- this round, for the receipt
	gadgetKept: boolean?, -- they died with their gadget unused, so they keep it
	receipt: any?, -- what the last round paid them (see roundEnded)
}

local phase: Phase = "lobby"
local BOT_GIFT_DELAY = 1 -- seconds after being asked for a gun before a bot buys it
local SETTLE = 3 -- seconds with nobody new joining before a lobby where everyone has loaded starts the match
local loaded: { [Player]: boolean } = {} -- their MatchController is listening, and all their assets are here
local joinedAt: { [Player]: number } = {} -- os.clock(); nil for whoever was here before we were
local lastJoined = os.clock()
local lobbySince = os.clock()
local NOTICE = 3 -- seconds everyone is told that they are going back to the menu before they do
local RETRY = 20 -- seconds after that before whoever is still here (the teleport failed) gets another go at loading
local returning = false -- someone didn't load in: everyone is on their way back to the menu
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
-- Every player who has been in this match, by UserId, here or not: someone who lost their connection comes back to the
-- same team, agent and credits (RejoinService sends them), and the result is written down for all of them once it is over.
-- away: os.clock() when they left; quit: it was with the door, not a lost connection; counts: they were in it after agent select
export type Logged = { member: Member, away: number?, quit: boolean?, counts: boolean }
local log: { [number]: Logged } = {}

local MatchService = {
	beforePlay = nil :: (() -> ())?, -- set by BotService: fills the empty slots with bots as a match starts
	afterPlay = nil :: (() -> ())?, -- and takes them away again once it is over
	onJoined = nil :: ((Player) -> ())?, -- someone joined a match going on: a bot makes room for them
	onLeft = nil :: ((Player, Team?) -> ())?, -- someone left one: a bot takes their place
	onPlaying = nil :: (() -> ())?, -- set by HistoryService: agent select is over and the first round is about to start
	-- and the match is over, for each one who was in it, by UserId, still here or not: their team's score, the other's, their agent
	onResult = nil :: ((number, boolean, number, number, string?) -> ())?,
	onRoundStarted = nil :: (() -> ())?, -- set by AfkService: a round is starting, and nobody has spawned yet
	onRoundEnded = nil :: (() -> ())?, -- and somebody has won one
	onOver = nil :: (() -> ())?, -- and the match
}

local function newGun(fresh: boolean): Gun
	return { fitted = {}, fresh = fresh, parts = {} }
end

local function startOver(member: Member)
	member.guns = { newGun(false) }
	member.extra = {}
	member.gadget, member.gadgetFresh = nil, false
	member.ability, member.abilityFresh = false, false
	member.expensive, member.expensiveFresh = false, false
	member.armor, member.shield, member.armorFresh = nil, nil, false
	member.request = nil
end

local function newMember(squad: number, credits: number): Member
	local member: Member = { squad = squad, credits = credits, guns = {}, extra = {}, earned = { kill = 0, plant = 0 } }
	startOver(member)
	return member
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
		for _, name in { "Squad", "Agent", "Locked", "Credits", "Guns", "Wants" } do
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
	player:SetAttribute("Wants", member.request)
end

-- What one player's screen needs; their own things only for themselves.
local function snapshot(player: Player): { [string]: any }
	local member = members[player]
	local mine = nil
	if member then
		local guns = {}
		for index in gunsOf(member) do
			local gun = member.guns[index]
			guns[index] = if gun
				then { fitted = gun.fitted, fresh = gun.fresh, parts = gun.parts, gift = gun.payer ~= nil and gun.payer ~= player }
				else false
		end
		mine = {
			squad = member.squad,
			credits = member.credits,
			agent = member.agent,
			guns = guns,
			gadget = member.gadget ~= nil,
			gadgetFresh = member.gadgetFresh == true,
			ability = member.ability == true,
			abilityFresh = member.abilityFresh == true,
			expensive = member.expensive == true,
			expensiveFresh = member.expensiveFresh == true,
			armor = member.armor,
			armorFresh = member.armorFresh == true,
			request = member.request,
			streak = losses[member.squad], -- the team's losses in a row
			receipt = member.receipt,
		}
	end
	return {
		phase = phase,
		returning = returning,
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

local playThread: thread? = nil -- the one playing the match (start, halt)
local telling = false
-- Sends everyone the state, once for all the changes made this frame.
function MatchService.tellAll(self)
	if telling then
		return
	end
	telling = true
	task.defer(function()
		telling = false
		for _, bot in Roster.bots() do
			publish(bot) -- what a player shows of themselves. First, so the screens "changed" updates can read it
		end
		for _, player in Players:GetPlayers() do
			publish(player)
			self.networker:fire(player, "changed", snapshot(player))
		end
	end)
end

-- Called by MatchController once it is listening and all their assets are here.
function MatchService.ready(self, player: Player)
	loaded[player] = true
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
	for userId, entry in log do -- someone who may still come back
		if entry.away and not entry.quit and entry.member.squad == squad and entry.member.agent == agent and not (except and except.UserId == userId) then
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
	if members[player] or phase == "lobby" or player:GetAttribute("InTutorial") then
		return
	end
	local member: Member
	local entry = if Roster.isBot(player) then nil else log[player.UserId]
	if entry then -- back again: with their agent and credits, but none of what they carried
		squadOfTeam(player) -- (TeamService puts them on the team of `sideFor`)
		member = entry.member
		startOver(member)
		entry.away, entry.quit = nil, nil
		entry.counts = entry.counts or phase == "playing"
	else
		member = newMember(squadOfTeam(player), if isOvertime() then Config.Credits.Overtime else Config.Credits.Start)
		if not Roster.isBot(player) and phase ~= "ended" then
			log[player.UserId] = { member = member, counts = phase == "playing" }
		end
	end
	members[player] = member
	fielded[member.squad] = true
	if phase ~= "select" and not member.agent then
		lockIn(player, nil) -- too late to choose
	end
	if MatchService.onJoined and not Roster.isBot(player) then
		MatchService.onJoined(player)
	end
	MatchService:tellAll()
end

-- For BotService: a bot joining a match going on, in a player's place.
function MatchService.addMember(_self, who: any)
	join(who)
end

-- For BotService: a bot leaving, to make room for a player.
function MatchService.removeMember(self, who: any)
	members[who] = nil
	self:tellAll()
end

-- For RejoinService: everyone who has been in the match going on, by UserId (see Logged); nobody without one.
function MatchService.logged(_self): { [number]: Logged }
	return if phase == "select" or phase == "playing" then log else {}
end

-- Tells `onResult` how it went for everyone in the log. `won`: the squad that won it, or 0 for neither.
local function results(self, won: number)
	for userId, entry in log do
		local member = entry.member
		if entry.counts and self.onResult then
			self.onResult(userId, member.squad == won, scores[member.squad], scores[3 - member.squad], member.agent)
		end
	end
	table.clear(log)
end

-- For HistoryService: the server is closing in the middle of a match that everyone has left. All of them lose it.
function MatchService.abandon(self)
	if phase == "playing" then
		results(self, 0)
	end
end

-- Whether a match is being played (past agent select).
function MatchService.isPlaying(_self): boolean
	return phase == "playing" or phase == "select"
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

-- Puts their ability charges where AbilityService and the HUD read them.
local function charge(player: Player, member: Member)
	local agent = member.agent and Agents.All[member.agent]
	if agent then
		player:SetAttribute("AbilityQ", agent.Ability.Item)
		player:SetAttribute("AbilityE", agent.Expensive.Item)
		player:SetAttribute("ChargesQ", if member.ability then 1 else 0)
		player:SetAttribute("ChargesE", if member.expensive then 1 else 0)
	end
end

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
	for _, kept in member.extra do -- in place of whichever of those was in its slot
		local tool = LoadoutService:give(player, kept.gun)
		if tool then
			for _, slot in Attachments.Slots do
				if kept.attached[slot] then
					AttachmentService:attach(tool, kept.attached[slot])
				else
					AttachmentService:detach(tool, slot)
				end
			end
		end
	end
	if member.gadget then
		AbilityService:giveGadget(player, member.gadget)
	end
	local character = player.Character
	if character then
		character:SetAttribute("Shield", member.shield or 0)
	end
	charge(player, member)
end

-- Their tools, in hand or in the backpack.
local function toolsOf(player: Player): { Tool }
	local list = {}
	for _, place in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, tool in if place then place:GetChildren() else {} do
			if tool:IsA("Tool") then
				table.insert(list, tool)
			end
		end
	end
	return list
end

-- Their gadget that hasn't been thrown, and which one it is.
local function gadgetTool(player: Player): (Tool?, string?)
	for _, tool in toolsOf(player) do
		if not tool:GetAttribute("Thrown") then
			if tool:GetAttribute("Kind") then
				return tool, tool:GetAttribute("Kind")
			elseif CollectionService:HasTag(tool, "Grenade") then
				return tool, "Grenade"
			elseif CollectionService:HasTag(tool, "SmokeGrenade") then
				return tool, "Smoke"
			elseif CollectionService:HasTag(tool, "Gadget") then
				return tool, tool:GetAttribute("Kind")
			end
		end
	end
	return nil, nil
end

-- Whoever is alive at the end keeps whatever they still have. The dead lose their guns (back to the free one)
-- and armor, but keep the ability charges and the gadget they didn't use.
local function keepOrLose()
	for player, member in members do
		if not player:GetAttribute("Alive") then
			member.guns = { newGun(false) }
			table.clear(member.extra)
			member.gadget = if member.gadgetKept then member.gadget else nil
			member.gadgetFresh = false
			member.ability = member.ability == true and ((player:GetAttribute("ChargesQ") or 0) :: number) > 0
			member.expensive = member.expensive == true and ((player:GetAttribute("ChargesE") or 0) :: number) > 0
			member.abilityFresh, member.expensiveFresh = false, false
			member.armor, member.shield, member.armorFresh = nil, nil, false
			continue
		end
		local own = {}
		for index, entry in gunsOf(member) do
			if index > 1 and not toolFor(player, entry.Gun) then
				member.guns[index] = nil
			end
			if member.guns[index] then
				own[entry.Gun] = true
			end
		end
		table.clear(member.extra)
		for _, tool in toolsOf(player) do
			local name = tool:GetAttribute("GunType")
			if name and not own[name] then -- picked up, whoever's it was; a side switch clears them (startOver)
				local attached = {}
				for _, slot in Attachments.Slots do
					attached[slot] = tool:GetAttribute(Attachments.attribute(slot))
				end
				member.extra[GunConfig[name].Slot] = { gun = name, attached = attached }
			end
		end
		local _, gadget = gadgetTool(player)
		member.gadget = gadget
		member.ability = member.ability == true and ((player:GetAttribute("ChargesQ") or 0) :: number) > 0
		member.expensive = member.expensive == true and ((player:GetAttribute("ChargesE") or 0) :: number) > 0
		local character = player.Character
		local shield = (character and character:GetAttribute("Shield") or 0) :: number
		-- only what they bought is kept, not an ability's shield
		member.shield = if member.armor and shield > 0 then math.min(shield, Shop.armor(member.armor).Amount) else nil
		member.armor = if member.shield then member.armor else nil
	end
end

-- After InventoryService: a gun dropped is not theirs any more, so it can't be sold back.
local function inventoryChanged(player: Player)
	local member = members[player]
	if phase ~= "playing" or not member then
		return
	end
	for index, entry in gunsOf(member) do
		if index > 1 and member.guns[index] and not toolFor(player, entry.Gun) then
			member.guns[index] = nil
		end
	end
	local carried, which = gadgetTool(player)
	if member.gadget and not carried then
		member.gadget, member.gadgetFresh = nil, false
	elseif carried and not member.gadget then
		member.gadget = which -- put down, and picked up again
	end
	MatchService:tellAll()
end

-- Why they can't buy now, or nil if they can.
local function cantBuy(player: Player, selling: boolean?): string?
	if roundOver or workspace:GetServerTimeNow() >= buyEnds then
		return if selling then "YOU CAN ONLY SELL DURING THE BUY PHASE" else "YOU CAN ONLY BUY DURING THE BUY PHASE"
	end
	if not player:GetAttribute("Alive") then
		return "YOU CAN'T BUY WHILE DEAD"
	end
	return nil
end

-- Gives back `amount` for something bought this round: to whoever paid for it (a teammate, for a gun bought
-- on request), or to its owner if that was them or the teammate has left. All of it, even over the most.
local function payBack(payer: Player?, owner: Player, amount: number)
	local member = (payer and members[payer]) or members[owner]
	if member then
		member.credits += amount
	end
end

-- Their guns (not the free one) that a new gun in `slot` would replace, and what those are worth now: `back`,
-- to them, for what they bought this round (with its attachments), and `owed` to teammates who bought one for
-- them this round.
local function inSlot(player: Player, member: Member, slot: string): ({ number }, number, { { any } })
	local replaced, back, owed = {}, 0, {}
	for other, otherEntry in gunsOf(member) do
		local owned = other > 1 and member.guns[other]
		if owned and GunConfig[otherEntry.Gun].Slot == slot then
			table.insert(replaced, other)
			if owned.fresh then
				if owned.payer and owned.payer ~= player then
					table.insert(owed, { owned.payer, otherEntry.Price })
				else
					back += otherEntry.Price
				end
				for key in owned.parts do
					back += Shop.attachment(key).Price
				end
			end
		end
	end
	return replaced, back, owed
end

-- Puts gun `index` of their agent's in their hands, in place of `replaced` (from inSlot); `payer` bought it for them.
local function putGun(player: Player, member: Member, index: number, replaced: { number }, owed: { { any } }, payer: Player?)
	for _, debt in owed do
		payBack(debt[1], player, debt[2])
	end
	local entry = gunsOf(member)[index]
	local slot = GunConfig[entry.Gun].Slot
	for _, other in replaced do
		member.guns[other] = nil
	end
	local kept = member.extra[slot]
	member.extra[slot] = nil
	if kept then -- a gun kept from an earlier round is left on the ground, not lost
		local old = toolFor(player, kept.gun)
		if old then
			InventoryService:dropTool(player, old)
		end
	end
	local gun = newGun(true)
	gun.payer = payer
	member.guns[index] = gun
	if member.request == index then
		member.request = nil
	end
	local tool = LoadoutService:give(player, entry.Gun)
	if tool then
		fit(tool, entry.Gun, gun)
	end
end

-- Buys `item` for them, or with `selling` sells it back. `item` is "gun:2" (the second of their agent's guns),
-- "attachment:2:Holo" (an attachment for it, by Shop key), "gadget", "ability", "expensive" or "armor:light".
-- A main weapon takes the place of another, as a sidearm does. Only what was bought this round can be sold,
-- for all it cost. An attachment bought for a slot that has one already takes its place;
-- the old one is sold back if it was bought this round, and gone if not.
local function trade(self, player: Player, item: any, selling: boolean)
	local member = members[player]
	if phase ~= "playing" or not member or not member.agent or typeof(item) ~= "string" then
		return
	end
	local function refuse(text: string)
		self.networker:fire(player, "refused", text)
	end
	local why = cantBuy(player, selling)
	if why then
		return refuse(why)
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
			payBack(gun.payer, player, entry.Price) -- to the teammate who bought it, if one did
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
			-- it takes the place of the one in its slot, which is sold back if it was bought this round
			local replaced, back, owed = inSlot(player, member, GunConfig[entry.Gun].Slot)
			if not pay(entry.Price, back) then
				return
			end
			putGun(player, member, index :: number, replaced, owed, nil)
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
	elseif kind == "gadget" then
		local thing = agent.Gadget
		if selling then
			local tool = gadgetTool(player)
			if not member.gadget then
				return
			elseif not member.gadgetFresh then
				return refuse(OLD)
			elseif not tool then
				return refuse("IT HAS BEEN USED")
			end
			tool:Destroy()
			refund(thing.Price)
			member.gadget, member.gadgetFresh = nil, false
		else
			if gadgetTool(player) then
				return refuse("YOUR GADGET SLOT IS FULL")
			end
			if not pay(thing.Price) then
				return
			end
			member.gadget, member.gadgetFresh = thing.Item, true
			AbilityService:giveGadget(player, thing.Item)
		end
	elseif kind == "ability" or kind == "expensive" then
		local thing, key = agent.Ability, "Q"
		if kind == "expensive" then
			thing, key = agent.Expensive, "E"
		end
		local has = ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0
		local record = member :: any -- kind is the field's name
		local fresh = record[kind .. "Fresh"]
		if thing.Taken then
			return -- nothing to buy: it is taken off the dead (Graverobber)
		end
		if selling then
			if not record[kind] then
				return
			elseif not fresh then
				return refuse(OLD)
			elseif not has then
				return refuse("IT HAS BEEN USED")
			end
			refund(thing.Price)
			record[kind], record[kind .. "Fresh"] = false, false
		else
			if has then
				return refuse("YOU ALREADY HAVE IT")
			end
			if not pay(thing.Price) then
				return
			end
			record[kind], record[kind .. "Fresh"] = true, true
		end
		player:SetAttribute("Charges" .. key, if record[kind] then 1 else 0) -- (not the other's: it may be placed already)
	elseif kind == "armor" and typeof(a) == "string" then
		local offer = Shop.armor(a)
		local character = player.Character
		if not offer or not character then
			return
		end
		local left = (character:GetAttribute("Shield") or 0) :: number
		local old = member.armor and Shop.armor(member.armor)
		-- the old one comes back in full only if it was bought now and hasn't taken a hit
		local whole = old ~= nil and member.armorFresh == true and left >= old.Amount
		if selling then
			if member.armor ~= a then
				return
			elseif not whole then
				return refuse(OLD)
			end
			refund(offer.Price)
			member.armor, member.shield, member.armorFresh = nil, nil, false
		else
			if member.armor == a and left >= offer.Amount then
				return refuse("YOU ALREADY HAVE IT")
			end
			if not pay(offer.Price, if whole then old.Price else 0) then
				return
			end
			member.armor, member.shield, member.armorFresh = a, offer.Amount, true
		end
		character:SetAttribute("Shield", member.shield or 0)
	else
		return
	end
	self:tellAll()
end

-- Called by the Shop screen: clicking something not bought yet.
function MatchService.buy(self, player: Player, item: any)
	trade(self, player, item, false)
end

-- Called by the Shop screen: right clicking something bought this round.
function MatchService.sell(self, player: Player, item: any)
	trade(self, player, item, true)
end

-- `payer` (a player or a bot) buys `other` the gun they have asked for. Returns why not, if it can't be.
local function giveGun(self, payer: any, other: Player): string?
	local buyer, member = members[payer], members[other]
	local index = member.request
	local entry = index and gunsOf(member)[index]
	if not index or not entry or member.guns[index] then
		return "THEY DON'T NEED IT ANY MORE"
	end
	local why = cantBuy(payer)
	if why then
		return why
	end
	if not other:GetAttribute("Alive") then
		return "THEY CAN'T TAKE IT NOW"
	end
	if buyer.credits < entry.Price then
		return "NOT ENOUGH CREDITS"
	end
	buyer.credits -= entry.Price
	local replaced, back, owed = inSlot(other, member, GunConfig[entry.Gun].Slot)
	member.credits += back -- what they had bought for that slot this round goes back to them
	putGun(other, member, index, replaced, owed, payer)
	self.networker:fire(other, "refused", `{string.upper(payer.DisplayName)} BOUGHT YOU THE {string.upper(entry.Gun)}`)
	self:tellAll()
	return nil
end

-- A moment after `player` asks for a gun, the richest bot on their team buys it for them, if it has the credits.
local function askBots(self, player: Player, index: number)
	task.wait(BOT_GIFT_DELAY)
	local member = members[player]
	if not member or member.request ~= index or cantBuy(player) then
		return -- taken back, or someone else bought it
	end
	local richest, most = nil, -1
	for _, bot in Roster.bots() do
		local theirs = members[bot]
		if theirs and theirs.squad == member.squad and theirs.credits > most and not cantBuy(bot) then
			richest, most = bot, theirs.credits
		end
	end
	if richest and giveGun(self, richest, player) then
		self.networker:fire(player, "refused", "NO BOT ON YOUR TEAM CAN AFFORD IT")
	end
end

-- Called by the Shop screen: right clicking a gun they don't have asks their team to buy it for them (gun
-- `index` of their agent's). Asking again takes it back.
function MatchService.request(self, player: Player, index: any)
	local member = members[player]
	if phase ~= "playing" or not member or not member.agent or type(index) ~= "number" then
		return
	end
	local entry = gunsOf(member)[index]
	if not entry or not entry.Price then
		return
	end
	if member.request == index then
		member.request = nil
	elseif member.guns[index] then
		return self.networker:fire(player, "refused", "YOU ALREADY HAVE IT")
	else
		local why = cantBuy(player)
		if why then
			return self.networker:fire(player, "refused", why)
		end
		member.request = index
		task.spawn(askBots, self, player, index)
	end
	self:tellAll()
end

-- Called by the Shop screen: buying the gun a teammate (by UserId) has asked for. They get it; we pay.
function MatchService.gift(self, player: Player, userId: any)
	local buyer = members[player]
	local other = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	local member = other and members[other]
	if phase ~= "playing" or not buyer or not other or other == player or not member or member.squad ~= buyer.squad then
		return
	end
	local why = giveGun(self, player, other)
	if why then
		self.networker:fire(player, "refused", why)
	end
end

-- Called by BotService in each buy phase: spends a bot's credits as a sensible player would, going by what the
-- whole team can afford, so the team buys together and saves together:
--   pistol round (the first of each half): a light shield and an ability
--   full buy (they can afford their best main weapon and a heavy shield, or kept a gun): all of it, then abilities
--   force buy (the team can full buy but they can't, or the round can't be given up): the best gun they can
--   eco (the team is short): nothing, unless a cheap ability still leaves a full buy for next round
-- Returns which of those it was.
function MatchService.botBuy(self, bot: any): string?
	local member = members[bot]
	if phase ~= "playing" or not member or not member.agent or cantBuy(bot) then
		return nil
	end
	local agent = Agents.All[member.agent]
	local function buy(item: string)
		trade(self, bot, item, false)
	end
	local total, count = 0, 0
	for _, other in members do
		if other.squad == member.squad then
			total += other.credits
			count += 1
		end
	end
	local teamAverage = if count > 0 then total / count else member.credits
	local hasMain = member.extra.Main ~= nil
	local mains = {} -- the main weapons on sale, dearest first
	for index, entry in agent.Guns do
		local slot = GunConfig[entry.Gun].Slot
		if index > 1 and member.guns[index] and slot == "Main" then
			hasMain = true
		end
		if entry.Price and slot == "Main" then
			table.insert(mains, { index = index, price = entry.Price })
		end
	end
	table.sort(mains, function(a, b)
		return a.price > b.price
	end)
	local light, heavy = Shop.armor("light"), Shop.armor("heavy")
	local fullCost = (if hasMain or not mains[1] then 0 else mains[1].price) + heavy.Price
	local played = #history
	local last = Config.RoundsToWin - 1
	local pistolRound = played == 0 or played == Config.HalfTime
	local mustWin = played + 1 == Config.HalfTime or scores[1] >= last or scores[2] >= last
	local mode
	if pistolRound then
		mode = "pistol"
	elseif hasMain or member.credits >= fullCost then
		mode = "full"
	elseif teamAverage >= fullCost or mustWin then
		mode = "force"
	else
		mode = "eco"
	end
	-- the dearest main weapon costing at most `spend`
	local function gun(spend: number): boolean
		for _, offer in mains do
			if offer.price <= spend then
				buy("gun:" .. offer.index)
				return true
			end
		end
		return false
	end
	local function abilities()
		for _, kind in { "ability", "expensive" } do
			local thing = if kind == "ability" then agent.Ability else agent.Expensive
			if member.credits >= thing.Price and not thing.Taken then
				buy(kind)
			end
		end
	end
	if mode == "pistol" then
		if member.credits >= light.Price then
			buy("armor:light")
		end
		abilities()
	elseif mode == "full" then
		if not hasMain then
			gun(member.credits - heavy.Price)
		end
		if member.credits >= heavy.Price then
			buy("armor:heavy")
		elseif member.credits >= light.Price then
			buy("armor:light")
		end
		abilities()
		if agent.Gadget and member.credits >= agent.Gadget.Price then
			buy("gadget")
		end
	elseif mode == "force" then
		if not gun(member.credits - light.Price) then
			gun(member.credits)
		end
		if member.credits >= light.Price then
			buy("armor:light")
		end
		abilities()
	else
		local nextRound = member.credits + Config.Credits.Loss[math.min(losses[member.squad] + 1, #Config.Credits.Loss)]
		if nextRound - agent.Ability.Price >= fullCost and not agent.Ability.Taken then
			buy("ability")
		end
	end
	return mode
end

-- For BotService: the squad a bot plays for, and whether it is attacking.
function MatchService.sideOf(_self, who: any): string?
	local member = members[who]
	return member and sideName(member.squad)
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
		member.gadgetFresh, member.abilityFresh, member.expensiveFresh, member.armorFresh = false, false, false, false
		member.request = nil
		member.gadgetKept = nil
		member.earned = { kill = 0, plant = 0 }
	end
	if MatchService.onRoundStarted then
		MatchService.onRoundStarted()
	end
	MatchService:tellAll()
	task.spawn(function() -- the bomb going down pays every attacker
		while phase == "playing" and not BombService:isOver() do
			if not planted and BombService:isPlanted() then
				planted = true
				for _, member in members do
					if member.squad == attacking then
						local had = member.credits
						addCredits(member, Config.Credits.Plant)
						member.earned.plant += member.credits - had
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
	local pay = Config.Credits
	for player, member in members do
		-- a survivor who could have saved the round gets less than a loss pays
		local mySide = sideName(member.squad)
		local alive = player:GetAttribute("Alive") == true
		local saved = (mySide == "Attackers" and how == "timeUp" and not planted) or (mySide == "Defenders" and how == "exploded")
		local result, amount
		if member.squad == won then
			result, amount = "WIN", pay.Win
		elseif alive and saved then
			result, amount = "SURVIVED", pay.Survivor
		else
			result, amount = "LOSS", pay.Loss[math.min(losses[member.squad] + 1, #pay.Loss)]
		end
		local kept = math.max(member.credits - member.earned.kill - member.earned.plant, 0)
		local before = member.credits
		addCredits(member, amount)
		-- what they see: "SAVED 0 · LOSS +800 · PLANT +125 · NEXT ROUND 925"
		member.receipt = {
			id = #history,
			saved = kept,
			result = result,
			amount = amount,
			plant = member.earned.plant,
			kills = member.earned.kill,
			next = member.credits,
			gained = member.credits - before,
			capped = before + amount > pay.Max,
		}
	end
	losses[won] = 0
	losses[3 - won] += 1
	keepOrLose()
	if MatchService.onRoundEnded then
		MatchService.onRoundEnded()
	end
	MatchService:tellAll()
end

local function onKilled(victim: Player?, killer: Player?)
	local a, b = victim and members[victim], killer and members[killer]
	if phase ~= "playing" then
		return
	end
	if a and victim then
		local tool, which = gadgetTool(victim) -- an unused gadget is kept for next round (it may have been picked up again)
		a.gadgetKept = tool ~= nil
		a.gadget = if tool then which else a.gadget
	end
	if a and b and a.squad ~= b.squad then
		local had = b.credits
		addCredits(b, Config.Credits.Kill)
		b.earned.kill += b.credits - had
		MatchService:tellAll()
	end
end

local function swapSides()
	attacking = 3 - attacking
	placeTeams()
end

-- A team that had players and has none left; then the other one wins. (Alone, you can still play rounds.) Someone who has
-- only just lost their connection still counts.
local function emptySquad(): number?
	local counts = { 0, 0 }
	for player, member in members do
		if player.Parent then
			counts[member.squad] += 1
		end
	end
	for _, entry in log do
		if entry.away and not entry.quit and os.clock() - entry.away < Config.RejoinGrace then
			counts[entry.member.squad] += 1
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
	TeamService:gather()
	if self.beforePlay then
		self.beforePlay()
	end
	-- teams as they are now become the squads (parties were put together before the bots came: gather, above)
	TeamService:balance()
	attacking = 1
	scores = { 0, 0 }
	losses = { 0, 0 }
	table.clear(history)
	winner = 0
	table.clear(members)
	table.clear(log)
	for _, player in Roster.all() do
		if player:GetAttribute("InTutorial") then
			player.Team = nil
			continue
		end
		members[player] = newMember(squadOfTeam(player), Config.Credits.Start)
		if not Roster.isBot(player) then
			log[player.UserId] = { member = members[player], counts = false }
		end
		for _, name in { "Kills", "Deaths", "Assists" } do -- counted by ReplayService, for the leaderboard
			player:SetAttribute(name, 0)
		end
	end
	fielded = { false, false }
	for _, member in members do
		fielded[member.squad] = true
	end
	placeTeams()

	phase = "select"
	selectEnds = workspace:GetServerTimeNow() + Config.SelectTime
	-- bots pick last, once every real player has, from what their team hasn't got
	local botsPicked = false
	local function pickBots()
		if botsPicked then
			return
		end
		botsPicked = true
		for player, member in members do
			if Roster.isBot(player) and not member.agent then
				local free = {}
				for _, id in Agents.Order do
					if not taken(member.squad, id, player) then
						table.insert(free, id)
					end
				end
				lockIn(player, if #free > 0 then free[math.random(#free)] else nil)
			end
		end
		self:tellAll()
	end
	self:tellAll()
	local hurried = false
	while workspace:GetServerTimeNow() < selectEnds do
		local pending = false
		for player, member in members do
			pending = pending or (not Roster.isBot(player) and member.agent == nil)
		end
		if not pending then
			pickBots()
		end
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
		if not member.agent and not Roster.isBot(player) then
			lockIn(player, member.hover)
		end
	end
	pickBots()

	phase = "playing"
	for _, entry in log do
		entry.counts = entry.away == nil -- whoever left in agent select has no result, unless they come back
	end
	if self.onPlaying then
		self.onPlaying()
	end
	local counted = 0
	while true do
		if isOvertime() then
			for _, member in members do
				member.credits = Config.Credits.Overtime
				if member.receipt then
					member.receipt.next, member.receipt.reset = member.credits, "OVERTIME"
				end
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
					if member.receipt then
						member.receipt.next, member.receipt.reset = member.credits, "SIDE SWITCH"
					end
				end
			elseif isOvertime() then
				swapSides()
				for _, member in members do -- every gun is reset on a side switch
					member.guns = { newGun(false) }
					member.extra = {}
				end
			end
		end
	end

	phase = "ended"
	results(self, winner)
	if self.onOver then
		self.onOver()
	end
	self:tellAll()
	task.wait(Config.EndTime)
	for _, player in Roster.all() do
		if player.Character then
			player.Character:Destroy()
		end
		player:SetAttribute("Alive", nil)
	end
	BombService:clear()
	table.clear(members)
	if self.afterPlay then
		self.afterPlay()
	end
	phase = "lobby"
	lobbySince = os.clock()
	self:tellAll()
end

-- Whether they have loaded in: their game has loaded (and any ad before it has ended), and so have their assets.
local function hasLoaded(player: Player): boolean
	local ok, presence = pcall(function()
		return (player :: any).Presence
	end)
	return loaded[player] == true and not (ok and presence ~= Enum.PlayerPresence.Connected)
end

-- Whether everyone in the server has. False with nobody here.
local function everyoneLoaded(): boolean
	local players = Players:GetPlayers()
	for _, player in players do
		if not hasLoaded(player) then
			return false
		end
	end
	return #players > 0
end

-- Whether someone still hasn't, MatchConfig.LoadTime after they joined (or after the lobby began). Never in Studio,
-- which can't teleport anyone.
local function someoneStuck(): boolean
	if RunService:IsStudio() then
		return false
	end
	for _, player in Players:GetPlayers() do
		if not hasLoaded(player) and os.clock() - math.max(joinedAt[player] or 0, lobbySince) >= Config.LoadTime then
			return true
		end
	end
	return false
end

-- Someone didn't load in: everyone goes back to the menu.
local function sendBack(self)
	returning = true
	self:tellAll()
	task.wait(NOTICE)
	LobbyService:send(Players:GetPlayers())
	task.wait(RETRY)
	returning = false
	lobbySince = os.clock()
	self:tellAll()
end

-- Called by MatchController when someone types the start word in chat, and by the lobby once everyone is in.
function MatchService.start(self, _player: Player?)
	if phase ~= "lobby" or returning or workspace:GetAttribute("TutorialOnly") or workspace:GetAttribute("Restarting") then
		return
	end
	phase = "select" -- right away, so a second "start" does nothing
	playThread = task.spawn(self.play, self)
end

-- Calls off the match being played: no result, no bots, back to the lobby. For when everyone here is in the tutorial.
function MatchService.halt(self)
	if phase == "lobby" then
		return
	end
	if playThread and coroutine.status(playThread) ~= "dead" then
		task.cancel(playThread)
	end
	playThread = nil
	RoundService:stop()
	for _, player in Roster.all() do
		if not player:GetAttribute("InTutorial") then
			if player.Character then
				player.Character:Destroy()
			end
			player:SetAttribute("Alive", nil)
		end
	end
	table.clear(members)
	table.clear(log) -- nobody wins or loses it
	if self.afterPlay then
		self.afterPlay()
	end
	phase = "lobby"
	lobbySince = os.clock()
	self:tellAll()
end

function MatchService.init(self)
	if not FLAGS.MATCHES_ENABLED or not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker = Networker.server.new("MatchService", self, { self.ready, self.start, self.hover, self.lock, self.buy, self.sell, self.request, self.gift })
	LoadoutService.kit = equip
	RoundService.onStart = roundStarted
	RoundService.onEnd = roundEnded
	InventoryService.onChanged = inventoryChanged
	KillFeedService:onKilled(onKilled)
	TeamService.sideFor = function(player: Player): string?
		local entry = MatchService:logged()[player.UserId]
		return entry and sideName(entry.member.squad)
	end
	Players.PlayerAdded:Connect(function(player)
		lastJoined = os.clock()
		joinedAt[player] = lastJoined
		join(player)
		self:tellAll() -- the lobby's count
	end)
	-- the lobby starts the match by itself once everyone has loaded in, or gives up on it
	task.spawn(function()
		while true do
			task.wait(0.5)
			if phase ~= "lobby" then
				continue
			elseif everyoneLoaded() then
				if os.clock() - lastJoined >= SETTLE then
					self:start(nil)
				end
			elseif someoneStuck() then
				sendBack(self)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		loaded[player], joinedAt[player] = nil, nil
		local member = members[player]
		local wasIn = member ~= nil
		local entry = log[player.UserId]
		if member and entry then
			entry.away, entry.quit = os.clock(), LobbyService:isLeaving(player)
		end
		members[player] = nil
		if wasIn and self.onLeft then
			self.onLeft(player, player.Team)
		end
		task.defer(self.tellAll, self)
	end)
end

return MatchService
