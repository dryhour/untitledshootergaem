-- Pings: a player points at somewhere and their teammates see and hear it. The client works out where
-- the camera is looking; the server only checks it is plausible and not spammed, and passes it on.
-- With no teams (1v1s, practice) there are no teammates to ping for, so it is off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("PingConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local TeamService = require(script.Parent.TeamService)

local SLACK = 50 -- studs the camera may be from the character's root

type Record = { count: number, last: number, lockedUntil: number }
local records: { [Player]: Record } = {}

local PingService = {
	networker = nil :: any,
	onPing = nil :: ((Player, Vector3) -> ())?, -- set by BotService: bots do what a teammate points out
	watching = nil :: ((Player) -> ())?, -- set by TutorialService: they pinged
}

local function finite(position: Vector3): boolean
	return position.X == position.X
		and position.Y == position.Y
		and position.Z == position.Z
		and position.Magnitude < 1e6
end

-- Called by PingController: they pinged at `position`.
function PingService.ping(self, player: Player, position: Vector3)
	if not (FLAGS.TEAMS_ENABLED or FLAGS.MODE == "tutorial") or typeof(position) ~= "Vector3" or not finite(position) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return
	end
	if (position - root.Position).Magnitude > Config.Range + SLACK then
		return
	end

	local now = os.clock()
	local record = records[player]
	if not record then
		record = { count = 0, last = 0, lockedUntil = 0 }
		records[player] = record
	end
	if now < record.lockedUntil then
		return
	end
	if now - record.last > Config.ResetAfter then
		record.count = 0
	end
	record.count += 1
	record.last = now
	if record.count >= Config.MaxPings then
		record.count = 0
		record.lockedUntil = now + Config.Lockout
	end

	for _, other in Players:GetPlayers() do
		if TeamService:areTeammates(player, other) then
			self.networker:fire(other, "pinged", position)
		end
	end
	if self.onPing then
		self.onPing(player, position)
	end
	if self.watching then
		self.watching(player)
	end
end

-- An ability of `player` found something at `position` (GhostAbility): pinged for them and their side.
function PingService.mark(self, player: Player, position: Vector3)
	for _, other in Players:GetPlayers() do
		if other == player or TeamService:areTeammates(player, other) then
			self.networker:fire(other, "pinged", position)
		end
	end
end

function PingService.init(self)
	self.networker = Networker.server.new("PingService", self, {
		self.ping,
	})
	Players.PlayerRemoving:Connect(function(player)
		records[player] = nil
	end)
end

return PingService
