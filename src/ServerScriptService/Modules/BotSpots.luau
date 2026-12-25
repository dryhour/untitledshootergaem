-- Reads the map for the bots (BotService), once per map: the bomb sites, each team's spawn, the way attackers
-- come into each site (its choke, and a staging point further out to gather at), and spots around each site:
--   holds:   where a defender can stand and watch the choke, with something behind them
--   corners: tucked-in spots, walls on two sides, for hiding and waiting (rat tactics)
--   posts:   where an attacker can watch the planted bomb from
--   entries: the ways into it (from each spawn and each other site), with spots that watch each
--   watches: many more places for a defender, each seeing one or more of the ways attackers come in (looks)
--   gate:    the barrier attackers go through on their way to it, with places to wait before it
--   ways:    the site again for each of the attackers' barriers they can come through, with that way's choke, staging, route,
--            holds and gate (the shortest, which is the site itself, first)
--   midWay:  the same for the way through mid (via: the point in mid they go by), if there is one
-- and mid (layout.mid), read like a site so that defenders can hold it. Where it is: the part called "Mid" in the map's
-- Callouts folder. Without one, halfway along the way between the spawns. Nil if that is no use (see findMid).
-- TeamWalls get a PathfindingModifier so paths go through them (they are only up in the buy phase).
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

-- where to stand (on the floor), and the point to watch. `gate`: for a defender's, the barrier it is behind in the buy phase
-- `looks`: every way in it can see (look is the first). `low`: false if it can't see that crouched
-- `waiting`: the same place for a defender in the buy phase, looking at the barriers instead. `sees`: whether it can see any from there
export type Spot = { position: Vector3, look: Vector3, gate: Gate?, looks: { Vector3 }?, low: boolean?, waiting: Spot?, sees: boolean? }
export type Gate = { wall: BasePart, spots: { any } } -- one of the TeamWalls from one side: Spots to wait in front of it, the nearest first
export type Entry = {
	from: string, -- "Attackers", "Defenders", or the letter of another site
	position: Vector3, -- where that way comes into the site, on the floor
	route: { Vector3 }, -- all of it, ending in the middle of the site
	spots: { Spot }, -- where to watch it from
}
export type Site = {
	name: string, -- its letter
	part: BasePart,
	center: Vector3, -- on its floor
	choke: Vector3, -- where attackers come in, on the floor
	staging: Vector3, -- further out on their way, to gather before going in
	route: { Vector3 }, -- the attackers' way in, from their spawn
	holds: { Spot },
	corners: { Spot },
	watches: { Spot },
	posts: { Spot },
	entries: { Entry },
	gate: Gate?,
	ways: { any }, -- Sites
	midWay: any?, -- a Site
	via: Vector3?,
}
export type Layout = {
	map: Instance,
	sites: { Site },
	mid: Site?, -- (not one of the sites: nobody can plant there)
	attackerSpawn: Vector3,
	defenderSpawn: Vector3,
	spawnLook: Vector3?, -- the barrier defenders face from their spawn
}

local CHOKE_DISTANCE = 26 -- studs from a site's middle, back along the way in
local STAGING_DISTANCE = 55
local EYE = 4.5 -- from the floor to a standing head
local SAMPLES = 90
local WAY_LONGEST = 1.7 -- times the shortest way in: attackers don't go round further than that
local MID_LONGEST = 2 -- and through mid not further than this many times
local MID_APART = 45 -- studs from every site and spawn that mid has to be: any closer and it is only part of that
local MID_SIZE = Vector3.new(16, 1, 16) -- about how much of it to look over for places to stand
local WATCH_SAMPLES = 260
local WATCHES = 16 -- about how many are kept, shared between the ways in
local CLIMB = 4.5 -- studs a jump gets a bot up (BotMover); the pathfinder thinks it can do more
local DROP = 16 -- studs it drops rather than going round: further hurts (MovementConfig.FallSafe)
local JUMP_COST = 3 -- jumping up or down is taken only when it saves some way, not over everything in between
local GATE_ROWS = { 4, 8, 12 } -- studs from a barrier to wait at
local GATE_COLUMNS = { 0, -0.3, 0.3 } -- and where along it (a share of its width from the middle)

