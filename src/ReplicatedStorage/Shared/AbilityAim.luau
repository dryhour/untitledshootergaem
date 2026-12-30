-- Where an ability may go: the client's aiming preview and the server's check use these same rules, so a
-- marker that shows cyan is one the server accepts.
local Shared = script.Parent
local Config = require(Shared:WaitForChild("AbilityConfig"))
local CoverBreak = require(Shared:WaitForChild("CoverBreak"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))

type Hit = CoverBreak.Hit -- (its rays go through the holes blown in cover)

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

-- Whether this is one of the walls of light between the teams in the buy phase (TeamWalls). They stop abilities, but
-- nothing goes on them: they are gone a moment later.
function AbilityAim.barrier(part: Instance?): boolean
	local map = CurrentMap.get()
	local walls = map and map:FindFirstChild("TeamWalls")
	return part ~= nil and walls ~= nil and part:IsDescendantOf(walls)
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
	local hit = CoverBreak.raycast(origin, direction.Unit * (Config.Rift.Range + 60), params)
	if not hit then
		return nil
	end
	if hit.Normal.Y > FLOOR or AbilityAim.barrier(hit.Instance) then
		return hit.Position
	end
	-- the face of a ledge: snap onto its top
	local over = hit.Position - hit.Normal * 0.9 + Vector3.yAxis * 5
	local top = CoverBreak.raycast(over, Vector3.yAxis * -6, params)
	if top and top.Normal.Y > FLOOR then
		return top.Position
	end
	return hit.Position
end

-- Whether someone standing at `landing` would be in one of the map's RoofBarriers (invisible parts over its roofs, which
-- keep people off them).
local BODY = 5.6 -- studs from the feet to the top of the head
local function onRoof(landing: Vector3): boolean
	local map = CurrentMap.get()
	local barriers = map and map:FindFirstChild("RoofBarriers")
	for _, part in if barriers then barriers:GetDescendants() else {} do
		if part:IsA("BasePart") then
			local at = part.CFrame:PointToObjectSpace(landing)
			local half = part.Size / 2
			if math.abs(at.X) < half.X and math.abs(at.Z) < half.Z and at.Y < half.Y and at.Y + BODY > -half.Y then
				return true
			end
		end
	end
	return false
end

