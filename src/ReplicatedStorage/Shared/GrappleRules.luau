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

GrappleRules.NoHold = "NoGrapple" -- a tag or attribute for anything on a map it must not hold on to

-- Where a shot ends. `holds`: it takes hold there; otherwise `why` not, and `normal` is nil if it met nothing at all.
export type Shot = { from: Vector3, at: Vector3, normal: Vector3?, holds: boolean, why: string? }

-- Somebody standing in the way stops it: it neither holds on to them nor goes through them.
local function bodyInWay(eye: Vector3, reach: Vector3, me: Model?): RaycastResult?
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
	return workspace:Raycast(eye, reach, params)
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

-- The first thing in the way decides: it never goes through one surface to hold on to another.
function GrappleRules.trace(eye: Vector3, direction: Vector3, me: Model?): Shot
	local reach = direction.Unit * Config.Range
	local hit = CoverBreak.raycast(eye, reach, GrenadeFlight.params())
	local body = bodyInWay(eye, reach, me)
	if body and (not hit or body.Distance < hit.Distance) then
		return { from = eye, at = body.Position, normal = body.Normal, holds = false, why = "SOMEONE IN THE WAY" }
	end
	if not hit then
		return { from = eye, at = eye + reach, normal = nil, holds = false, why = "OUT OF REACH" }
	end
	local why = if not mayHold(hit.Instance) then "CAN'T HOLD ON THERE"
		elseif (hit.Position - eye).Magnitude < Config.Nearest then "TOO CLOSE"
		elseif barred(eye, hit.Position) then "CAN'T GET THERE"
		else nil
	return { from = eye, at = hit.Position, normal = hit.Normal, holds = why == nil, why = why }
end

-- Whether what it holds on to is still there (cover breaks).
function GrappleRules.stillHolds(at: Vector3, normal: Vector3): boolean
	return CoverBreak.raycast(at + normal * 0.5, normal * -1.2, GrenadeFlight.params()) ~= nil
end

-- Where the middle of the body is pulled to: just off the surface, or standing on it.
function GrappleRules.goal(at: Vector3, normal: Vector3): Vector3
	return at + normal * (if normal.Y > 0.6 then 3 else 1.8)
end

-- Seconds from the press until the hook is there: the arm's throw, then the same speed however far it is.
function GrappleRules.flight(distance: number): number
	return Config.Windup + distance / Config.HookSpeed
end

-- The hook `t` seconds after the press: it leaves fast, loses a little speed, and rises and drops slightly on the way.
function GrappleRules.hookAt(from: Vector3, to: Vector3, distance: number, t: number): Vector3
	local u = math.clamp((t - Config.Windup) * Config.HookSpeed / math.max(distance, 1), 0, 1)
	local along = 1 - (1 - u) ^ 1.35
	return from:Lerp(to, along) + Vector3.yAxis * distance * 0.035 * 4 * along * (1 - along)
end

-- The longest a pull may take before it is given up.
function GrappleRules.longest(distance: number): number
	return distance / Config.Pull * 1.5 + 1
end

return GrappleRules
