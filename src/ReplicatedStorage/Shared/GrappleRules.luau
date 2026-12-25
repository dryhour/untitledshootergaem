-- The Grapple's rules, the same on the server (GrappleAbility) and on the screen of whoever fires it
-- (GrappleController): what the hook takes hold of, and how it flies there. Tuning is in AbilityConfig.
local CollectionService = game:GetService("CollectionService")

local Bodies = require(script.Parent:WaitForChild("Bodies"))
local CharacterCollider = require(script.Parent:WaitForChild("CharacterCollider"))
local CoverBreak = require(script.Parent:WaitForChild("CoverBreak"))
local CurrentMap = require(script.Parent:WaitForChild("CurrentMap"))
local GrenadeFlight = require(script.Parent:WaitForChild("GrenadeFlight"))
local Config = require(script.Parent:WaitForChild("AbilityConfig")).Grapple

local GrappleRules = {}

local STEP = 1 / 30 -- seconds of flight between looks at what is in its way

GrappleRules.NoHold = "NoGrapple" -- a tag or attribute for anything on a map it must not hold on to

-- Where a shot ends. `velocity`: how it leaves; `time`: seconds it then flies. `holds`: it takes hold there; otherwise `why` not, and `normal` is nil if it met nothing at all.
export type Shot = { from: Vector3, at: Vector3, velocity: Vector3, time: number, normal: Vector3?, holds: boolean, why: string? }

-- Somebody standing in the way stops it: it neither holds on to them nor goes through them.
local function bodiesInWay(me: Model?): RaycastParams?
	local others = {}
	for _, body in Bodies.all() do
		if body ~= me then
			table.insert(others, body)
		end
	end
	if #others == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = others
	params.CollisionGroup = CharacterCollider.BulletGroup
	return params
end

-- The barriers over the roofs stop people, not hooks: past one, there would be no getting there.
local function barred(eye: Vector3, at: Vector3): boolean
	local map = CurrentMap.get()
	local barriers = map and map:FindFirstChild("RoofBarriers")
	if not barriers then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { barriers }
	params.CollisionGroup = CharacterCollider.Group
	return workspace:Raycast(eye, at - eye, params) ~= nil
end

local function mayHold(part: Instance): boolean
	if not part:IsA("BasePart") or part:IsA("Terrain") or not part.Anchored then
		return false
	end
	if CollectionService:HasTag(part, GrappleRules.NoHold) or part:GetAttribute(GrappleRules.NoHold) then
		return false
	end
	local map = CurrentMap.get()
	local teamWalls = map and map:FindFirstChild("TeamWalls")
	return map ~= nil and part:IsDescendantOf(map) and not (teamWalls and part:IsDescendantOf(teamWalls))
end

-- Where something thrown from `from` is `t` seconds later: it falls more and more on the way.
local function flown(from: Vector3, velocity: Vector3, t: number): Vector3
	return from + velocity * t - Vector3.yAxis * Config.HookDrop * t * t / 2
end

-- Flies it. The first thing in the way decides: it never goes through one surface to hold on to another.
function GrappleRules.trace(eye: Vector3, direction: Vector3, me: Model?): Shot
	local velocity = direction.Unit * Config.HookSpeed
	local most = Config.Range / Config.HookSpeed
	local solid, people = GrenadeFlight.params(), bodiesInWay(me)
	local t, from = 0, eye
	while t < most - 1e-4 do
		local step = math.min(STEP, most - t)
		local reach = flown(eye, velocity, t + step) - from
		local hit = CoverBreak.raycast(from, reach, solid)
		local body = people and workspace:Raycast(from, reach, people)
		if body and (not hit or body.Distance < hit.Distance) then
			local time = t + step * body.Distance / reach.Magnitude
			return { from = eye, at = body.Position, velocity = velocity, time = time, normal = body.Normal, holds = false, why = "SOMEONE IN THE WAY" }
		end
		if hit then
			local why = if not mayHold(hit.Instance) then "CAN'T HOLD ON THERE"
				elseif (hit.Position - eye).Magnitude < Config.Nearest then "TOO CLOSE"
				elseif barred(eye, hit.Position) then "CAN'T GET THERE"
				else nil
			local time = t + step * hit.Distance / reach.Magnitude
			return { from = eye, at = hit.Position, velocity = velocity, time = time, normal = hit.Normal, holds = why == nil, why = why }
		end
		t += step
		from += reach
	end
	return { from = eye, at = from, velocity = velocity, time = most, normal = nil, holds = false, why = "OUT OF REACH" }
end

-- Whether what it holds on to is still there (cover breaks).
function GrappleRules.stillHolds(at: Vector3, normal: Vector3): boolean
	return CoverBreak.raycast(at + normal * 0.5, normal * -1.2, GrenadeFlight.params()) ~= nil
end

-- Where the middle of the body is pulled to: just off the surface, or standing on it.
function GrappleRules.goal(at: Vector3, normal: Vector3): Vector3
	return at + normal * (if normal.Y > 0.6 then 3 else 1.8)
end

-- Seconds from the press until the hook is there: the arm's throw, then its flight.
function GrappleRules.flight(shot: Shot): number
	return Config.Windup + shot.time
end

-- The hook `t` seconds after the press, on its way from the hand: it leaves beside the eye, and comes onto the shot's own path.
function GrappleRules.hookAt(hand: Vector3, shot: Shot, t: number): Vector3
	local since = math.clamp(t - Config.Windup, 0, shot.time)
	local u = since / math.max(shot.time, 0.01)
	return flown(shot.from, shot.velocity, since) + (hand - shot.from) * (1 - u)
end

-- The longest a pull may take, swinging and all, before it is given up.
function GrappleRules.longest(distance: number): number
	return distance / Config.Pull * 1.5 + 1 + Config.SwingTime
end

return GrappleRules
