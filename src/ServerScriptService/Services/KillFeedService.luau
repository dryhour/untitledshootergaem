-- Tells everyone who killed whom, and with what, for the feed on their screens (KillFeedController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Roster = require(script.Parent.Parent.Modules.Roster)

local KillFeedService = {}

local listeners: { (any, any, Model) -> () } = {}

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
		weapon = kill and kill.weapon,
		head = kill ~= nil and kill.head == true,
	})
	for _, listener in listeners do
		task.spawn(listener, victim, killer, character)
	end
end

-- Calls `listener(victim, killer, body)` for every death. The victim is nil for a dummy, the killer when nobody did it.
function KillFeedService.onKilled(_self, listener: (any, any, Model) -> ())
	table.insert(listeners, listener)
end

function KillFeedService.init(self)
	self.networker = Networker.server.new("KillFeedService", self, {})
end

return KillFeedService