local BotSpots = {}

local rng = Random.new()
local layout: Layout? = nil
local building = false

local BARRIER_SEEN = 130 -- studs from which a barrier is watched in the buy phase
local BARRIERS = 3 -- at most this many of them from one place

-- What stands on the map for good: all but the TeamWalls, which are up while it is being read but not once people meet.
local function solid(map: Instance): { Instance }
	local list = {}
	for _, child in map:GetChildren() do
		if child.Name ~= "TeamWalls" then
			table.insert(list, child)
		end
	end
	return list
end

local function mapParams(map: Instance): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = solid(map)
	params.RespectCanCollide = true
	return params
end

-- The floor under a point, if there is a flat, open one with room to stand.
local function floorAt(map: Instance, params: RaycastParams, at: Vector3, from: number?): Vector3?
	local hit = workspace:Raycast(at + Vector3.yAxis * (from or 10), Vector3.yAxis * -30, params)
	if not hit or hit.Normal.Y < 0.75 then
		return nil
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = solid(map)
	overlap.RespectCanCollide = true
	if #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.yAxis * 3.2), Vector3.new(3.5, 5, 3.5), overlap) > 0 then
		return nil
	end
	return hit.Position
end

local function clear(params: RaycastParams, from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, params) == nil
end

-- How many of eight ways round a spot, at chest height, there is a wall within `reach`; and which ways are open.
local function enclosure(params: RaycastParams, at: Vector3, reach: number): (number, Vector3)
	local blocked, open = 0, Vector3.zero
	for i = 0, 7 do
		local angle = i * math.pi / 4
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		if workspace:Raycast(at + Vector3.yAxis * 2.5, way * reach, params) then
			blocked += 1
		else
			open += way
		end
	end
	return blocked, open
end

local function spread(list: { any }, count: number, apart: number): { any }
	local kept = {}
	for _, item in list do
		local near = false
		for _, other in kept do
			if (other.spot.position - item.spot.position).Magnitude < apart then
				near = true
				break
			end
		end
		if not near then
			table.insert(kept, item)
			if #kept >= count then
				break
			end
		end
	end
	return kept
end

-- What `find` works with; whoever asks often keeps its own.
function BotSpots.newPaths(): { [string]: Path }
	local function make(jumps: boolean): Path
		return PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5.5,
			AgentCanJump = jumps,
			WaypointSpacing = 4,
			Costs = { Jump = JUMP_COST },
		})
	end
	return { jumps = make(true), walks = make(false) }
end

