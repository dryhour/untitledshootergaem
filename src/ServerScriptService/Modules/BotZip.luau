-- Bots on the ziplines (Shared/ZiplineRules): whether one is the quicker way to where a bot is going, and the ride, which
-- is moved here as a player's is on their own computer (ZiplineController). BotService walks them to the cable. The Zip
-- attribute on the body does the rest: every screen draws the trolley over it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterPose = require(Shared.CharacterPose)
local CurrentMap = require(Shared.CurrentMap)
local MovementConfig = require(Shared.MovementConfig)
local Rules = require(Shared.ZiplineRules)

local BotMover = require(script.Parent.BotMover)
local BotSpots = require(script.Parent.BotSpots)

local SETTLE = 1.5 -- seconds a ride loses to getting on, slowing down and landing
local APART = 0.7 -- seconds between two on the same cable, so they don't hang in each other
local NEAR = 4 -- studs from under the start, along the ground, that it takes hold from
local TAKE_UP = 0.25 -- seconds to be pulled up under the cable

export type Plan = { cable: Rules.Cable, goal: Vector3, toStart: { any }, fromEnd: { any } }
type Ride = { root: BasePart, humanoid: Humanoid, cable: Rules.Cable, along: number, since: number, off: Vector3 }

local BotZip = {}

local rides: { [Model]: Ride } = {}
local taken: { [string]: number } = {} -- os.clock() each cable was last taken by one

-- The floor under a point of the cable.
local function floorUnder(point: Vector3): Vector3?
	local map = CurrentMap.get()
	local floor = map and map:FindFirstChild("Floor")
	if not floor then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local hit = workspace:Raycast(point, Vector3.yAxis * -Rules.Drop, params)
	return hit and hit.Position
end

local function length(way: { any }): number
	local total = 0
	for i = 2, #way do
		total += (way[i].Position - way[i - 1].Position).Magnitude
	end
	return total
end

-- The way from `from` to `goal` with a ride in it, if that takes less than `worth` times as long as `walk` (nil: it can't
-- be walked). Yields.
function BotZip.plan(paths: any, from: Vector3, goal: Vector3, walk: { any }?, worth: number): Plan?
	local speed = MovementConfig.RunSpeed
	local most = if walk then length(walk) / speed * worth else math.huge
	local best: Plan? = nil
	for _, cable in Rules.all() do
		local start, finish = floorUnder(cable.from), floorUnder(cable.to)
		if not start or not finish then
			continue
		end
		local ride = Rules.length(cable) / Rules.Speed + SETTLE
		-- straight there and straight on is the least it could take: most of the time that is already too long
		if ride + ((from - start).Magnitude + (finish - goal).Magnitude) / speed >= most then
			continue
		end
		local toStart = BotSpots.find(paths, from, start)
		local fromEnd = toStart and BotSpots.find(paths, finish, goal)
		if toStart and fromEnd then
			local seconds = ride + (length(toStart) + length(fromEnd)) / speed
			if seconds < most then
				most = seconds
				best = { cable = cable, goal = goal, toStart = toStart, fromEnd = fromEnd }
			end
		end
	end
	return best
end

function BotZip.riding(character: Model): boolean
	return rides[character] ~= nil
end

-- Whether it is near enough under the start to take hold.
function BotZip.atStart(root: BasePart, cable: Rules.Cable): boolean
	local off = Rules.hanging(cable, 0) - root.Position
	return Vector3.new(off.X, 0, off.Z).Magnitude < NEAR and math.abs(off.Y) < Rules.Reach
end

local function stop(character: Model, ride: Ride)
	rides[character] = nil
	local way = (ride.cable.to - ride.cable.from).Unit
	BotMover.hold(character, false)
	ride.root:SetAttribute("NoFallUntil", workspace:GetServerTimeNow() + Rules.SoftLanding)
	ride.root.AssemblyLinearVelocity = way * Rules.Arrive * 0.6 -- (BotMover goes on from there)
	character:SetAttribute(Rules.Attribute, nil)
	CharacterPose.reach(character, nil)
end

-- Takes hold of `cable`. Returns the seconds it will take, or nil if someone has only just set off on it.
function BotZip.ride(character: Model, cable: Rules.Cable): number?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if not root or not humanoid or rides[character] or now - (taken[cable.name] or 0) < APART then
		return nil
	end
	taken[cable.name] = now
	local along = Rules.along(cable, root.Position)
	rides[character] = {
		root = root,
		humanoid = humanoid,
		cable = cable,
		along = along,
		since = now,
		off = root.Position - Rules.hanging(cable, along),
	}
	BotMover.hold(character, true)
	local seconds = Rules.seconds(cable)
	root:SetAttribute("NoFallUntil", workspace:GetServerTimeNow() + seconds + Rules.SoftLanding)
	character:SetAttribute(Rules.Attribute, cable.name)
	CharacterPose.reach(character, (cable.from + cable.to) / 2 + Vector3.yAxis * 2000) -- straight up, as a player's
	return seconds
end

RunService.Heartbeat:Connect(function(dt)
	for character, ride in table.clone(rides) do
		if not ride.root:IsDescendantOf(workspace) then
			rides[character] = nil -- taken away with the round
			continue
		end
		local cable = ride.cable
		local left = Rules.length(cable) - ride.along
		if ride.humanoid.Health <= 0 or left < 1.5 then
			stop(character, ride)
			continue
		end
		-- up to speed smoothly, and slower again for the end (as ZiplineController's)
		local riding = os.clock() - ride.since
		local ease = math.clamp(riding / Rules.EaseIn, 0, 1)
		local speed = 10 + (Rules.Speed - 10) * ease * ease * (3 - 2 * ease)
		speed = math.min(speed, Rules.Arrive + (Rules.Speed - Rules.Arrive) * math.clamp(left / Rules.EaseOut, 0, 1))
		ride.along += speed * dt
		local lag = 1 - math.clamp(riding / TAKE_UP, 0, 1)
		ride.root.CFrame = ride.root.CFrame.Rotation + Rules.hanging(cable, ride.along) + ride.off * lag
		ride.root.AssemblyLinearVelocity = (cable.to - cable.from).Unit * speed
	end
end)

return BotZip
