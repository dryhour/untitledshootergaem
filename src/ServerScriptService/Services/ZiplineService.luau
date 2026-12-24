-- The server's side of the ziplines. The rider is moved on their own computer, like all their movement
-- (ZiplineController); this checks that they may (Shared/ZiplineRules), lets SelfService accept the speed for only as
-- long as the ride lasts, and says so on their body, which every screen draws them by.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage.Shared
local CharacterPose = require(Shared.CharacterPose)
local Rules = require(Shared.ZiplineRules)

local SelfService = require(script.Parent.SelfService)

local AGAIN = 0.4 -- seconds between rides

type Ride = { character: Model, humanoid: Humanoid, root: BasePart, ends: number }

local ZiplineService = {}

local rides: { [Player]: Ride } = {}
local last: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function stop(player: Player)
	local ride = rides[player]
	if not ride then
		return
	end
	rides[player] = nil
	SelfService:boost(player, Rules.Speed, 0.5)
	ride.root:SetAttribute("NoFallUntil", now() + Rules.SoftLanding)
	ride.character:SetAttribute(Rules.Attribute, nil)
	CharacterPose.reach(ride.character, nil)
end

-- From the rider: they have taken hold of the cable called `name`.
function ZiplineService.ride(self, player: Player, name: any)
	local cable = Rules.named(name)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if
		not cable
		or not character
		or not humanoid
		or not root
		or rides[player]
		or humanoid.Health <= 0
		or now() - (last[player] or 0) < AGAIN
		or not Rules.allowed(player)
		or root:GetAttribute("Busy")
		or root:GetAttribute("Frozen")
		or character:GetAttribute("Phased")
		or (Rules.hanging(cable, 0) - root.Position).Magnitude > Rules.Reach + Rules.Slack
	then
		self.networker:fire(player, "refused")
		return
	end
	last[player] = now()
	local seconds = Rules.seconds(cable)
	rides[player] = { character = character, humanoid = humanoid, root = root, ends = now() + seconds }
	SelfService:boost(player, Rules.Speed, seconds)
	root:SetAttribute("NoFallUntil", now() + seconds + Rules.SoftLanding)
	character:SetAttribute(Rules.Attribute, cable.name)
	CharacterPose.reach(character, (cable.from + cable.to) / 2 + Vector3.yAxis * 2000) -- straight up, wherever along it they are
end

-- From the rider: they have let go, or are there.
function ZiplineService.leave(_self, player: Player)
	stop(player)
end

function ZiplineService.init(self)
	self.networker = Networker.server.new("ZiplineService", self, { self.ride, self.leave })
	Players.PlayerRemoving:Connect(function(player)
		rides[player], last[player] = nil, nil
	end)
	RunService.Heartbeat:Connect(function()
		for player, ride in table.clone(rides) do
			if
				player.Character ~= ride.character
				or ride.humanoid.Health <= 0
				or now() > ride.ends
				or ride.root:GetAttribute("Busy")
				or ride.character:GetAttribute("Phased")
			then
				stop(player)
			end
		end
	end)
end

return ZiplineService
