-- The wind: which way it blows, in gusts that go over the map, and what it moves: the clouds, and the plants, which also
-- bend away from whoever walks into them, shake and rustle. Only on our own screen, but everyone has the same wind.
-- A map can say what wind it has: an attribute "Wind" (a Vector3, studs/second), and "Clouds" (0 to 1, how much of the sky).
-- What moves is every mesh in the map whose name ends in Leaf or Bloom, or that has the attribute Foliage, once it has been
-- taken apart into plants (Shared/FoliageParts).
-- Only the plants near enough to be seen moving are looked at (Shared/Octree finds them, and those someone is in). A mesh none
-- of whose plants are is drawn whole, as it was made: one mesh costs far less to draw than its plants one by one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local FoliageParts = require(Shared:WaitForChild("FoliageParts"))
local Octree = require(Shared:WaitForChild("Octree"))

local BREEZE = Vector3.new(11, 0, 6) -- studs/second
local STORM = Vector3.new(17, 0, -26) -- on a map with a storm: the way its rain falls (StormController)
local GUST = 90 -- studs from one gust to the next
local GUST_SPEED = 2.2 -- times the wind's own, how fast they go by
local CLOUD_SPEED = 3 -- times the wind down here, as it blows up there
local CLOUDS = { Cover = 0.55, Density = 0.35, Color = Color3.fromRGB(255, 250, 244) }

local WIDEST = 150 -- studs: a bigger mesh is the land around the map, which is left as it is
local NEAR = 170 -- studs from the camera: plants further off keep still, and so do small ones:
local SMALL, SMALL_MORE = 30, 20 -- studs from the camera, and that many more for each stud of their height
local CALM = 0.2 -- of how near a plant has to be: over the last of it, it comes to rest, so it isn't seen to stop
local WHOLE_AFTER = 1 -- seconds after the last of its plants came to rest that a mesh is drawn whole again
local LEAN = 0.0042 -- how far the wind bends a plant (radians, for each stud/second); a tall one less
local TALL = 9 -- studs
local BEND = 2.6 -- studs the top of a plant moves at most for someone in it
local MOST = 0.4 -- radians: nor does it bend further than this
local LIFT = 0.5 -- studs: nor so far that a side of it comes off the ground, or goes under it, by more than this
local BODY = 1.1 -- studs from the middle of a body to its side
local STAND = 3 -- studs from the middle of a body to its feet, and to its head
local RUSTLE_EVERY = 0.45 -- seconds, for each one who moves in plants
local STILL = 2.5 -- studs/second: someone slower than this makes no sound
local RUN = 16 -- studs/second: as loud as it gets
local BIG = 8 -- studs across: a plant that sounds like one with big leaves

local ROOTED = 1.5 -- studs: with the ground this near under it, a plant grows out of it

local rng = Random.new()
local ground = RaycastParams.new()

-- A mesh of the map, and the plants it was taken apart into: one or the other is drawn.
type Bed = {
	source: MeshPart,
	clear: number, -- how see-through the mesh was made
	plants: { Plant },
	apart: boolean, -- whether its plants are drawn
	movedAt: number, -- os.clock() when any of them last moved
}
type Walker = { body: Model, at: Vector3, velocity: Vector3 }
type Plant = {
	bed: Bed,
	part: MeshPart,
	foot: CFrame, -- what it turns about: where it grows out of the ground, or the heart of a crown or of a plant that hangs
	rest: CFrame, -- the part from there
	still: CFrame, -- the part, unbent
	place: Vector3,
	height: number,
	near: number, -- studs from the camera to its middle: it moves up to there
	most: number, -- radians: how far someone in it bends it
	reach: number, -- from `place`, how far its leaves go
	slices: { [number]: FoliageParts.Slice },
	turn: CFrame, -- of the mesh it came out of, and `middle` is the part's as it stands still
	middle: Vector3,
	bottom: number,
	lean: Vector3, -- how far it is bent, and which way: radians
	speed: Vector3,
	phase: number,
	touched: boolean,
	step: number, -- the last one (`count`) it moved in
	walkers: { Walker }, -- who may be in it, as of `walkersStep`
	walkersStep: number,
	gone: boolean,
}

