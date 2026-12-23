-- Tells a player who has just died how it happened: who killed them and with what, and the damage and hits between them
-- and every enemy in that life. Interface/Game/CombatReport shows it. The counting is DamageService's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local DamageService = require(script.Parent.DamageService)
local KillFeedService = require(script.Parent.KillFeedService)
local Roster = require(script.Parent.Parent.Modules.Roster)

type Tally = DamageService.Tally

local NONE: Tally = { damage = 0, head = 0, body = 0, legs = 0 }

local CombatReportService = {}

local function rounded(tally: Tally?): Tally
	local copy = table.clone(tally or NONE)
	copy.damage = math.round(copy.damage)
	return copy
end

-- A player, a bot, or a dummy (its model).
local function named(who: any): (string, string?)
	if typeof(who) == "Instance" and who:IsA("Model") then
		return who.Name, nil
	end
	return who.DisplayName or "?", who:GetAttribute("Agent")
end

local function reportOf(victim: Player, killer: any, body: Model, kill: any)
	local received, given, last = DamageService:tallies(body)
	local enemies = {}
	local seen = { [victim :: any] = true } -- their own grenade is not an enemy
	local function add(who: any)
		if not who or seen[who] then
			return
		end
		seen[who] = true
		local name, agent = named(who)
		table.insert(enemies, {
			name = name,
			agent = agent,
			killer = who == killer,
			received = rounded(received[who]),
			dealt = rounded(given[who]),
		})
	end
	add(killer) -- first
	for _, tallies in { received, given } do
		for who in tallies do
			add(who)
		end
	end
	table.sort(enemies, function(a, b)
		if a.killer ~= b.killer then
			return a.killer
		elseif a.received.damage ~= b.received.damage then
			return a.received.damage > b.received.damage
		end
		return a.dealt.damage > b.dealt.damage
	end)

	-- with nobody to blame, what hurt them last only counts if it was nobody's either (a fall)
	local final = if last and last.by == killer then last else nil
	local how = final and final.how
	local own = killer == victim
	local name, agent
	if killer and not own then
		name, agent = named(killer)
	end
	return {
		name = name, -- nil when no one else did it
		agent = agent,
		weapon = if kill then kill.weapon elseif how then how.weapon else nil,
		gun = how and how.gun,
		source = how and how.source,
		head = kill ~= nil and kill.head == true,
		legs = how ~= nil and (how.body or 0) == 0 and (how.legs or 0) > 0,
		lethal = final and math.round(final.amount),
		enemies = enemies,
	}
end

function CombatReportService.init(self)
	self.networker = Networker.server.new("CombatReportService", self, {})
	KillFeedService:onKilled(function(victim: any, killer: any, body: Model, kill: any)
		if not victim or Roster.isBot(victim) then
			return
		end
		local report = reportOf(victim, killer, body, kill)
		if report.name or #report.enemies > 0 then -- not for a reset or a fall with no fight before it
			self.networker:fire(victim, "show", report)
		end
	end)
end

return CombatReportService
