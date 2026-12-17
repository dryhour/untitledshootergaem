-- Where an ability may go: the client's aiming preview and the server's check use these same rules, so a
-- marker that shows cyan is one the server accepts.
local Shared = script.Parent
local Config = require(Shared:WaitForChild("AbilityConfig"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))

local AbilityAim = {}

local FLOOR = 0.7 -- the least Normal.Y of something to stand on
local WALL = 0.5 -- the most |Normal.Y| of a wall

-- What abilities hit: the map and the ground, not people.
AbilityAim.params = GrenadeFlight.params

function AbilityAim.overlap(): OverlapParams
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = GrenadeFlight.params().FilterDescendantsInstances
	overlap.RespectCanCollide = true
	return overlap
end

-- Where the feet of a character are.
function AbilityAim.feet(root: BasePart, humanoid: Humanoid?): Vector3
	local hip = if humanoid then humanoid.HipHeight else 2
	return root.Position - Vector3.yAxis * (root.Size.Y / 2 + hip)
end

-- How far the root is above the feet.
function AbilityAim.rootHeight(root: BasePart, humanoid: Humanoid?): number
	return root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2)
end

local function flat(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 1e-3 then level.Unit else nil
end
AbilityAim.flat = flat

---------------------------------------------------------------------
-- Voltage Rift
---------------------------------------------------------------------
-- The spot a look at the world picks: a floor, or the top of a ledge whose side the look meets.
function AbilityAim.riftPick(origin: Vector3, direction: Vector3): Vector3?
	local params = GrenadeFlight.params()
	local hit = workspace:Raycast(origin, direction.Unit * (Config.Rift.Range + 60), params)
	if not hit then
		return nil
	end
	if hit.Normal.Y > FLOOR then
		return hit.Position
	end
	-- the face of a ledge: snap onto its top
	local over = hit.Position - hit.Normal * 0.9 + Vector3.yAxis * 5
	local top = workspace:Raycast(over, Vector3.yAxis * -6, params)
	if top and top.Normal.Y > FLOOR then
		return top.Position
	end
	return hit.Position
end

-- Whether feet at `feet` may warp to `spot`. Returns ok, why not (for the marker), and the exact landing.
function AbilityAim.riftCheck(feet: Vector3, spot: Vector3?): (boolean, string?, Vector3?)
	if not spot then
		return false, "NO TARGET", nil
	end
	local params = GrenadeFlight.params()
	local floor = workspace:Raycast(spot + Vector3.yAxis * 1.2, Vector3.yAxis * -2.6, params)
	if not floor or floor.Normal.Y < FLOOR then
		return false, "NO FLOOR", spot
	end
	local landing = floor.Position
	if (landing - feet).Magnitude > Config.Rift.Range then
		return false, "OUT OF RANGE", landing
	end
	if math.abs(landing.Y - feet.Y) > Config.Rift.Rise then
		return false, "TOO HIGH", landing
	end
	-- room for the feet: floor under each side of them
	for _, off in { Vector3.new(1.1, 0, 0), Vector3.new(-1.1, 0, 0), Vector3.new(0, 0, 1.1), Vector3.new(0, 0, -1.1) } do
		local under = workspace:Raycast(landing + off + Vector3.yAxis * 1, Vector3.yAxis * -2.2, params)
		if not under then
			return false, "TOO SMALL", landing
		end
	end
	-- and for the body above them
	local box = CFrame.new(landing + Vector3.yAxis * 3.2)
	if #workspace:GetPartBoundsInBox(box, Vector3.new(2.2, 5.6, 2.2), AbilityAim.overlap()) > 0 then
		return false, "BLOCKED", landing
	end
	return true, nil, landing
end

-- How long the trip to a landing this far away takes.
function AbilityAim.riftTravel(distance: number): number
	local info = Config.Rift
	return info.TravelMin + (info.TravelMax - info.TravelMin) * math.clamp(distance / info.Range, 0, 1)
end

---------------------------------------------------------------------
-- Shock and Dropcam: on a wall
---------------------------------------------------------------------
function AbilityAim.wall(origin: Vector3, direction: Vector3, reach: number): RaycastResult?
	local hit = workspace:Raycast(origin, direction.Unit * reach, GrenadeFlight.params())
	if hit and math.abs(hit.Normal.Y) < WALL then
		return hit
	end
	return nil
end

-- Straight down from a point, onto whatever is below.
function AbilityAim.below(point: Vector3, depth: number?): RaycastResult?
	return workspace:Raycast(point, Vector3.yAxis * -(depth or 60), GrenadeFlight.params())
end

-- Where a Dropcam sits on a wall: lens out, off the wall by enough that it falls clear of it.
function AbilityAim.mount(hit: RaycastResult): CFrame
	local out = flat(hit.Normal) or hit.Normal
	return CFrame.lookAlong(hit.Position + out * 0.55, out)
end

---------------------------------------------------------------------
-- Fire Crackers: onto a floor, along an arc
---------------------------------------------------------------------
-- Where a throw this way lands, and whether that is a floor it can stick to.
function AbilityAim.floorPick(origin: Vector3, direction: Vector3, reach: number): (Vector3, boolean)
	local hit = workspace:Raycast(origin, direction.Unit * reach, GrenadeFlight.params())
	if not hit then
		return origin + direction.Unit * reach, false
	end
	return hit.Position, hit.Normal.Y > 0.6
end

-- The floor at a point it was thrown to, if it can stick there.
function AbilityAim.floorAt(point: Vector3): RaycastResult?
	local hit = workspace:Raycast(point + Vector3.yAxis * 1.5, Vector3.yAxis * -3, GrenadeFlight.params())
	if hit and hit.Normal.Y > 0.6 then
		return hit
	end
	return nil
end

-- The throw from a to b: where it is at 0..1 of the way, and how long it takes.
function AbilityAim.arc(a: Vector3, b: Vector3): ((number) -> Vector3, number)
	local distance = (b - a).Magnitude
	local height = 2 + distance * 0.18
	local seconds = 0.3 + distance / 90
	return function(along: number): Vector3
		return a:Lerp(b, along) + Vector3.yAxis * (4 * height * along * (1 - along))
	end, seconds
end

---------------------------------------------------------------------
-- Mud Puddle: a throw that bounces off walls and bursts on the first floor it meets
---------------------------------------------------------------------
local MUD_STEP = 1 / 40

-- The points the ball passes through (MUD_STEP apart) and the floor it bursts on, if it lands in range.
-- Returns why not otherwise ("NO LANDING" or "TOO FAR"). Server and client run the same steps.
function AbilityAim.mudPath(origin: Vector3, direction: Vector3): ({ Vector3 }, RaycastResult?, string?)
	local info = Config.Mud
	local params = GrenadeFlight.params()
	local position = origin + direction * 1.5
	local velocity = direction * info.Speed + Vector3.yAxis * info.Lift
	local points = { position }
	for _ = 1, math.floor(3 / MUD_STEP) do
		velocity += Vector3.yAxis * -info.Gravity * MUD_STEP
		local move = velocity * MUD_STEP
		local hit = workspace:Spherecast(position, 0.35, move, params)
		if hit then
			position += move.Unit * math.max(hit.Distance - 0.02, 0)
			table.insert(points, position)
			if hit.Normal.Y >= FLOOR then
				local flat = Vector3.new(hit.Position.X - origin.X, 0, hit.Position.Z - origin.Z)
				if flat.Magnitude > info.Range then
					return points, nil, "TOO FAR"
				end
				return points, hit, nil
			end
			-- off a wall (or a ceiling), losing some speed
			velocity = (velocity - hit.Normal * 2 * velocity:Dot(hit.Normal)) * 0.6
			position += hit.Normal * 0.05
		else
			position += move
			table.insert(points, position)
		end
	end
	return points, nil, "NO LANDING"
end

AbilityAim.MUD_STEP = MUD_STEP

---------------------------------------------------------------------
-- Scan: a straight lane along the ground
---------------------------------------------------------------------
-- How long the lane is after holding the button `held` seconds.
function AbilityAim.scanRange(held: number): number
	local info = Config.Scan
	return info.MinRange + (info.MaxRange - info.MinRange) * math.clamp(held / info.Charge, 0, 1)
end

return AbilityAim