local seen = Octree.new() -- every plant, as far as it is seen moving
local touching = Octree.new() -- and as far as a body can be from it and still touch it
local beds: { [MeshPart]: Bed } = {}
local queue: { MeshPart } = {}
local folder: Folder
local clouds: Clouds? = nil
local wind = BREEZE

local WindController = {}

-- The wind at a place now, in studs/second: it comes in gusts, one after another along its way.
function WindController.at(place: Vector3): Vector3
	local pace = wind.Magnitude
	if pace < 0.01 then
		return Vector3.zero
	end
	local along = place:Dot(wind / pace) - (workspace:GetServerTimeNow() % 86400) * pace * GUST_SPEED
	local across = place:Dot(Vector3.yAxis:Cross(wind / pace))
	local gust = math.noise(along / GUST, across / (GUST * 1.5), 7.3) -- about -0.5 to 0.5
	return wind * math.clamp(0.75 + gust * 1.3, 0.15, 1.6)
end

local function isFoliage(item: Instance): boolean
	return item:IsA("MeshPart")
		and (string.match(item.Name, "Leaf$") ~= nil or string.match(item.Name, "Bloom$") ~= nil or item:GetAttribute("Foliage") == true)
		and math.max(item.Size.X, item.Size.Z) <= WIDEST
end

-- Whether there is ground just under this place.
local function rooted(place: Vector3): boolean
	return workspace:Raycast(place + Vector3.yAxis * ROOTED, Vector3.yAxis * -2 * ROOTED, ground) ~= nil
end

local function plantOut(source: MeshPart)
	local kinds = FoliageParts.of(source, function(at: Vector3)
		return rooted(source.CFrame * at)
	end)
	if not kinds or beds[source] or not source:IsDescendantOf(workspace) then
		return
	end
	local bed: Bed = { source = source, clear = source.Transparency, plants = {}, apart = false, movedAt = 0 }
	for _, kind in kinds do
		local part = kind.part:Clone()
		local rest = source.CFrame * CFrame.new(kind.at)
		local lowest = kind.slices[0]
		local foot = rest * Vector3.new((lowest.low.X + lowest.high.X) / 2, -kind.size.Y / 2, (lowest.low.Z + lowest.high.Z) / 2)
		if not rooted(foot) then
			foot = rest * kind.heart
		end
		local height = math.max(kind.size.Y, 1)
		local reach = kind.size.Magnitude / 2 + (rest.Position - foot).Magnitude
		local plant: Plant = {
			bed = bed,
			part = part,
			foot = CFrame.new(foot),
			rest = CFrame.new(foot):ToObjectSpace(rest),
			still = rest,
			place = foot,
			height = height,
			near = math.min(NEAR, SMALL + SMALL_MORE * height) + reach,
			most = math.min(BEND / height, LIFT / (math.max(kind.size.X, kind.size.Z) / 2), MOST),
			reach = reach,
			slices = kind.slices,
			turn = rest.Rotation,
			middle = rest.Position,
			bottom = rest.Position.Y - kind.size.Y / 2,
			lean = Vector3.zero,
			speed = Vector3.zero,
			phase = rng:NextNumber(0, 2 * math.pi),
			touched = false,
			step = 0,
			walkers = {},
			walkersStep = 0,
			gone = false,
		}
		part.CFrame = rest
		part.Transparency = 1 -- until one of them moves
		part.Parent = folder
		table.insert(bed.plants, plant)
		seen:insert(plant, plant.middle, plant.near)
		-- (as far up and down as a body goes, to the end of the slice it ends in: pushOf)
		touching:insert(plant, plant.middle, reach + BODY * 2 + STAND + FoliageParts.Slice)
	end
	beds[source] = bed
end

-- Draws a mesh as its plants, or whole.
local function drawApart(bed: Bed, apart: boolean)
	bed.apart = apart
	bed.source.Transparency = if apart then 1 else bed.clear
	for _, plant in bed.plants do
		plant.part.Transparency = if apart then bed.clear else 1
	end
end

