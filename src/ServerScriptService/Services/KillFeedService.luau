-- Tells everyone who killed whom, and with what, for the feed on their screens (Interface/Game/KillFeed), and which of
-- the killer's kills this round it was (MultiKill).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local Networker = require(ReplicatedStorage.Packages.Networker)
local Roster = require(script.Parent.Parent.Modules.Roster)

local KillFeedService = {}

local listeners: { (any, any, Model, any) -> () } = {}
local kills: { [any]: number } = {} -- enemies killed this round; without rounds, in this life (bots too, which are tables: not byInstance)

local TEST_REST = 10 -- seconds without one after which dummies are counted from none again
local lastDummy: { [any]: number } = {} -- when each last killed one

-- Counts it for the killer. Nil if it wasn't an enemy of theirs.
local function count(victim: any, killer: any): number?
	if not victim and killer and FLAGS.testing() then -- a dummy, in Studio's test mode: to see what kills look like
		local now = os.clock()
		kills[killer] = (if now - (lastDummy[killer] or 0) < TEST_REST then kills[killer] or 0 else 0) + 1
		lastDummy[killer] = now
		return kills[killer]
	end
	if victim and not FLAGS.TEAMS_ENABLED then
		kills[victim] = nil
	end
	if not victim or not killer or victim == killer or (killer.Team ~= nil and killer.Team == victim.Team) then
		return nil
	end
	kills[killer] = (kills[killer] or 0) + 1
	return kills[killer]
end

-- Everyone starts from none again (RoundService).
function KillFeedService.newRound(_self)
	table.clear(kills)
end

export type Kill = { killer: Player, weapon: string, head: boolean? }

-- `kill` is nil when nobody did it, such as a fall or a reset.
function KillFeedService.report(self, character: Model, kill: Kill?)
	local victim = Roster.fromCharacter(character)
	local killer = kill and kill.killer
	self.networker:fireAll("killed", {
		victim = if victim then victim.DisplayName else character.Name, -- a dummy
		victimId = if victim and not Roster.isBot(victim) then victim.UserId else nil,
		killer = killer and killer.DisplayName,
		killerId = if killer and not Roster.isBot(killer) then killer.UserId else nil,
		by = killer and killer.UserId, -- a bot's too
		team = if killer and killer.Team then killer.Team.Name else nil,
		weapon = kill and kill.weapon,
		head = kill ~= nil and kill.head == true,
		streak = count(victim, killer),
	})
	for _, listener in listeners do
		task.spawn(listener, victim, killer, character, kill)
	end
end

-- Calls `listener(victim, killer, body, kill)` for every death. The victim is nil for a dummy, the killer when nobody did it.
function KillFeedService.onKilled(_self, listener: (any, any, Model, any) -> ())
	table.insert(listeners, listener)
end

function KillFeedService.init(self)
	self.networker = Networker.server.new("KillFeedService", self, {})
	Players.PlayerRemoving:Connect(function(player)
		kills[player] = nil
		lastDummy[player] = nil
	end)
end

return KillFeedService