-- The way from one point to another, or nil. It goes off ledges and up what a jump reaches; anything else it goes round.
-- A drop that hurts is the last resort. `level`: without any jumping, if it can be done. Yields.
function BotSpots.find(paths: { [string]: Path }, from: Vector3, to: Vector3, level: boolean?): { PathWaypoint }?
	local function compute(path: Path): { PathWaypoint }?
		local ok = pcall(path.ComputeAsync, path, from, to)
		return if ok and path.Status == Enum.PathStatus.Success then path:GetWaypoints() else nil
	end
	local round = if level then compute(paths.walks) else nil
	if round then
		return round
	end
	local way = compute(paths.jumps)
	if not way then
		return nil -- (walking finds nothing that this doesn't)
	end
	local highest, deepest = 0, 0
	for i = 2, #way do
		if way[i].Action == Enum.PathWaypointAction.Jump then
			local rise = way[i].Position.Y - way[i - 1].Position.Y
			highest, deepest = math.max(highest, rise), math.max(deepest, -rise)
		end
	end
	if highest <= CLIMB and deepest <= DROP then
		return way
	end
	return compute(paths.walks) or (if highest <= CLIMB then way else nil)
end

-- The points along that, or nil.
function BotSpots.route(from: Vector3, to: Vector3): { Vector3 }?
	local way = BotSpots.find(BotSpots.newPaths(), from, to)
	if not way then
		return nil
	end
	local list = {}
	for _, waypoint in way do
		table.insert(list, waypoint.Position)
	end
	return list
end

-- Walking back along `route` from its end, the first point at least `distance` from `center`.
local function backAlong(route: { Vector3 }, center: Vector3, distance: number): Vector3
	for i = #route, 1, -1 do
		if (route[i] - center).Magnitude >= distance then
			return route[i]
		end
	end
	return route[1]
end

-- A point on `route`, `distance` out from `center`.
function BotSpots.outAlong(route: { Vector3 }, center: Vector3, distance: number): Vector3
	return backAlong(route, center, distance)
end

-- The first barrier that `route` goes through, from the side it comes from. `known` keeps each, so that everyone waiting
-- at the same one shares its spots. `team`: only that team's barriers.
local function findGate(map: Instance, params: RaycastParams, route: { Vector3 }, known: { [string]: Gate }, team: string?): Gate?
	local walls = map:FindFirstChild("TeamWalls")
	local parts = {}
	for _, part in if walls then walls:GetDescendants() else {} do
		if part:IsA("BasePart") and part.Name ~= "Depth" and not (team and not part:FindFirstAncestor(team)) then
			table.insert(parts, part)
		end
	end
	local before = route[1]
	for i = 2, #route do
		local from, leg = route[i - 1], route[i] - route[i - 1]
		for step = 1, math.max(math.ceil(leg.Magnitude), 1) do
			local at = from + leg * step / math.max(math.ceil(leg.Magnitude), 1)
			for _, wall in parts do
				local inside = wall.CFrame:PointToObjectSpace(at + Vector3.yAxis * 2.5)
				local half = wall.Size / 2 + Vector3.one * 0.6
				if math.abs(inside.X) > half.X or math.abs(inside.Y) > half.Y or math.abs(inside.Z) > half.Z then
					continue
				end
				-- through its thin side: back the way it came
				local alongZ = wall.Size.Z < wall.Size.X
				local back = if alongZ then wall.CFrame.LookVector else wall.CFrame.RightVector
				local thick, width = if alongZ then wall.Size.Z else wall.Size.X, if alongZ then wall.Size.X else wall.Size.Z
				if back:Dot(before - wall.Position) < 0 then
					back = -back
				end
				local key = tostring(wall.Position) .. (if back:Dot(Vector3.new(1, 0, 0.5)) > 0 then "+" else "-")
				if known[key] then
					return known[key]
				end
				local side = Vector3.new(-back.Z, 0, back.X)
				local face = Vector3.new(wall.Position.X, at.Y, wall.Position.Z) + back * thick / 2
				local look = face - back * 30 + Vector3.yAxis * EYE
				local spots = {}
				for _, row in GATE_ROWS do
					for _, column in GATE_COLUMNS do
						local spot = floorAt(map, params, face + back * row + side * column * width, 4)
						if spot and clear(params, spot + Vector3.yAxis * EYE, face + back * 2 + Vector3.yAxis * EYE) then
							table.insert(spots, { position = spot, look = look })
						end
					end
				end
				if #spots == 0 then
					table.insert(spots, { position = before, look = look })
				end
				known[key] = { wall = wall, spots = spots }
				return known[key]
			end
			before = at
		end
	end
	return nil
end

-- Every way into each site, with spots to watch it from.
local function findEntries(map: Instance, params: RaycastParams, sites: { Site }, attackerSpawn: Vector3, defenderSpawn: Vector3)
	for _, site in sites do
		local starts = { { from = "Attackers", at = attackerSpawn }, { from = "Defenders", at = defenderSpawn } }
		for _, other in sites do
			if other ~= site then
				table.insert(starts, { from = other.name, at = other.center })
			end
		end
		for _, start in starts do
			local route = if start.from == "Attackers" then site.route else BotSpots.route(start.at, site.center)
			if not route then
				continue
			end
			local position = backAlong(route, site.center, CHOKE_DISTANCE)
			local same = false
			for _, entry in site.entries do
				same = same or (entry.position - position).Magnitude < 10 -- comes in the same way as another
			end
			if same then
				continue
			end
			local found = {}
			for i = 1, SAMPLES do
				local angle, reach = rng:NextNumber(0, math.pi * 2), rng:NextNumber(3, 34)
				local at = floorAt(map, params, site.center + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
				if i % 15 == 0 then
					task.wait()
				end
				local away = if at then (position - at).Magnitude else 0
				if at and away > 12 and away < 60 and clear(params, at + Vector3.yAxis * EYE, position + Vector3.yAxis * 3.5) then
					local blocked = enclosure(params, at, 4)
					local score = blocked * 3 - math.abs(away - 28) * 0.3
					table.insert(found, { score = score, spot = { position = at, look = position + Vector3.yAxis * 3.5 } })
				end
			end
			table.sort(found, function(a, b)
				return a.score > b.score
			end)
			local spots = {}
			for _, item in spread(found, 4, 7) do
				table.insert(spots, item.spot)
			end
			if #spots == 0 then
				table.insert(spots, { position = site.center, look = position + Vector3.yAxis * 3.5 })
			end
			table.insert(site.entries, { from = start.from, position = position, route = route, spots = spots })
		end
	end
end

local function long(route: { Vector3 }): number
	local sum = 0
	for i = 2, #route do
		sum += (route[i] - route[i - 1]).Magnitude
	end
	return sum
end

-- If `way` comes into `site` somewhere else than its shortest way does: other places to watch it from.
local function findHolds(map: Instance, params: RaycastParams, site: Site, way: Site)
	if (way.choke - site.choke).Magnitude <= 10 then
		return
	end
	local look = way.choke + Vector3.yAxis * 3.5
	local found = {}
	for i = 1, SAMPLES do
		local angle = rng:NextNumber(0, math.pi * 2)
		local reach = rng:NextNumber(4, math.max(site.part.Size.X, site.part.Size.Z) / 2 + 20)
		local at = floorAt(map, params, site.center + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
		if i % 15 == 0 then
			task.wait()
		end
		local away = if at then (way.choke - at).Magnitude else 0
		if at and away > 14 and away < 75 and clear(params, at + Vector3.yAxis * EYE, look) then
			local blocked = enclosure(params, at, 4)
			local score = -(at - site.center).Magnitude * 0.5 + blocked * 3 - math.abs(away - 35) * 0.3
			table.insert(found, { score = score, spot = { position = at, look = look } })
		end
	end
	table.sort(found, function(a, b)
		return a.score > b.score
	end)
	local holds = {}
	for _, item in spread(found, 4, 8) do
		table.insert(holds, item.spot)
	end
	if #holds > 0 then
		way.holds = holds
	end
end

-- The other ways attackers can come into `site`: through each of their barriers its shortest way doesn't go through.
local function findWays(map: Instance, params: RaycastParams, site: Site, attackerSpawn: Vector3, known: { [string]: Gate })
	local walls = map:FindFirstChild("TeamWalls")
	local theirs = walls and walls:FindFirstChild("Attacker")
	for _, wall in if theirs and site.gate then theirs:GetChildren() else {} do
		if not wall:IsA("BasePart") or wall == (site.gate :: Gate).wall then
			continue
		end
		local through = if wall.Size.Z < wall.Size.X then wall.CFrame.LookVector else wall.CFrame.RightVector
		if through:Dot(attackerSpawn - wall.Position) > 0 then
			through = -through
		end
		local foot = Vector3.new(wall.Position.X, wall.Position.Y - wall.Size.Y / 2 + 4, wall.Position.Z)
		local beyond = floorAt(map, params, foot + through * (math.min(wall.Size.X, wall.Size.Z) / 2 + 6), 4)
		local route = beyond and BotSpots.route(attackerSpawn, beyond)
		local rest = beyond and BotSpots.route(beyond, site.center)
		local gate = route and findGate(map, params, route, known, "Attacker")
		if not route or not rest or not gate or gate.wall ~= wall or findGate(map, params, rest, known, "Attacker") then
			continue -- no way through it, or only by coming back through another
		end
		table.move(rest, 2, #rest, #route + 1, route)
		if long(route) > long(site.route) * WAY_LONGEST then
			continue
		end
		local way = table.clone(site)
		way.route, way.gate = route, gate
		way.choke = backAlong(route, site.center, CHOKE_DISTANCE)
		way.staging = backAlong(route, site.center, STAGING_DISTANCE)
		findHolds(map, params, site, way)
		table.insert(site.ways, way)
	end
end

-- Where mid is, on its floor, or nil on a map without one that is any use: with one site, too close to a site or a spawn,
-- or somewhere that can't be walked to from both ends.
local function findMid(map: Instance, params: RaycastParams, sites: { Site }, attackerSpawn: Vector3, defenderSpawn: Vector3): Vector3?
	if #sites < 2 then
		return nil
	end
	local callouts = map:FindFirstChild("Callouts")
	local marked = callouts and callouts:FindFirstChild("Mid")
	local about: Vector3? = if marked and marked:IsA("BasePart") then marked.Position else nil
	if not about then
		local between = BotSpots.route(attackerSpawn, defenderSpawn)
		if not between then
			return nil
		end
		local gone, half = 0, long(between) / 2
		for i = 2, #between do
			gone += (between[i] - between[i - 1]).Magnitude
			if gone >= half then
				about = between[i]
				break
			end
		end
	end
	if not about then
		return nil
	end
	-- (there may be something standing right on it)
	local mid: Vector3? = floorAt(map, params, about, 6)
	for _, reach in { 5, 9 } do
		for i = 0, 7 do
			local angle = i * math.pi / 4
			mid = mid or floorAt(map, params, about + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach, 6)
		end
	end
	if not mid then
		return nil
	end
	local apart = { attackerSpawn, defenderSpawn }
	for _, site in sites do
		table.insert(apart, site.center)
	end
	for _, other in apart do
		if (other - mid).Magnitude < MID_APART then
			return nil
		end
	end
	return if BotSpots.route(defenderSpawn, mid) then mid else nil
end

-- The way into `site` through mid (`toMid`: from the attackers' spawn), if it isn't too far round or across another site.
local function findMidWay(map: Instance, params: RaycastParams, site: Site, sites: { Site }, mid: Vector3, toMid: { Vector3 }, known: { [string]: Gate })
	local rest = BotSpots.route(mid, site.center)
	if not rest then
		return
	end
	local route = table.clone(toMid)
	table.move(rest, 2, #rest, #route + 1, route)
	if long(route) > long(site.route) * MID_LONGEST then
		return
	end
	for _, other in sites do
		for _, point in if other ~= site then route else {} do
			if (point - other.center).Magnitude < CHOKE_DISTANCE then
				return
			end
		end
	end
	local way = table.clone(site)
	way.route, way.via = route, mid
	way.gate = findGate(map, params, toMid, known, "Attacker")
	-- (never back before mid: they would go there without passing it)
	way.choke = backAlong(rest, site.center, CHOKE_DISTANCE)
	way.staging = backAlong(rest, site.center, STAGING_DISTANCE)
	findHolds(map, params, site, way)
	site.midWay = way
end

-- Everywhere the attackers can come into `site` from: their own ways first, then through the other sites.
local function waysIn(site: Site): { Vector3 }
	local list = {}
	local function add(at: Vector3)
		for _, other in list do
			if (other - at).Magnitude < 10 then
				return
			end
		end
		table.insert(list, at)
	end
	for _, way in site.ways do
		add(way.choke)
	end
	if site.midWay then
		add(site.midWay.choke)
	end
	for _, entry in site.entries do
		if entry.from ~= "Defenders" then
			add(entry.position)
		end
	end
	return list
end

-- Which of `ways` can be seen from `at` with eyes `height` up, as points to look at.
local function seenFrom(params: RaycastParams, at: Vector3, height: number, ways: { Vector3 }): { Vector3 }
	local list = {}
	for _, way in ways do
		local away = (way - at).Magnitude
		local look = way + Vector3.yAxis * 3.5
		if away > 12 and away < 75 and clear(params, at + Vector3.yAxis * height, look) then
			table.insert(list, look)
		end
	end
	return list
end

-- Places to defend `site` from: spread out all over it, on top of things too, with some for each way in.
local function findWatches(map: Instance, params: RaycastParams, site: Site, defenderSpawn: Vector3, known: { [string]: Gate })
	local ways = waysIn(site)
	local found: { [number]: { any } } = {}
	for index in ways do
		found[index] = {}
	end
	local radius = math.max(site.part.Size.X, site.part.Size.Z) / 2 + 26
	for i = 1, WATCH_SAMPLES do
		if i % 15 == 0 then
			task.wait()
		end
		local angle, reach = rng:NextNumber(0, math.pi * 2), radius * math.sqrt(rng:NextNumber())
		local at = floorAt(map, params, site.center + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
		local looks = if at then seenFrom(params, at, EYE, ways) else {}
		if not at or #looks == 0 then
			continue
		end
		local low = clear(params, at + Vector3.yAxis * (EYE - 1.3), looks[1])
		local blocked = enclosure(params, at, 4)
		-- something beside it is good, but mostly luck: it is meant to be hard to guess
		local score = math.min(blocked, 4) * 1.5 + rng:NextNumber(0, 6)
		for index, way in ways do
			if (way + Vector3.yAxis * 3.5 - looks[1]).Magnitude < 0.1 then
				table.insert(found[index], { score = score, spot = { position = at, look = looks[1], looks = looks, low = low } })
			end
		end
	end
	local paths = BotSpots.newPaths()
	-- the ways in their own side goes by anyway to get here can't be kept clear of
	local open = table.clone(ways)
	for _, point in BotSpots.route(defenderSpawn, site.center) or {} do
		for i = #open, 1, -1 do
			if (point - open[i]).Magnitude < 7 then
				table.remove(open, i)
			end
		end
	end
	-- on the attackers' way, before they come in
	local function theirs(at: Vector3): boolean
		for _, way in site.ways do
			for _, point in way.route do
				if (point - way.choke).Magnitude < 0.1 then
					break
				elseif (point - at).Magnitude < 10 then
					return true
				end
			end
		end
		return false
	end
	local each = math.max(math.ceil(WATCHES / #ways), 5)
	for _, list in found do
		table.sort(list, function(a, b)
			return a.score > b.score
		end)
		local kept = 0
		for _, item in spread(list, each * 2, 6) do
			if theirs(item.spot.position) then
				continue
			end
			local way = BotSpots.find(paths, defenderSpawn, item.spot.position)
			local safe, route = way ~= nil, {}
			for _, waypoint in way or {} do
				table.insert(route, waypoint.Position)
				for _, from in open do
					safe = safe and (waypoint.Position - from).Magnitude > 7 -- not out past where they come in
				end
			end
			if safe then
				item.spot.gate = findGate(map, params, route, known)
				table.insert(site.watches, item.spot)
				kept += 1
				if kept >= each then
					break
				end
			end
		end
	end
	-- hiding in a corner: facing a way in, if it can see any
	for _, corner in site.corners do
		local looks = seenFrom(params, corner.position, EYE - 1.3, ways)
		if #looks > 0 then
			corner.look, corner.looks = looks[1], looks
		end
	end
end

-- The defenders' barriers to watch from `at` (on the floor) in the buy phase: the ones it can see, the nearest first, or
-- just the nearest if it can't see any. Ones that attackers come through on their way to `site` count as nearer.
local function barriersFrom(map: Instance, params: RaycastParams, at: Vector3, site: Site?): ({ Vector3 }, boolean)
	local walls = map:FindFirstChild("TeamWalls")
	local ours = walls and walls:FindFirstChild("Defender")
	local eye = at + Vector3.yAxis * EYE
	local seen, hidden = {}, {}
	for _, wall in if ours then ours:GetDescendants() else {} do
		if not wall:IsA("BasePart") or wall.Name == "Depth" then
			continue
		end
		local foot = wall.Position - Vector3.yAxis * (wall.Size.Y / 2)
		local middle = Vector3.new(foot.X, math.max(foot.Y, at.Y - 2) + EYE, foot.Z)
		local across = if wall.Size.Z < wall.Size.X then wall.CFrame.RightVector * wall.Size.X else wall.CFrame.LookVector * wall.Size.Z
		local look = nil
		for _, share in { 0, -0.35, 0.35 } do
			if clear(params, eye, middle + across * share) then
				look = middle + across * share
				break
			end
		end
		local score = (middle - eye).Magnitude
		for _, way in if site then site.ways else {} do
			for _, point in way.route do
				if (Vector3.new(point.X, 0, point.Z) - Vector3.new(foot.X, 0, foot.Z)).Magnitude < across.Magnitude / 2 + 2 and math.abs(point.Y - foot.Y) < 8 then
					score -= 25
					break
				end
			end
		end
		table.insert(if look and score < BARRIER_SEEN then seen else hidden, { score = score, look = look or middle })
	end
	local list = if #seen > 0 then seen else hidden
	table.sort(list, function(a, b)
		return a.score < b.score
	end)
	local looks = {}
	for i = 1, math.min(#list, if #seen > 0 then BARRIERS else 1) do
		table.insert(looks, list[i].look)
	end
	return looks, #seen > 0
end

local function study(map: Instance): Layout?
	local floor = map:FindFirstChild("Floor")
	local spawns = map:FindFirstChild("Spawns")
	local attackerPart = spawns and spawns:FindFirstChild("AttackerSpawn") :: BasePart?
	local defenderPart = spawns and spawns:FindFirstChild("DefenderSpawn") :: BasePart?
	if not floor or not attackerPart or not defenderPart then
		return nil
	end
	local walls = map:FindFirstChild("TeamWalls")
	for _, part in if walls then walls:GetDescendants() else {} do
		if part:IsA("BasePart") and not part:FindFirstChildOfClass("PathfindingModifier") then
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = part
		end
	end
	local params = mapParams(map)
	local attackerSpawn = attackerPart.Position + Vector3.yAxis * (attackerPart.Size.Y / 2)
	local defenderSpawn = defenderPart.Position + Vector3.yAxis * (defenderPart.Size.Y / 2)
	-- `part` only needs a Size: mid has no part of its own that is as big as it is
	local function read(name: string, part: any, center: Vector3, route: { Vector3 }): Site
		local choke = backAlong(route, center, CHOKE_DISTANCE)
		local staging = backAlong(route, center, STAGING_DISTANCE)
		local site: Site = {
			name = name,
			part = part,
			center = center,
			choke = choke,
			staging = staging,
			route = route,
			holds = {},
			corners = {},
			watches = {},
			posts = {},
			entries = {},
			ways = {},
		}
		local holds, corners, posts = {}, {}, {}
		local siteRadius = math.max(part.Size.X, part.Size.Z) / 2
		for i = 1, SAMPLES do
			local angle = rng:NextNumber(0, math.pi * 2)
			local reach = rng:NextNumber(4, siteRadius + 30)
			local at = floorAt(map, params, center + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
			if i % 15 == 0 then
				task.wait()
			end
			if not at then
				continue
			end
			local eye = at + Vector3.yAxis * EYE
			local toChoke = (choke - at).Magnitude
			local blocked, open = enclosure(params, at, 4)
			-- a hold: sees the choke from a fair way back, near the site, with cover close by
			if toChoke > 14 and toChoke < 75 and clear(params, eye, choke + Vector3.yAxis * 3.5) then
				local score = -(at - center).Magnitude * 0.5 + blocked * 3 - math.abs(toChoke - 35) * 0.3
				table.insert(holds, { score = score, spot = { position = at, look = choke + Vector3.yAxis * 3.5 } })
			end
			-- a corner: walls on at least three of the eight ways, still looking out somewhere
			if blocked >= 3 and blocked <= 6 and open.Magnitude > 0.1 then
				local look = at + Vector3.yAxis * EYE + open.Unit * 30
				table.insert(corners, { score = blocked * 2 - (at - center).Magnitude * 0.2, spot = { position = at, look = look } })
			end
			-- a post: watches the middle of the site from a little way off
			local toCenter = (center - at).Magnitude
			if toCenter > 10 and toCenter < 40 and clear(params, eye, center + Vector3.yAxis * 1.5) then
				table.insert(posts, { score = blocked * 2 - math.abs(toCenter - 22) * 0.3, spot = { position = at, look = center + Vector3.yAxis * 1.5 } })
			end
		end
		for _, list in { holds, corners, posts } do
			table.sort(list, function(a, b)
				return a.score > b.score
			end)
		end
		for _, item in spread(holds, 6, 8) do
			table.insert(site.holds, item.spot)
		end
		for _, item in spread(corners, 4, 6) do
			table.insert(site.corners, item.spot)
		end
		for _, item in spread(posts, 6, 7) do
			table.insert(site.posts, item.spot)
		end
		-- always somewhere to go, even on an odd map
		if #site.holds == 0 then
			table.insert(site.holds, { position = center, look = choke + Vector3.yAxis * 3.5 })
		end
		if #site.posts == 0 then
			table.insert(site.posts, { position = choke, look = center })
		end
		if #site.corners == 0 then
			site.corners = table.clone(site.holds)
		end
		return site
	end
	local sites: { Site } = {}
	for _, part in floor:GetChildren() do
		local letter = part.Name:match("^(.-)%s*Site$")
		if not part:IsA("BasePart") or not letter or letter == "" then
			continue
		end
		local center = floorAt(map, params, part.Position, part.Size.Y / 2 + 6) or part.Position
		table.insert(sites, read(letter:upper(), part, center, BotSpots.route(attackerSpawn, center) or { attackerSpawn, center }))
	end
	if #sites == 0 then
		return nil
	end
	findEntries(map, params, sites, attackerSpawn, defenderSpawn)
	local known: { [string]: Gate } = {}
	local at = findMid(map, params, sites, attackerSpawn, defenderSpawn)
	local toMid = if at then BotSpots.route(attackerSpawn, at) else nil
	local mid = if at and toMid then read("Mid", { Size = MID_SIZE }, at, toMid) else nil
	local all = table.clone(sites)
	if mid then
		table.insert(all, mid)
	end
	for _, site in all do
		site.gate = findGate(map, params, site.route, known)
		table.insert(site.ways, site)
		if site ~= mid then
			findWays(map, params, site, attackerSpawn, known)
			if at and toMid then
				findMidWay(map, params, site, sites, at, toMid, known)
			end
		end
		local lists = { site.corners }
		for _, way in site.ways do
			if not table.find(lists, way.holds) then
				table.insert(lists, way.holds)
			end
		end
		for _, list in lists do
			for _, spot in list do
				local route = BotSpots.route(defenderSpawn, spot.position)
				spot.gate = route and findGate(map, params, route, known)
			end
		end
	end
	local reading = #all -- all at once: most of it is waiting for paths
	for _, site in all do
		task.spawn(function()
			local ok, problem = pcall(findWatches, map, params, site, defenderSpawn, known)
			if not ok then
				warn("BotSpots:", problem)
			end
			reading -= 1
		end)
	end
	while reading > 0 do
		task.wait()
	end
	for _, site in all do
		local lists = { site.watches, site.corners }
		for _, way in site.ways do
			table.insert(lists, way.holds)
		end
		for _, list in lists do
			for _, spot in list do
				if spot.waiting then
					continue -- (in another list too)
				end
				local looks, sees = barriersFrom(map, params, spot.position, site)
				spot.sees = sees
				if #looks > 0 then
					spot.waiting = { position = spot.position, look = looks[1], looks = looks }
				end
			end
		end
	end
	return {
		map = map,
		sites = sites,
		mid = mid,
		attackerSpawn = attackerSpawn,
		defenderSpawn = defenderSpawn,
		spawnLook = barriersFrom(map, params, defenderSpawn)[1],
	}
end

-- The current map's layout, or nil while it is still being read (it starts on the first ask) or has no sites.
function BotSpots.get(): Layout?
	local map = CurrentMap.get()
	if not map then
		return nil
	end
	if layout and layout.map == map then
		return layout
	end
	if not building then
		building = true
		task.spawn(function()
			local ok, result = pcall(study, map)
			if ok then
				layout = result
			else
				warn("BotSpots:", result)
			end
			building = false
		end)
	end
	return nil
end

-- The site nearest a point.
function BotSpots.nearestSite(at: Vector3): Site?
	local found = BotSpots.get()
	local best, bestDistance = nil, math.huge
	for _, site in if found then found.sites else {} do
		local distance = (site.center - at).Magnitude
		if distance < bestDistance then
			best, bestDistance = site, distance
		end
	end
	return best
end

return BotSpots