local function takeUp(source: Instance)
	local bed = beds[source :: any]
	if not bed then
		return
	end
	beds[source :: any] = nil
	bed.source.Transparency = bed.clear -- (it may stream in again)
	for _, plant in bed.plants do
		plant.gone = true
		seen:remove(plant)
		touching:remove(plant)
		plant.part:Destroy()
	end
end

-- Which way someone at `at` pushes the plant (0 to 1 long, 1 when they are right in the middle of it), or nil if they don't
-- touch it: they have to be where it has leaves, so nothing happens under a palm.
local function pushOf(plant: Plant, at: Vector3): Vector3?
	local from = at - plant.middle
	if Vector3.new(from.X, 0, from.Z).Magnitude > plant.reach + BODY then
		return nil
	end
	from = plant.turn:Inverse() * from
	local first = (at.Y - STAND - plant.bottom) // FoliageParts.Slice
	local last = (at.Y + STAND - plant.bottom) // FoliageParts.Slice
	for layer = first, last do
		local slice = plant.slices[layer]
		if not slice then
			continue
		end
		local middle, half = (slice.low + slice.high) / 2, (slice.high - slice.low) / 2
		local x, z = (middle.X - from.X) / (half.X + BODY), (middle.Z - from.Z) / (half.Z + BODY)
		local away = math.sqrt(x * x + z * z) -- 1 at its edge
		if away < 1 then
			local way = plant.turn * Vector3.new(middle.X - from.X, 0, middle.Z - from.Z)
			way = if way.Magnitude > 0.05 then way.Unit else Vector3.xAxis
			return way * (1 - away)
		end
	end
	return nil
end

local NOBODY: { Walker } = {}
local lastAt: { [Model]: Vector3 } = {}
local rustleAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- os.clock() from which they may sound again

local function rustle(plant: Plant, walker: Walker, pace: number)
	local now = os.clock()
	if pace < STILL or now < (rustleAt[walker.body] or 0) then
		return
	end
	rustleAt[walker.body] = now + RUSTLE_EVERY * rng:NextNumber(0.85, 1.3)
	local size = plant.part.Size
	Audio.play(
		if math.max(size.X, size.Z) > BIG then "LeafShakeBig" else "LeafShake",
		Vector3.new(walker.at.X, math.max(walker.at.Y, plant.bottom), walker.at.Z),
		{ Volume = math.clamp(pace / RUN, 0.25, 1) }
	)
end

-- Everyone near enough to matter, and how fast they go (puppets are only moved, so they have no speed of their own).
local function walkers(eye: Vector3, dt: number): { Walker }
	local list: { Walker } = {}
	local now: { [Model]: Vector3 } = {}
	for _, body in Bodies.all() do
		local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - eye).Magnitude > NEAR then
			continue
		end
		local at = root.Position
		local before = lastAt[body] or at
		now[body] = at
		table.insert(list, { body = body, at = at, velocity = (at - before) / math.max(dt, 1e-3) })
	end
	lastAt = now
	return list
end

local parts: { BasePart } = {}
local places: { CFrame } = {}
local moving: { Plant }, moved: { Plant } = {}, {} -- the plants that move now, and those that did the step before
local found: { Plant } = {}
local count = 0 -- steps so far

