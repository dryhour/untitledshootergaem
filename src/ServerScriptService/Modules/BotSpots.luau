-- Reads the map for the bots (BotService), once per map: the bomb sites, each team's spawn, the way attackers
-- come into each site (its choke, and a staging point further out to gather at), and spots around each site:
--   holds:   where a defender can stand and watch the choke, with something behind them
--   corners: tucked-in spots, walls on two sides, for hiding and waiting (rat tactics)
--   posts:   where an attacker can watch the planted bomb from
--   entries: the ways into it (from each spawn and each other site), with spots that watch each
-- TeamWalls get a PathfindingModifier so paths go through them (they are only up in the buy phase).
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

export type Spot = { position: Vector3, look: Vector3 } -- where to stand (on the floor), and the point to watch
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
	posts: { Spot },
	entries: { Entry },
}
export type Layout = {
	map: Instance,
	sites: { Site },
	attackerSpawn: Vector3,
	defenderSpawn: Vector3,
}

local CHOKE_DISTANCE = 26 -- studs from a site's middle, back along the way in
local STAGING_DISTANCE = 55
local EYE = 4.5 -- from the floor to a standing head
local SAMPLES = 90

local BotSpots = {}

local rng = Random.new()
local layout: Layout? = nil
local building = false

local function mapParams(map: Instance): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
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
	overlap.FilterDescendantsInstances = { map }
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

-- A path's waypoints from one point to another, or nil.
function BotSpots.route(from: Vector3, to: Vector3): { Vector3 }?
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5.5, AgentCanJump = true, WaypointSpacing = 4 })
	local ok = pcall(path.ComputeAsync, path, from, to)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local list = {}
	for _, waypoint in path:GetWaypoints() do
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
	local sites: { Site } = {}
	for _, part in floor:GetChildren() do
		local letter = part.Name:match("^(.-)%s*Site$")
		if not part:IsA("BasePart") or not letter or letter == "" then
			continue
		end
		local center = floorAt(map, params, part.Position, part.Size.Y / 2 + 6) or part.Position
		local route = BotSpots.route(attackerSpawn, center) or { attackerSpawn, center }
		local choke = backAlong(route, center, CHOKE_DISTANCE)
		local staging = backAlong(route, center, STAGING_DISTANCE)
		local site: Site = {
			name = letter:upper(),
			part = part,
			center = center,
			choke = choke,
			staging = staging,
			route = route,
			holds = {},
			corners = {},
			posts = {},
			entries = {},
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
		table.insert(sites, site)
	end
	if #sites == 0 then
		return nil
	end
	findEntries(map, params, sites, attackerSpawn, defenderSpawn)
	return { map = map, sites = sites, attackerSpawn = attackerSpawn, defenderSpawn = defenderSpawn }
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