-- Whether feet at `feet` may warp to `spot`. Returns ok, why not (for the marker), and the exact landing.
-- `slack` (the server's) lets a spot be that much further, and 0.4 of it higher: it sees them where they were a
-- moment ago, a few studs behind if they were running.
function AbilityAim.riftCheck(feet: Vector3, spot: Vector3?, slack: number?): (boolean, string?, Vector3?)
	local extra = slack or 0
	if not spot then
		return false, "NO TARGET", nil
	end
	local params = GrenadeFlight.params()
	local floor = CoverBreak.raycast(spot + Vector3.yAxis * 1.2, Vector3.yAxis * -2.6, params)
	if not floor or floor.Normal.Y < FLOOR then
		return false, "NO FLOOR", spot
	end
	if AbilityAim.barrier(floor.Instance) then
		return false, "NOT ON BARRIERS", spot
	end
	local landing = floor.Position
	if (landing - feet).Magnitude > Config.Rift.Range + extra then
		return false, "OUT OF RANGE", landing
	end
	if math.abs(landing.Y - feet.Y) > Config.Rift.Rise + extra * 0.4 then
		return false, "TOO HIGH", landing
	end
	if onRoof(landing) then
		return false, "NOT ON ROOFS", landing
	end
	-- room for the feet: floor under each side of them
	for _, off in { Vector3.new(1.1, 0, 0), Vector3.new(-1.1, 0, 0), Vector3.new(0, 0, 1.1), Vector3.new(0, 0, -1.1) } do
		local under = CoverBreak.raycast(landing + off + Vector3.yAxis * 1, Vector3.yAxis * -2.2, params)
		if not under then
			return false, "TOO SMALL", landing
		end
	end
	-- and for the body above them
	local box = CFrame.new(landing + Vector3.yAxis * 3.2)
	if CoverBreak.blocked(box, Vector3.new(2.2, 5.6, 2.2), AbilityAim.overlap()) then
		return false, "BLOCKED", landing
	end
	return true, nil, landing
end

-- The furthest landing that works along where they look: no need to aim at the ground, looking straight ahead
-- gives the furthest one in that direction, and looking lower or at a wall gives one nearer (it never goes past
-- what they look at). Nil when nothing along the way works. `head` is where they see from, for the line of sight.
function AbilityAim.riftBest(origin: Vector3, direction: Vector3, feet: Vector3, head: Vector3): Vector3?
	local way = flat(direction)
	if not way then
		return nil
	end
	local params = GrenadeFlight.params()
	local reach = Config.Rift.Range
	local hit = CoverBreak.raycast(origin, direction.Unit * reach, params)
	if hit then
		reach = math.min(reach, Vector3.new(hit.Position.X - feet.X, 0, hit.Position.Z - feet.Z).Magnitude + 1.5)
	end
	local rise = Config.Rift.Rise
	local distance = reach
	while distance >= 3 do
		local column = feet + way * distance
		-- the floor in that column, from a little above the highest it may be
		local down = CoverBreak.raycast(column + Vector3.yAxis * (rise + 1), Vector3.yAxis * -(rise * 2 + 4), params)
		if down and down.Normal.Y > FLOOR then
			local ok, _, landing = AbilityAim.riftCheck(feet, down.Position)
			if ok and landing then
				local blocked = CoverBreak.raycast(head, landing + Vector3.yAxis * 2.5 - head, params) ~= nil
					and CoverBreak.raycast(head, landing + Vector3.yAxis * 4.5 - head, params) ~= nil
				if not blocked then
					return landing
				end
			end
		end
		distance -= 2
	end
	return nil
end

-- How long the trip to a landing this far away takes.
function AbilityAim.riftTravel(distance: number): number
	local info = Config.Rift
	return info.TravelMin + (info.TravelMax - info.TravelMin) * math.clamp(distance / info.Range, 0, 1)
end

---------------------------------------------------------------------
-- Shock and Dropcam: on a wall
---------------------------------------------------------------------
function AbilityAim.wall(origin: Vector3, direction: Vector3, reach: number): Hit?
	local hit = CoverBreak.raycast(origin, direction.Unit * reach, GrenadeFlight.params())
	if hit and math.abs(hit.Normal.Y) < WALL and not AbilityAim.barrier(hit.Instance) then
		return hit
	end
	return nil
end

-- Straight down from a point, onto whatever is below.
function AbilityAim.below(point: Vector3, depth: number?): Hit?
	return CoverBreak.raycast(point, Vector3.yAxis * -(depth or 60), GrenadeFlight.params())
end

-- Where a Dropcam sits on a wall: lens out, off the wall by enough that it falls clear of it.
function AbilityAim.mount(hit: Hit): CFrame
	local out = flat(hit.Normal) or hit.Normal
	return CFrame.lookAlong(hit.Position + out * 0.55, out)
end

---------------------------------------------------------------------
-- What is stood on the floor by hand: the bear trap and the fog's canister
---------------------------------------------------------------------
local ARM = 7 -- studs below the head something can still be put down

-- The floor in front of someone whose head is at `head`, `ahead` studs along `way` (level), less with a wall there.
local function floorAhead(head: Vector3, way: Vector3, ahead: number, margin: number): Hit?
	local params = GrenadeFlight.params()
	local wall = CoverBreak.raycast(head, way * (ahead + margin), params)
	local at = head + way * (if wall then math.max(wall.Distance - margin, 0) else ahead)
	local floor = CoverBreak.raycast(at, Vector3.yAxis * -ARM, params)
	if floor and floor.Normal.Y > FLOOR and not AbilityAim.barrier(floor.Instance) then
		return floor
	end
	return nil
end

-- Where a bear trap goes: the floor just in front of someone whose root is at `at`, or under them if that isn't level with
-- where they stand (nil without either), and which way it faces.
-- `forward`: the way they face, for when they look straight down.
function AbilityAim.trapSpot(at: Vector3, direction: Vector3, forward: Vector3): (Hit?, Vector3)
	local way = flat(direction) or flat(forward) or Vector3.zAxis
	local ahead, under = floorAhead(at, way, Config.BearTrap.Ahead, 1), floorAhead(at, way, 0, 0)
	if ahead and (not under or math.abs(ahead.Position.Y - under.Position.Y) < 1.5) then
		return ahead, way
	end
	return under, way
end

-- The floor they look at within `reach`: past that, or at a wall (`margin` studs off it), the floor below there.
local DROP = 16 -- studs down it is looked for
local function floorSeen(origin: Vector3, direction: Vector3, reach: number, margin: number): Hit?
	local params = GrenadeFlight.params()
	local hit = CoverBreak.raycast(origin, direction.Unit * reach, params)
	if hit and hit.Normal.Y > FLOOR then
		return if AbilityAim.barrier(hit.Instance) then nil else hit
	end
	local at = if hit then hit.Position + hit.Normal * margin else origin + direction.Unit * reach
	local floor = CoverBreak.raycast(at, Vector3.yAxis * -DROP, params)
	if floor and floor.Normal.Y > FLOOR and not AbilityAim.barrier(floor.Instance) then
		return floor
	end
	return nil
end

-- Where the canister goes: the floor they look at, as far as `reach`, or just in front of them.
function AbilityAim.standSpot(origin: Vector3, direction: Vector3, reach: number): Vector3?
	local way = flat(direction) or Vector3.zAxis
	local floor = floorSeen(origin, direction, reach, 0.9) or floorAhead(origin, way, 3, 0.9) or floorAhead(origin, way, 0.5, 0.9)
	return floor and floor.Position
end

-- Where the coffin wall comes up: the middle of its foot, across the way they look, and its size: always as wide (it goes on
-- into the walls beside it), but no higher than the ceiling. Nil where it can't.
function AbilityAim.coffinSpot(origin: Vector3, direction: Vector3, forward: Vector3): (CFrame?, Vector3)
	local info = Config.Coffin
	local way = flat(direction) or flat(forward) or Vector3.zAxis
	local function away(point: Vector3): number
		return Vector3.new(point.X - origin.X, 0, point.Z - origin.Z).Magnitude
	end
	local floor = floorSeen(origin, direction, info.Reach, info.Deep / 2)
	if not floor or away(floor.Position) < info.Near then
		floor = floorAhead(origin, way, info.Near, info.Deep / 2) -- (never on their own feet)
		if not floor or away(floor.Position) < info.Near - 1.5 then
			return nil, Vector3.zero
		end
	end
	local spot = (floor :: Hit).Position
	local roof = CoverBreak.raycast(spot + Vector3.yAxis * 0.2, Vector3.yAxis * info.High, GrenadeFlight.params())
	local high = if roof then roof.Distance + 0.2 else info.High
	if high < info.Least then
		return nil, Vector3.zero
	end
	return CFrame.lookAlong(spot, way), Vector3.new(info.Wide, high, info.Deep)
end

---------------------------------------------------------------------
-- Fire Crackers: onto a floor, along an arc
---------------------------------------------------------------------
-- Where a throw this way lands, and whether that is a floor it can stick to.
function AbilityAim.floorPick(origin: Vector3, direction: Vector3, reach: number): (Vector3, boolean)
	local hit = CoverBreak.raycast(origin, direction.Unit * reach, GrenadeFlight.params())
	if not hit then
		return origin + direction.Unit * reach, false
	end
	return hit.Position, hit.Normal.Y > 0.6 and not AbilityAim.barrier(hit.Instance)
end

-- The floor at a point it was thrown to, if it can stick there.
function AbilityAim.floorAt(point: Vector3): Hit?
	local hit = CoverBreak.raycast(point + Vector3.yAxis * 1.5, Vector3.yAxis * -3, GrenadeFlight.params())
	if hit and hit.Normal.Y > 0.6 and not AbilityAim.barrier(hit.Instance) then
		return hit
	end
	return nil
end

-- How far below its middle a part reaches, however it is turned.
function AbilityAim.halfHeight(item: BasePart): number
	local frame, size = item.CFrame, item.Size
	return (math.abs(frame.RightVector.Y) * size.X + math.abs(frame.UpVector.Y) * size.Y + math.abs(frame.LookVector.Y) * size.Z) / 2
end

-- Placed from the map: what is on top at this spot, as the map shows it from above: a catwalk, a crate or a window
-- sill as well as the ground. Or why not. `level` is the height of the floor the map shows, `rise` how far above it
-- things still count, and `ceiling` how far above it a roof starts, which the map leaves out and so does this.
-- A spot inside a wall or a crate doesn't count.
local MAP_DROP = 30 -- how far below the level a floor still belongs to it
local MAP_ROOFS = 6 -- the most roofs over each other it looks under

local function mapColumn(x: number, z: number, level: number, rise: number, ceiling: number, anywhere: boolean?): (Hit?, string?)
	local params = GrenadeFlight.params()
	local from, bottom = level + rise, level - MAP_DROP
	for _ = 0, MAP_ROOFS do
		local hit = CoverBreak.raycast(Vector3.new(x, from, z), Vector3.yAxis * (bottom - from), params)
		if not hit then
			break
		end
		local part = hit.Instance
		if part:IsA("BasePart") and not part:IsA("Terrain") and part.Position.Y - AbilityAim.halfHeight(part) > level + ceiling then
			from = hit.Position.Y - 0.05 -- a roof: on down from inside it
		elseif hit.Normal.Y <= 0.6 then
			break
		elseif AbilityAim.barrier(part) or not AbilityAim.clearAbove(hit.Position, anywhere) then
			return nil, "BLOCKED"
		else
			return hit, nil
		end
	end
	return nil, "NO FLOOR"
end

local NEAR = 0.9 -- studs round the spot it looks for one that works: a sill or a rail is thin on the map
local WIDER = { 0.9, 2, 3.5 } -- and for what can go anywhere: the nearest place to a spot inside a wall
function AbilityAim.mapFloor(x: number, z: number, level: number, rise: number, ceiling: number, anywhere: boolean?): (Hit?, string?)
	local floor, why = mapColumn(x, z, level, rise, ceiling, anywhere)
	if floor then
		return floor, nil
	end
	for _, off in if anywhere then WIDER else { NEAR } do
		local best: Hit? = nil
		for i = 0, 7 do
			local angle = i * math.pi / 4
			local near = mapColumn(x + math.cos(angle) * off, z + math.sin(angle) * off, level, rise, ceiling, anywhere)
			if near and (not best or near.Position.Y > best.Position.Y) then
				best = near
			end
		end
		if best then
			return best, nil
		end
	end
	return nil, why
end

-- What is placed from the map: its part of AbilityConfig (Fire Crackers' where none is given).
type Placed = { Reach: number, Climb: number, Anywhere: boolean? }

-- The same, but no further from feet at `feet` than it reaches: past that, the furthest floor toward the spot.
function AbilityAim.mapReach(feet: Vector3, x: number, z: number, level: number, rise: number, ceiling: number, rules: Placed?): (Hit?, string?)
	local reach = (rules or Config.Crackers).Reach - 0.5
	local anywhere = rules and rules.Anywhere
	local away = Vector3.new(x - feet.X, 0, z - feet.Z)
	if away.Magnitude <= reach then
		return AbilityAim.mapFloor(x, z, level, rise, ceiling, anywhere)
	end
	local way = away.Unit
	for back = 1, reach - 4, 3 do
		-- (mapFloor looks a little round the spot, so not right at the edge)
		local at = feet + way * (reach - back)
		local floor = AbilityAim.mapFloor(at.X, at.Z, level, rise, ceiling, anywhere)
		if floor then
			return floor, nil
		end
	end
	return nil, "NO FLOOR"
end

-- Whether there is room to stand on a floor here. `anywhere`: only that this very spot isn't inside something.
function AbilityAim.clearAbove(point: Vector3, anywhere: boolean?): boolean
	if anywhere then
		return not CoverBreak.blocked(CFrame.new(point + Vector3.yAxis * 0.5), Vector3.new(0.1, 0.4, 0.1), AbilityAim.overlap())
	end
	return not CoverBreak.blocked(CFrame.new(point + Vector3.yAxis * 1.6), Vector3.new(0.8, 2.4, 0.8), AbilityAim.overlap())
end

-- Whether a marked spot is in reach of feet at `feet`, or why not. `slack`: studs more to allow (the server,
-- as they may have moved a little since).
function AbilityAim.mapCheck(feet: Vector3, spot: Vector3, slack: number?, rules: Placed?): (boolean, string?)
	local info = rules or Config.Crackers
	local extra = slack or 0
	if Vector3.new(spot.X - feet.X, 0, spot.Z - feet.Z).Magnitude > info.Reach + extra then
		return false, "NO FLOOR"
	end
	if math.abs(spot.Y - feet.Y) > info.Climb + extra then
		return false, if spot.Y > feet.Y then "TOO HIGH" else "TOO LOW"
	end
	return true, nil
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

-- One throw, `strength` (0 to 1) of its full speed. Also how far off along the ground it lands.
local function mudThrow(origin: Vector3, direction: Vector3, strength: number, params: RaycastParams): ({ Vector3 }, Hit?, number)
	local info = Config.Mud
	local position = origin + direction * 1.5
	local velocity = direction * info.Speed * strength + Vector3.yAxis * info.Lift
	local points = { position }
	for _ = 1, math.floor(3 / MUD_STEP) do
		velocity += Vector3.yAxis * -info.Gravity * MUD_STEP
		local move = velocity * MUD_STEP
		local hit = CoverBreak.spherecast(position, 0.35, move, params)
		if hit then
			position += move.Unit * math.max(hit.Distance - 0.02, 0)
			table.insert(points, position)
			if hit.Normal.Y >= FLOOR and not AbilityAim.barrier(hit.Instance) then
				return points, hit, Vector3.new(hit.Position.X - origin.X, 0, hit.Position.Z - origin.Z).Magnitude
			end
			-- off a wall (or a ceiling), losing some speed
			velocity = (velocity - hit.Normal * 2 * velocity:Dot(hit.Normal)) * 0.6
			position += hit.Normal * 0.05
		else
			position += move
			table.insert(points, position)
		end
	end
	return points, nil, 0
end

-- The points the ball passes through (MUD_STEP apart) and the floor it bursts on; why not, if it meets none. Aimed
-- further than its Range it is thrown softer, to land inside it. Server and client run the same steps.
local MUD_TRIES = 6
function AbilityAim.mudPath(origin: Vector3, direction: Vector3): ({ Vector3 }, Hit?, string?)
	local range = Config.Mud.Range
	local params = GrenadeFlight.params()
	local strength = 1
	local points, floor, distance = mudThrow(origin, direction, strength, params)
	for _ = 1, MUD_TRIES do
		if floor and distance <= range then
			break
		end
		strength *= if floor then math.sqrt(range / distance) * 0.99 else 0.8
		points, floor, distance = mudThrow(origin, direction, strength, params)
	end
	return points, floor, if floor then nil else "NO LANDING"
end

AbilityAim.MUD_STEP = MUD_STEP

---------------------------------------------------------------------
-- Shock: thrown like a grenade, it sticks to the first thing it touches (but bounces off the barriers)
---------------------------------------------------------------------
local SHOCK_STEP = 1 / 40

-- The points the ball passes through (SHOCK_STEP apart) and what it sticks to, if it touches anything in
-- time; why not otherwise. Server and client run the same steps.
function AbilityAim.shockPath(origin: Vector3, direction: Vector3, lob: boolean?): ({ Vector3 }, Hit?, string?)
	local info = Config.Shock
	local params = GrenadeFlight.params()
	-- right up against a wall: it sticks there
	local close = CoverBreak.raycast(origin, direction * 1.5, params)
	if close and AbilityAim.barrier(close.Instance) then
		return { origin, close.Position }, nil, "NOT ON BARRIERS"
	elseif close then
		return { origin, close.Position }, close, nil
	end
	local position = origin + direction * 1.5
	local velocity = if lob
		then direction * info.LobThrow + Vector3.yAxis * info.LobLift
		else direction * info.Throw + Vector3.yAxis * info.Lift
	local gravity = if lob then info.LobGravity else info.Gravity
	local points = { position }
	for _ = 1, math.floor(info.Flight / SHOCK_STEP) do
		velocity += Vector3.yAxis * -gravity * SHOCK_STEP
		local move = velocity * SHOCK_STEP
		local hit = CoverBreak.spherecast(position, 0.3, move, params)
		if hit then
			position += move.Unit * math.max(hit.Distance - 0.02, 0)
			if not AbilityAim.barrier(hit.Instance) then
				table.insert(points, position)
				return points, hit, nil
			end
			velocity = (velocity - hit.Normal * 2 * velocity:Dot(hit.Normal)) * 0.5
			position += hit.Normal * 0.05
		else
			position += move
		end
		table.insert(points, position)
	end
	return points, nil, "NO LANDING"
end

AbilityAim.SHOCK_STEP = SHOCK_STEP

-- Which way to look from `origin` to throw it onto `at`, if nothing is in the way: lower than straight at it, as it
-- flies on a long way. For the tutorial.
function AbilityAim.shockAt(origin: Vector3, at: Vector3): Vector3?
	local info = Config.Shock
	local way = at - origin
	local level = flat(way)
	if not level then
		return nil
	end
	local across = way:Dot(level)
	local low, high = math.rad(-85), math.rad(20)
	local direction = level
	for _ = 1, 20 do
		local pitch = (low + high) / 2
		direction = level * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
		local time = math.max((across - 1.5 * math.cos(pitch)) / (info.Throw * math.cos(pitch)), 0)
		local rise = 1.5 * direction.Y + (info.Throw * direction.Y + info.Lift) * time - info.Gravity * time * (time + SHOCK_STEP) / 2
		if rise > way.Y then
			high = pitch
		else
			low = pitch
		end
	end
	return direction
end

---------------------------------------------------------------------
-- Flame Wall: a ball tossed underhand that runs on along the floor
---------------------------------------------------------------------
-- The server runs it (AgentAbilities) and the preview follows it with the same steps.
AbilityAim.FLAME_GRAVITY = 70 -- studs a second, a second: a slower fall than Roblox's, so the toss reads
AbilityAim.FLAME_TOSS_MAX = 2.5 -- seconds it may be in the air: thrown off something high, it falls to the floor below
local FLAME_CLIMB = 5 -- studs of floor or ramp it runs straight up
local FLAME_DOWN = 2.5 -- studs down it keeps to the floor over (steps, ramps); from any higher it falls

local function mapRays(names: { string }?): RaycastParams
	local map = CurrentMap.get()
	local list: { Instance } = {}
	if map and not names then
		table.insert(list, map)
	end
	for _, name in names or {} do
		local folder = map and map:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	return params
end

export type FlameRays = { floors: RaycastParams, ground: RaycastParams, walls: RaycastParams }
function AbilityAim.flameRays(): FlameRays
	local ground = mapRays({ "Floor", "Ramps", "Cover", "Walls" })
	ground.RespectCanCollide = true
	return { floors = mapRays({ "Floor", "Ramps" }), ground = ground, walls = mapRays({ "Walls", "Cover" }) }
end

-- The floor for it at `x`, `z` when it runs at the height `y`: up a ramp or a step, or whatever is under it, however far.
local function flameFloor(rays: FlameRays, x: number, y: number, z: number): number?
	local climb = CoverBreak.raycast(Vector3.new(x, y + FLAME_CLIMB, z), Vector3.yAxis * -(FLAME_CLIMB + FLAME_DOWN), rays.floors)
	local under = CoverBreak.raycast(Vector3.new(x, y + 1, z), Vector3.yAxis * -300, rays.ground)
	if climb and under then
		return math.max(climb.Position.Y, under.Position.Y)
	end
	local hit = climb or under
	return hit and hit.Position.Y
end

-- It runs `step` studs along `heading` from `position` on the floor (`lift` is half its size). Returns where that takes it
-- on the floor; where it ran into a wall, if it did, a little way in; and whether it fell off an edge on the way.
function AbilityAim.flameStep(rays: FlameRays, position: Vector3, heading: Vector3, step: number, lift: number): (Vector3, Vector3?, boolean)
	local ahead = position + heading * step
	local blocked = CoverBreak.raycast(position + Vector3.yAxis * lift, heading * (step + lift), rays.walls)
	if blocked then
		ahead = Vector3.new(blocked.Position.X, position.Y, blocked.Position.Z) - heading * lift
	end
	local y = flameFloor(rays, ahead.X, position.Y, ahead.Z) or position.Y
	local fell = position.Y - y > FLAME_DOWN
	if fell and not blocked and not CoverBreak.raycast(ahead + Vector3.yAxis * lift, heading * lift * 2, rays.walls) then
		ahead += heading * lift -- clear of the edge
		y = flameFloor(rays, ahead.X, position.Y, ahead.Z) or y
	end
	local into = blocked and Vector3.new(blocked.Position.X, y, blocked.Position.Z) + heading
	return Vector3.new(ahead.X, y, ahead.Z), into or nil, fell
end

-- One moment of the toss. Returns where it is, how it is moving, and whether it has landed (then on the floor itself).
function AbilityAim.flameToss(params: RaycastParams, position: Vector3, velocity: Vector3, radius: number, dt: number): (Vector3, Vector3, boolean)
	velocity -= Vector3.yAxis * AbilityAim.FLAME_GRAVITY * dt
	local move = velocity * dt
	local hit = if move.Magnitude > 1e-4 then CoverBreak.raycast(position, move + move.Unit * radius, params) else nil
	if hit and hit.Normal.Y > 0.6 and not AbilityAim.barrier(hit.Instance) then
		return hit.Position, velocity, true
	elseif hit then
		-- off a wall (or a ceiling): it bounces back with half the speed
		return hit.Position + hit.Normal * radius, (velocity - 2 * velocity:Dot(hit.Normal) * hit.Normal) * 0.5, false
	end
	return position + move, velocity, false
end

-- `heading` turned toward `want` as far as it may in `seconds`.
function AbilityAim.flameTurn(heading: Vector3, want: Vector3, seconds: number): Vector3
	local most = Config.FlameWall.Turn * seconds
	local angle = math.atan2(heading:Cross(want).Y, heading:Dot(want))
	return CFrame.Angles(0, math.clamp(angle, -most, most), 0):VectorToWorldSpace(heading)
end

-- For the preview: the points along the floor it will run over, going `heading` and steered toward `want`. From the hand
-- (`from`, with no `left`), or from where it is on the floor with `left` studs still to run.
function AbilityAim.flamePath(from: Vector3, heading: Vector3, want: Vector3, left: number?): { Vector3 }
	local info = Config.FlameWall
	local lift = 0.45
	local position = from
	if not left then
		local params = mapRays()
		local velocity = heading * info.TossSpeed + Vector3.yAxis * info.TossUp
		local landed = false
		for _ = 1, AbilityAim.FLAME_TOSS_MAX * 40 do
			position, velocity, landed = AbilityAim.flameToss(params, position, velocity, lift, 1 / 40)
			if landed then
				break
			end
		end
		if not landed then
			return {}
		end
		heading = flat(velocity) or heading
	end
	local rays = AbilityAim.flameRays()
	local points = { position }
	local run = left or info.Length
	while run > 0.1 do
		local step = math.min(run, info.Piece)
		heading = AbilityAim.flameTurn(heading, want, step / info.Speed)
		local ahead, into, fell = AbilityAim.flameStep(rays, position, heading, step, lift)
		if fell then
			table.insert(points, Vector3.new(ahead.X, position.Y, ahead.Z)) -- over the edge, and straight down
		end
		table.insert(points, ahead)
		if into then
			break
		end
		position = ahead
		run -= step
	end
	return points
end

---------------------------------------------------------------------
-- Scan: a straight lane along the ground
---------------------------------------------------------------------
-- How long the lane is after holding the button `held` seconds.
function AbilityAim.scanRange(held: number): number
	local info = Config.Scan
	return info.MinRange + (info.MaxRange - info.MinRange) * math.clamp(held / info.Charge, 0, 1)
end

return AbilityAim