local function step(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	local now = os.clock()
	count += 1
	moving, moved = moved, moving
	table.clear(moving)
	seen:reaching(eye, moving)
	for _, walker in walkers(eye, dt) do
		table.clear(found)
		for _, plant in touching:reaching(walker.at, found) :: { Plant } do
			if plant.walkersStep ~= count then
				plant.walkersStep = count
				table.clear(plant.walkers)
			end
			table.insert(plant.walkers, walker)
		end
	end
	table.clear(parts)
	table.clear(places)
	local slow = math.min(dt, 1 / 15)
	local steps = math.ceil(slow * 60)
	for _, plant in moving do
		plant.step = count
		plant.bed.movedAt = now
		-- the wind: it leans with it, and flutters more the harder it blows
		local blow = WindController.at(plant.place)
		local soft = LEAN * math.min(1, math.sqrt(TALL / plant.height))
		local flutter = math.sin(now * 3.1 + plant.phase) * 0.35 + math.sin(now * 5.3 + plant.phase * 2) * 0.2
		local goal = blow * soft * (1 + flutter) + Vector3.yAxis:Cross(blow) * soft * 0.3 * math.sin(now * 2.3 + plant.phase * 3)
		-- whoever is in it
		local most = plant.most
		local touched = false
		for _, walker in if plant.walkersStep == count then plant.walkers else NOBODY do
			local push = pushOf(plant, walker.at)
			if push then
				local pace = Vector3.new(walker.velocity.X, 0, walker.velocity.Z).Magnitude
				goal += push.Unit * most * (0.35 + 0.65 * push.Magnitude)
				if not plant.touched then
					plant.speed += push.Unit * most * math.clamp(pace / RUN, 0.2, 1) * 9
				end
				if pace > STILL then -- the leaves shake as they are brushed past
					local shake = most * math.clamp(pace / RUN, 0, 1) * 60 * slow
					plant.speed += Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * shake
				end
				touched = true
				rustle(plant, walker, pace)
			end
		end
		plant.touched = touched
		goal *= math.clamp((plant.near - (plant.middle - eye).Magnitude) / (plant.near * CALM), 0, 1)
		-- it swings there and back until it is still, a tall one slower
		local swing = 13 * math.clamp(math.sqrt(4 / plant.height), 0.4, 1.2)
		for _ = 1, steps do
			local part = slow / steps
			plant.speed += ((goal - plant.lean) * swing * swing - plant.speed * swing * 0.35) * part
			plant.lean += plant.speed * part
		end
		local angle = plant.lean.Magnitude
		if angle > MOST then
			plant.lean *= MOST / angle
			angle = MOST
		end
		local turn = if angle > 1e-5 then CFrame.fromAxisAngle(Vector3.yAxis:Cross(plant.lean / angle), angle) else CFrame.identity
		table.insert(parts, plant.part)
		table.insert(places, plant.foot * turn * plant.rest)
	end
	for _, plant in moved do -- those we have left behind stand up straight again
		if plant.step ~= count and not plant.gone then
			plant.lean, plant.speed, plant.touched = Vector3.zero, Vector3.zero, false
			table.insert(parts, plant.part)
			table.insert(places, plant.still)
		end
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	for _, bed in beds do
		local apart = bed.movedAt == now or (bed.apart and now - bed.movedAt < WHOLE_AFTER)
		if apart ~= bed.apart then
			drawApart(bed, apart)
		end
	end
	workspace.GlobalWind = WindController.at(eye) * CLOUD_SPEED
end

-- What wind and clouds the map has.
local function setWeather(map: Instance)
	local storm = map:GetAttribute("Weather") == "Storm"
	local own = map:GetAttribute("Wind")
	wind = if typeof(own) == "Vector3" then Vector3.new(own.X, 0, own.Z) elseif storm then STORM else BREEZE
	if clouds then
		clouds:Destroy()
		clouds = nil
	end
	if storm or workspace.Terrain:FindFirstChildOfClass("Clouds") then
		return -- (a storm brings its own)
	end
	local cover = map:GetAttribute("Clouds")
	local new = Instance.new("Clouds")
	new.Cover = if type(cover) == "number" then cover else CLOUDS.Cover
	new.Density, new.Color = CLOUDS.Density, CLOUDS.Color
	new.Parent = workspace.Terrain
	clouds = new
end

function WindController.start(_self)
	folder = Instance.new("Folder")
	folder.Name = "WindFoliage"
	folder.Parent = workspace
	local holder = workspace:WaitForChild("CurrentMap")
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { holder }
	local function add(item: Instance)
		if isFoliage(item) then
			table.insert(queue, item :: MeshPart)
		end
	end
	setWeather(CurrentMap.wait())
	holder.ChildAdded:Connect(setWeather)
	holder.DescendantAdded:Connect(add) -- (the map streams in, and out again)
	holder.DescendantRemoving:Connect(takeUp)
	for _, item in holder:GetDescendants() do
		add(item)
	end
	RunService.PreRender:Connect(step)
	while true do -- one at a time: it takes memory
		local source = table.remove(queue, 1)
		if source and source:IsDescendantOf(workspace) then
			plantOut(source)
		else
			task.wait(0.2)
		end
	end
end

return WindController
