-- What the Flame Wall and the Water Wall look like, and what everyone holds in their hand while an ability is out,
-- made on each player's own screen. The server keeps only what matters to the game (the invisible parts that hide
-- what is behind a wall, the damage, where things are) and says what to show through AbilityFx, so none of these
-- looks cost the server memory or have to be sent to everyone part by part.
--
-- Walls: the server sends each piece as it is laid (Flame Wall) or the whole line at once (Water Wall). Straight
-- runs of pieces are drawn as one copy of the look made in Studio (Shared/AbilityLooks), up to MERGE studs long,
-- so far fewer beams are made than there are pieces.
-- Hands: the server puts HeldAbility on the character (and tags it HoldingAbility); here the ball, the drone or
-- an orb is made and welded to its right hand, named AbilityOrb (AbilityAim hides our own: we see the one in
-- front of the camera). The drone hovers over the hand, bobbing and rocking, its propellers spinning. The Stim Pistol
-- is held as a gun is (Shared/StimLooks).
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Audio = require(Shared:WaitForChild("Audio"))
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local AbilityConfig = require(Shared:WaitForChild("AbilityConfig"))
local AbilityLooks = require(Shared:WaitForChild("AbilityLooks"))
local EnemyFlames = require(Shared:WaitForChild("EnemyFlames"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local Held = require(Shared:WaitForChild("Held"))
local Lightning = require(Shared:WaitForChild("Lightning"))
local StimLooks = require(Shared:WaitForChild("StimLooks"))
local StimRushController = require(script.Parent.StimRushController)

local MERGE = 5 -- studs: one copy of a wall's look covers up to this much of it, while it runs straight
local MERGE_TURN = math.rad(4) -- how far it may turn or tilt and still be "straight"
local FADE = 0.45 -- seconds the beams take to fade in from the floor up (and out again)
local SOLID = 2 -- the Flame Wall's beams are more solid than as made in Studio: each transparency to this power
local DRONE_OVER = 1.2 -- studs the drone flies over the top of the Water Wall
local FLOW_EVERY = 4 -- one water rushing sound on every this many copies of the Water Wall's look

local HELD_TAG = "HoldingAbility"
local LIFT = 0.25 -- studs the held drone hovers over where it is held
local BOB = 0.08 -- studs it bobs up and down
local SPIN = 30 -- radians a second its propellers turn

local COLORS = {
	Rift = Color3.fromHex("00D9FF"),
	Shock = Color3.fromHex("FFE23D"),
	WaterWall = Color3.fromHex("33E6FF"),
	Crackers = Color3.fromHex("FF7829"),
	Airstrike = Color3.fromHex("FF3B30"),
	Shroud = Color3.fromHex("9A9CA3"),
	Dropcam = Color3.fromHex("36E4FF"),
	Mud = Color3.fromHex("8C7560"),
	Scan = Color3.fromHex("A9825A"),
	FlameWall = Color3.fromHex("FF7A1A"),
}
local FLAME = Color3.fromHex("FF7A1A")
local ENEMY_FLAME = Color3.fromHex("1A7AFF")
local FLAME_CORE = Color3.fromHex("FFE9A8")
local WATER = Color3.fromHex("075987")
local WATER_SHEET = Color3.fromHex("2E9BD6") -- the sheet of water behind the Water Wall's beams
local SHEET = 0.45 -- how see-through it is
local WATER_SOLID = 4 -- the Water Wall's beams: each transparency made to this power, so it can't be seen through

local AbilityLooksController = {}

local folder: Folder? = nil
local function home(): Folder
	local current = folder
	if not current or not current.Parent then
		current = Instance.new("Folder")
		current.Name = "AbilityLooks"
		current.Parent = workspace
		folder = current
	end
	return current :: Folder
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function still(item: BasePart)
	item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = true, false, false, false, false
end

-- One of the loops in SoundConfig, in a part until it is stopped or the part goes.
local function loopSound(on: BasePart, name: string, volume: number, pitch: number?, range: number?): AudioPlayer?
	return Audio.play(name, on, { Level = volume, Speed = pitch, Far = range, Loop = true })
end

---------------------------------------------------------------------
-- A copy of a wall's look
---------------------------------------------------------------------
-- The template's beams run from its A0 up to its EndPart's A1. They lie flat along the wall (not turned to face
-- the camera): a flat beam is as wide as it is along its attachments' SecondaryAxis, so the attachments are rolled
-- to lay that along the wall, tilted with the floor, and every beam is made as wide as the copy is long.
type Look = {
	base: BasePart,
	top: BasePart?,
	offset: CFrame,
	beams: { [Beam]: NumberSequence },
	attachments: { [Attachment]: Vector3 },
	rates: { [ParticleEmitter]: number }?, -- scaled with the length (the Water Wall's, made for 5 studs)
	slope: number,
	along: Vector3,
	made: CFrame, -- where the EndPart is in the template
	level: number?, -- the Water Wall's: the height of its top, which stays level whatever the floor does
}

local function newLook(template: BasePart, height: number?, scaleRates: boolean): Look
	local base = template:Clone()
	local top = base:FindFirstChild("EndPart") :: BasePart?
	local source = template:FindFirstChild("EndPart") :: BasePart?
	local made = if top and source then template.CFrame:ToObjectSpace(source.CFrame) else CFrame.identity
	local offset = if height then made + Vector3.new(0, height - made.Y, 0) else made
	local look: Look = {
		base = base,
		top = top,
		offset = offset,
		beams = {},
		attachments = {},
		rates = if scaleRates then {} else nil,
		slope = math.huge,
		along = Vector3.zAxis,
		made = made,
		level = nil,
	}
	for _, item in base:GetDescendants() do
		if item:IsA("BasePart") then
			still(item)
		elseif item:IsA("Beam") then
			if scaleRates then
				-- the Water Wall's: more solid than as made, so it can't be seen through
				local points = {}
				for i, point in item.Transparency.Keypoints do
					points[i] = NumberSequenceKeypoint.new(point.Time, point.Value ^ WATER_SOLID, point.Envelope)
				end
				item.Transparency = NumberSequence.new(points)
			end
			look.beams[item] = item.Transparency
			item.FaceCamera = false
			item.Width0, item.Width1 = 0, 0
		elseif item:IsA("Attachment") then
			look.attachments[item] = item.Position
		elseif item:IsA("ParticleEmitter") and look.rates then
			look.rates[item] = item.Rate
		end
	end
	still(base)
	base.Parent = home()
	return look
end

-- Lays the copy from `from` to `front`, its foot `drop` studs over the floor (the Water Wall pouring down).
local function place(look: Look, from: Vector3, front: Vector3, drop: number)
	local way = Vector3.new(front.X - from.X, 0, front.Z - from.Z)
	if way.Magnitude > 1e-3 then
		look.along = way.Unit
	end
	local length = (front - from).Magnitude
	local slope = math.atan2(front.Y - from.Y, math.max(way.Magnitude, 1e-3))
	if math.abs(slope - look.slope) > 1e-3 then
		look.slope = slope
		for attachment, position in look.attachments do
			-- a level top is not tilted with the floor
			local flat = look.level ~= nil and look.top ~= nil and attachment:IsDescendantOf(look.top)
			attachment.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2 + (if flat then 0 else slope))
		end
	end
	-- a level top is as wide as the floor under it is long across
	local topWidth = if look.level then way.Magnitude + 0.05 else length
	for beam in look.beams do
		beam.Width0, beam.Width1 = length, topWidth
	end
	if look.rates then
		for emitter, rate in look.rates do
			emitter.Rate = rate * length / 5
		end
	end
	local goal = CFrame.fromMatrix((from + front) / 2 + Vector3.yAxis * 0.05, look.along, Vector3.yAxis)
	look.base.CFrame = goal + Vector3.yAxis * drop
	if look.top then
		if look.level then
			look.top.CFrame = goal * (look.made + Vector3.new(0, look.level - goal.Position.Y - look.made.Y, 0))
		else
			look.top.CFrame = goal * look.offset
		end
	end
end

local function effects(look: Look, on: boolean)
	for _, item in look.base:GetDescendants() do
		if item:IsA("ParticleEmitter") or item:IsA("Light") or item:IsA("Trail") then
			item.Enabled = on
		end
	end
end

-- Fades the beams in from the floor up (all but Bottom, which is already showing, unless `all`), or with `out`
-- all of them away from the top down. With `all` they fade in to just as they were made; otherwise more solid.
local function fadeLook(look: Look, out: boolean?, all: boolean?)
	local power = if all then 1 else SOLID
	if not out then
		for beam in look.beams do
			if all or beam.Name ~= "Bottom" then
				beam.Transparency = NumberSequence.new(1)
				beam.Enabled = true
			end
		end
	end
	effects(look, not out)
	task.spawn(function()
		local started = os.clock()
		while look.base.Parent do
			local progress = math.min((os.clock() - started) / FADE, 1)
			local shown = if out then 1 - progress else progress
			-- a front climbs the beam (0 at the floor, 1 at the top): below it, the beam is as it was made
			local front = shown * 1.3
			for beam, made in look.beams do
				if out or all or beam.Name ~= "Bottom" then
					local points = {}
					for i, point in made.Keypoints do
						local k = math.clamp((front - point.Time) / 0.3, 0, 1)
						points[i] = NumberSequenceKeypoint.new(point.Time, 1 + (point.Value ^ power - 1) * k, point.Envelope * k)
					end
					beam.Transparency = NumberSequence.new(points)
				end
			end
			if progress >= 1 then
				break
			end
			task.wait(1 / 30)
		end
	end)
end

---------------------------------------------------------------------
-- Walls: straight runs of pieces, each drawn as one copy
---------------------------------------------------------------------
-- A span's front moves through its keys (where it is by when); it is drawn from `from` to there.
type Key = { at: number, point: Vector3 }
type Span = {
	from: Vector3,
	keys: { Key },
	look: Look?,
	plain: Part?, -- when nothing was made in Studio
	fall: number?, -- the Water Wall's: seconds its foot takes to fall from the top
	height: number,
	along: number, -- studs of the wall before it
	lit: boolean,
	done: boolean,
	flow: AudioPlayer?,
	marks: { BasePart }?, -- the blue line on the floor where a lowered Water Wall lies
}
type Wall = {
	kind: string,
	enemy: boolean?, -- the other side's fire: blue
	spans: { Span },
	template: BasePart?,
	height: number,
	level: number?, -- the Water Wall's top
	ball: { look: BasePart, marker: BasePart?, spin: CFrame, at: Vector3 }?,
	ignite: { at: number, rise: number }?,
	gone: number, -- by when it is cleared away whatever happens (a lost message)
	lowered: boolean?, -- a Water Wall laid lowered: nothing of it is seen until it is raised, but for a blue line on the floor
	marked: boolean?, -- ours or a teammate's: that line is shown to us (the other side is not told where it lies)
}
local walls: { [string]: Wall } = {}

local function front(span: Span, t: number): Vector3
	local keys = span.keys
	if t <= keys[1].at then
		return keys[1].point
	end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t < b.at then
			return a.point:Lerp(b.point, (t - a.at) / math.max(b.at - a.at, 1e-3))
		end
	end
	return keys[#keys].point
end

-- Whether `to` can go on the end of `span`, it being still straight and short enough.
local function straight(span: Span, to: Vector3): boolean
	local last = span.keys[#span.keys].point
	local sofar, wanted = last - span.from, to - span.from
	if wanted.Magnitude > MERGE then
		return false
	end
	local flatSofar, flatWanted = Vector3.new(sofar.X, 0, sofar.Z), Vector3.new(wanted.X, 0, wanted.Z)
	if flatSofar.Magnitude < 0.05 then
		return true -- nothing drawn yet to keep straight with
	end
	if flatWanted.Magnitude < 1e-3 then
		return false
	end
	local turn = math.acos(math.clamp(flatSofar.Unit:Dot(flatWanted.Unit), -1, 1))
	local tilt = math.abs(math.atan2(sofar.Y, flatSofar.Magnitude) - math.atan2(wanted.Y, flatWanted.Magnitude))
	return turn <= MERGE_TURN and tilt <= MERGE_TURN
end

local function newSpan(wall: Wall, from: Vector3, starts: number, key: Key, fall: number?): Span
	local along = 0
	local last = wall.spans[#wall.spans]
	if last then
		along = last.along + (last.keys[#last.keys].point - last.from).Magnitude
	end
	-- the Water Wall's runs from the floor here up to its level top
	local height = if wall.level then math.max(wall.level - from.Y, 0.1) else wall.height
	local span: Span = { from = from, keys = { { at = starts, point = from }, key }, height = height, fall = fall, along = along, lit = false, done = false }
	if wall.template then
		local look = newLook(wall.template, if wall.kind == "water" then height else nil, wall.kind == "water")
		look.level = wall.level
		span.look = look
		if wall.enemy then
			EnemyFlames.blue(look.base)
		end
		if wall.kind == "flame" then
			-- only the Bottom beam while the ball runs; the rest come on as it rises (fadeLook)
			for beam in look.beams do
				beam.Enabled = beam.Name == "Bottom"
			end
			effects(look, false)
		else
			for beam in look.beams do
				beam.Enabled = not wall.lowered
			end
			if wall.lowered then
				effects(look, false)
			end
		end
	end
	if not wall.template then
		local plain = Instance.new("Part")
		plain.Material = if wall.kind == "flame" then Enum.Material.Neon else Enum.Material.Glass
		plain.Color = if wall.kind ~= "flame" then WATER_SHEET elseif wall.enemy then ENEMY_FLAME else FLAME
		plain.Transparency = if wall.lowered then 1 elseif wall.kind == "flame" then 0.15 else SHEET
		still(plain)
		plain.Size = Vector3.one * 0.1 -- nothing yet, where it starts (drawSpan)
		plain.CFrame = CFrame.new(from)
		plain.Parent = home()
		span.plain = plain
	end
	table.insert(wall.spans, span)
	return span
end

local function drawSpan(wall: Wall, span: Span, t: number)
	local tip = front(span, t)
	local drop = 0
	if span.fall then
		drop = span.height * (1 - math.clamp((t - span.keys[1].at) / span.fall, 0, 1))
	end
	if span.look then
		place(span.look, span.from, tip, drop)
	end
	if span.plain then
		local way = tip - span.from
		local flat = Vector3.new(way.X, 0, way.Z)
		local tall = if wall.kind == "flame" then (if span.lit then wall.height else 0.1) else span.height - drop
		local middle = (span.from + tip) / 2
		if flat.Magnitude > 1e-3 then
			span.plain.Size = Vector3.new(if wall.kind == "flame" then 1 else 0.6, math.max(tall, 0.1), way.Magnitude + 0.05)
			span.plain.CFrame = CFrame.lookAlong(middle + Vector3.yAxis * (drop + tall / 2), flat)
		end
	end
	local finished = t >= span.keys[#span.keys].at + (span.fall or 0)
	if finished then
		span.done = true
	end
end

-- The blue line along the floor where a lowered Water Wall lies: a bright strip with a faint wider one round it.
local MARK = { { width = 0.3, see = 0.3 }, { width = 1.5, see = 0.88 } }
local MARK_COLOR = Color3.fromRGB(35, 105, 255)
local MARK_LIFT = 0.05 -- studs over the floor

local function markSpan(wall: Wall, span: Span, on: boolean)
	local marks = span.marks
	if not on or not wall.marked then
		span.marks = nil
		for _, strip in marks or {} do
			tween(strip, 0.3, { Transparency = 1 })
			task.delay(0.35, strip.Destroy, strip)
		end
		return
	end
	local to = span.keys[#span.keys].point
	local way = to - span.from
	if marks or way.Magnitude < 0.05 or (wall.level and wall.level - math.max(span.from.Y, to.Y) < 0.3) then
		return -- (something taller than the wall stands there: no water, so no line)
	end
	local made = {}
	for i, kind in MARK do
		local strip = Instance.new("Part")
		strip.Name = "WaterLine"
		strip.Material = Enum.Material.Neon
		strip.Color = MARK_COLOR
		strip.Transparency = 1
		still(strip)
		strip.Size = Vector3.new(kind.width, 0.05, way.Magnitude + 0.05)
		strip.CFrame = CFrame.lookAlong((span.from + to) / 2, way) * CFrame.new(0, MARK_LIFT - i * 0.01, 0)
		strip.Parent = home()
		tween(strip, 0.3, { Transparency = kind.see })
		table.insert(made, strip)
	end
	span.marks = made
end

local function clearWall(id: string, seconds: number)
	local wall = walls[id]
	if not wall then
		return
	end
	walls[id] = nil
	if wall.ball then
		wall.ball.look:Destroy()
	end
	for _, span in wall.spans do
		markSpan(wall, span, false)
		if span.flow then
			tween(span.flow, seconds, { Volume = 0 })
		end
		if span.look then
			fadeLook(span.look, true)
			task.delay(seconds + 0.1, span.look.base.Destroy, span.look.base)
		end
		if span.plain then
			tween(span.plain, seconds, { Transparency = 1 })
			task.delay(seconds + 0.1, span.plain.Destroy, span.plain)
		end
	end
end

---------------------------------------------------------------------
-- The Flame Wall
---------------------------------------------------------------------
-- The ball: the one made in Studio, or a bright ember.
local function newBall(): BasePart
	local template = AbilityLooks.get("FlameWall", "Ball")
	if template and template:IsA("BasePart") then
		local ball = template:Clone()
		for _, item in ball:GetDescendants() do
			if item:IsA("BasePart") then
				still(item)
			end
		end
		still(ball)
		ball.Parent = home()
		return ball
	end
	local ember = Instance.new("Part")
	ember.Shape = Enum.PartType.Ball
	ember.Size = Vector3.one * 0.9
	ember.Material = Enum.Material.Neon
	ember.Color = FLAME_CORE
	still(ember)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = FLAME, 14, 3
	glow.Parent = ember
	ember.Parent = home()
	return ember
end

-- The server's ball (an invisible part, `marker`) runs and the flame stretches out after it.
local function flameWallStart(id: string, marker: BasePart?, owner: number?)
	local template = AbilityLooks.get("FlameWall", "FireWallSegment")
	local info = require(Shared:WaitForChild("AbilityConfig")).FlameWall
	local wall: Wall = {
		kind = "flame",
		enemy = EnemyFlames.isEnemy(owner),
		spans = {},
		template = if template and template:IsA("BasePart") then template else nil,
		height = info.Height,
		gone = os.clock() + info.Toss + info.Length / info.Speed + info.Delay + info.Time + 10,
	}
	walls[id] = wall
	if not marker then
		return -- the server's ball isn't here (yet): no ball shown, rather than one at the middle of the map
	end
	local ball = newBall()
	if wall.enemy then
		EnemyFlames.blue(ball)
	end
	local at = marker.Position
	ball.CFrame = CFrame.new(at)
	wall.ball = { look = ball, marker = marker, spin = CFrame.identity, at = at }
end

-- A piece laid from `from` to `to`, stretching out over `seconds`.
local function flamePiece(id: string, from: Vector3, to: Vector3, seconds: number)
	local wall = walls[id]
	if not wall then
		return
	end
	local now = os.clock()
	local last = wall.spans[#wall.spans]
	local previous = last and last.keys[#last.keys]
	-- (one that fell off an edge starts again below)
	if last and previous and not last.lit and (previous.point - from).Magnitude < 1 and straight(last, to) then
		table.insert(last.keys, { at = math.max(now, previous.at) + seconds, point = to })
		last.done = false
		return
	end
	newSpan(wall, from, now, { at = now + seconds, point = to }, nil)
end

-- It catches fire `delay` from now, rising from the near end to the far end at `rise` studs a second.
local function flameIgnite(id: string, delay: number, rise: number)
	local wall = walls[id]
	if wall then
		wall.ignite = { at = os.clock() + delay, rise = rise }
		task.delay(delay, function()
			for i, span in wall.spans do -- it burns as it stands, heard close up
				if walls[id] == wall and i % 2 == 1 and span.look and not span.flow then
					span.flow = loopSound(span.look.base, "FireBurn", 0.6, 1, 90)
				end
			end
		end)
	end
end

local function flameDrop(id: string)
	clearWall(id, 0.6)
end

local function updateBall(wall: Wall, dt: number)
	local ball = wall.ball
	if not ball then
		return
	end
	local marker = ball.marker
	if not marker or not marker.Parent then
		-- let go of: it flares and is gone
		wall.ball = nil
		local look = ball.look
		tween(look, 0.2, { Size = look.Size * 2, Transparency = 1 })
		task.delay(0.25, look.Destroy, look)
		return
	end
	local was = ball.at
	ball.at = was:Lerp(marker.Position, 1 - math.exp(-25 * dt))
	local move = Vector3.new(ball.at.X - was.X, 0, ball.at.Z - was.Z)
	if move.Magnitude > 1e-4 then
		-- it rolls along the floor
		local axis = Vector3.yAxis:Cross(move.Unit)
		ball.spin = CFrame.fromAxisAngle(axis, move.Magnitude / math.max(ball.look.Size.Y / 2, 0.1)) * ball.spin
	end
	ball.look.CFrame = CFrame.new(ball.at) * ball.spin
end

---------------------------------------------------------------------
-- The Water Wall
---------------------------------------------------------------------
type Drone = { model: Model, props: { [BasePart]: CFrame } }

local function newDrone(): Drone
	local template = AbilityLooks.get("WaterWall", "Drone")
	local model = if template and template:IsA("Model") then template:Clone() else Instance.new("Model")
	if not model:FindFirstChild("Base") then
		local base = Instance.new("Part")
		base.Name = "Base"
		base.Shape = Enum.PartType.Ball
		base.Size = Vector3.one * 1.2
		base.Color = COLORS.WaterWall
		base.Material = Enum.Material.Neon
		base.Parent = model
	end
	for _, item in model:GetDescendants() do
		if item:IsA("JointInstance") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			still(item)
		end
	end
	model.PrimaryPart = model:FindFirstChild("Base") :: BasePart
	model.Name = "WaterDrone"
	local props = {}
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and item.Name == "Propeller" then
			props[item] = model:GetPivot():ToObjectSpace(item.CFrame)
		end
	end
	model.Parent = home()
	return { model = model, props = props }
end

local function placeDrone(drone: Drone, at: CFrame, spin: number)
	drone.model:PivotTo(at)
	for prop, rest in drone.props do
		prop.CFrame = at * rest * CFrame.Angles(0, spin, 0)
	end
end

-- The whole wall, from the server at once: the drone goes up out of `hand` to over the first point in `climb`
-- seconds, then flies over the points at `speed`, the water pouring down under it, each piece's foot taking
-- `fall` seconds to reach the floor. `lowered`: no water yet (a defender laid it in the buy phase). `owner`: whose it is.
local function waterWall(id: string, hand: Vector3, points: { Vector3 }, level: number, climb: number, speed: number, fall: number, lowered: boolean?, owner: number?)
	if #points < 2 then
		return
	end
	local template = AbilityLooks.get("WaterWall", "WaterWallSegment")
	local wall: Wall = {
		kind = "water",
		spans = {},
		template = if template and template:IsA("BasePart") then template else nil,
		height = 0, -- each span's own, up to `level`
		level = level,
		gone = math.huge, -- it can stand a whole round: the server says when it is gone
		lowered = lowered,
		marked = not EnemyFlames.isEnemy(owner),
	}
	walls[id] = wall
	-- when the drone is over each point
	local start = os.clock() + climb
	local times = { start }
	for i = 2, #points do
		local flat = Vector3.new(points[i].X - points[i - 1].X, 0, points[i].Z - points[i - 1].Z)
		times[i] = times[i - 1] + flat.Magnitude / speed
	end
	local span: Span? = nil
	for i = 2, #points do
		local flat = Vector3.new(points[i].X - points[i - 1].X, 0, points[i].Z - points[i - 1].Z)
		if flat.Magnitude < 0.05 then
			span = nil -- straight up or down a step: the next one starts from the other side of it
			continue
		end
		local key = { at = times[i], point = points[i] }
		local current = span
		if current and straight(current, points[i]) then
			table.insert(current.keys, key)
		else
			local made = newSpan(wall, points[i - 1], times[i - 1], key, fall)
			if #wall.spans % FLOW_EVERY == 1 and made.look then
				-- the wall rushes as it stands, heard close up
				made.flow = loopSound(made.look.base, "WaterFlow", 1.2, 1, 50)
				if lowered and made.flow then
					made.flow:Stop()
				end
			end
			span = made
		end
	end
	-- the drone, whirring, with the water rushing out of it once it is over the line
	task.spawn(function()
		local drone = newDrone()
		local body = drone.model.PrimaryPart
		local heading = Vector3.new(points[2].X - points[1].X, 0, points[2].Z - points[1].Z)
		heading = if heading.Magnitude > 1e-3 then heading.Unit else Vector3.zAxis
		local function over(point: Vector3): Vector3
			return Vector3.new(point.X, level + DRONE_OVER, point.Z)
		end
		local hum = body and loopSound(body, "DroneHum", 0.7, 2.2, 120)
		local stream = body and loopSound(body, "WaterFlow", 0, 1.2, 80)
		local spin = 0
		local launched = os.clock()
		local poured = false
		while walls[id] == wall do
			local t = os.clock()
			spin += 0.6
			local at
			if t < start then
				local k = math.clamp((t - launched) / math.max(climb, 1e-3), 0, 1)
				at = hand:Lerp(over(points[1]), 1 - (1 - k) ^ 2)
			else
				if not poured and stream and not lowered then
					poured = true
					tween(stream, 0.15, { Volume = 2 })
				end
				local i = 2
				while i < #points and times[i] <= t do
					i += 1
				end
				local k = math.clamp((t - times[i - 1]) / math.max(times[i] - times[i - 1], 1e-3), 0, 1)
				at = over(points[i - 1]:Lerp(points[i], k))
				if t >= times[#times] then
					break
				end
			end
			placeDrone(drone, CFrame.lookAlong(at, heading), spin)
			task.wait()
		end
		-- it flies off up and is gone
		for _, noise in { hum, stream } do
			if noise then
				tween(noise, 0.35, { Volume = 0 })
			end
		end
		for _, item in drone.model:GetDescendants() do
			if item:IsA("BasePart") then
				tween(item, 0.35, { Transparency = 1 })
			end
		end
		local leaving = drone.model:GetPivot()
		local started = os.clock()
		while os.clock() - started < 0.35 do
			spin += 0.6
			placeDrone(drone, leaving + Vector3.yAxis * (os.clock() - started) * 20, spin)
			task.wait()
		end
		drone.model:Destroy()
	end)
end

-- "down" (lowered), "up" (raised again) or "dry" (gone). Raised, its line comes along (as in waterWall), for whoever joined
-- after it was laid.
local function waterWallState(id: string, state: string, points: { Vector3 }?, level: number?, owner: number?)
	if state == "up" and not walls[id] and points and points[1] and level then
		waterWall(id, points[1], points, level, 0, 1e6, AbilityConfig.WaterWall.Fall, false, owner)
		return
	end
	local wall = walls[id]
	if not wall then
		return
	end
	if state == "dry" then
		clearWall(id, 0.4)
		return
	end
	local up = state == "up"
	wall.lowered = not up
	for _, span in wall.spans do
		markSpan(wall, span, not up)
		if span.flow then
			if up then
				span.flow:Play()
			else
				span.flow:Stop()
			end
		end
		if span.look then
			fadeLook(span.look, not up, true)
		end
		if span.plain then
			tween(span.plain, 0.3, { Transparency = if up then SHEET else 1 })
		end
	end
end

local function updateWalls(dt: number)
	local t = os.clock()
	for id, wall in walls do
		if t > wall.gone then
			clearWall(id, 0.3)
			continue
		end
		updateBall(wall, dt)
		for _, span in wall.spans do
			if not span.done then
				drawSpan(wall, span, t)
				if span.done and wall.lowered then
					markSpan(wall, span, true) -- laid lowered: its line comes up behind the drone
				end
			end
			local ignite = wall.ignite
			if ignite and not span.lit and t >= ignite.at + span.along / ignite.rise then
				span.lit = true
				if span.look then
					fadeLook(span.look)
				elseif span.plain then
					drawSpan(wall, span, t)
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- The Shock
---------------------------------------------------------------------
-- The gadget (Assets.Models.Gadgets.ShockTrap) is thrown tumbling, with a little of the Shock's electricity (made
-- in Studio, Assets.Effects.Shock) on it. It sticks with its back to what it hit, crackling full size. A spark
-- (Runner) runs from it to whoever it catches, who then has electricity all over them (Body); caught ourselves,
-- our view sways and blurs. At the end it shorts out (Fuse) and blows up (Burst).
local SHOCK_FLYING = 0.5 -- the electricity on it in flight: this times the size of the Shock's
local SHOCK_HELD = 0.35 -- in someone's hand
local SHOCK_HELD_SIZE = 0.75 -- the gadget itself in someone's hand, this times its size
local SHOCK_TUMBLE = Vector3.new(11, 5, 0) -- radians a second it turns in flight
local SHOCK_ARC = Color3.fromHex("8FA2FF")
local SHOCK_CORE = Color3.fromHex("F4F6FF")
local SHOCK_RUN = 0.14 -- seconds the spark takes to reach them
local SHOCK_BODY = { "Head", "UpperTorso", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local SHOCK_OWN = { LeftLowerLeg = true, RightLowerLeg = true, ["Left Leg"] = true, ["Right Leg"] = true } -- on ourselves only here, out of our eyes
local DAZE_SWAY = 5 -- degrees our view swings about, slowly
local DAZE_JITTER = 1.3 -- degrees it twitches, at first
local DAZE_BLUR = 16

type Shock = { gadget: BasePart?, pieces: { [BasePart]: CFrame }, wall: BasePart?, at: Vector3, hum: AudioPlayer? }
local shocks: { [string]: Shock } = {}

-- The gadget, with the Shock's electricity on its front, `scale` times the size. Only the electricity if there is
-- no model of it. Anchored.
local function shockGadget(scale: number, size: number?): BasePart?
	local sparks = AbilityLooks.shock(scale, 1)
	local gadget = GadgetLooks.model("ShockTrap")
	if not gadget then
		return sparks
	end
	still(gadget)
	gadget.Size *= size or 1
	if sparks then
		local front = Instance.new("Attachment")
		front.Position = Vector3.new(0, 0, -gadget.Size.Z / 2)
		front.Parent = gadget
		for _, item in sparks:GetChildren() do
			if item:IsA("ParticleEmitter") then
				item.Parent = front
			end
		end
		sparks:Destroy()
	end
	return gadget
end

-- One of the Shock's attachments (Runner, Body, Fuse, Burst), copied.
local function shockPiece(name: string): Attachment?
	local template = AbilityLooks.get("Shock", name)
	return if template and template:IsA("Attachment") then template:Clone() else nil
end

-- One of the sounds in Assets.Sounds, once, at a place or in a part.
local function playSound(at: Vector3 | BasePart, name: string, volume: number, pitch: number?, range: number?)
	Audio.play("Ability", at, { Sound = name, Level = volume, Speed = pitch, Near = 6, Far = range or 100 })
end

local function emittersOff(root: Instance)
	for _, item in root:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = false
		end
	end
end

-- Stops its particles; what is out fades as it goes.
local function stopLook(part: (BasePart | Attachment)?, after: number)
	if not part then
		return
	end
	emittersOff(part)
	task.delay(after, part.Destroy, part)
end

local function shockThrow(id: string, points: { Vector3 }, step: number, at: Vector3, normal: Vector3, wall: Instance?)
	if #points < 1 then
		return
	end
	local record: Shock = { at = at + normal * 0.6, pieces = {} }
	shocks[id] = record
	playSound(points[1], "GrenadeThrow", 0.7, 1.1, 60)
	local gadget = shockGadget(SHOCK_FLYING)
	local whir: AudioPlayer? = nil
	if gadget then
		gadget.CFrame = CFrame.new(points[1])
		gadget.Parent = home()
		whir = loopSound(gadget, "TeslaLoop", 0.25, 1.4, 50)
	end
	record.gadget = gadget
	local back = CFrame.lookAlong(at, normal, if math.abs(normal.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis) -- flat on it, facing out
	task.spawn(function()
		local began = os.clock()
		while shocks[id] == record do
			local along = (os.clock() - began) / step + 1
			if along >= #points then
				break
			end
			local i = math.floor(along)
			if gadget then
				-- tumbling, but its back comes round to the wall as it gets there
				local left = (#points - along) * step
				local turn = SHOCK_TUMBLE * left
				gadget.CFrame = CFrame.new(points[i]:Lerp(points[i + 1], along - i)) * back.Rotation * CFrame.Angles(turn.X, turn.Y, 0)
			end
			task.wait()
		end
		if shocks[id] ~= record then
			return
		end
		-- it sticks: its back to what it hit, the electricity full size, and with what it hit if that moves
		local base = if wall and wall:IsA("BasePart") then wall else nil
		record.wall = base
		if gadget then
			emittersOff(gadget)
			if whir then
				whir:Destroy()
			end
			gadget.CFrame = back * CFrame.new(0, 0, -gadget.Size.Z / 2)
			record.pieces[gadget] = if base then base.CFrame:ToObjectSpace(gadget.CFrame) else CFrame.identity
		end
		local field = AbilityLooks.shock(1, 1)
		if field then
			field.CFrame = CFrame.new(record.at)
			field.Parent = home()
			record.pieces[field] = if base then base.CFrame:ToObjectSpace(field.CFrame) else CFrame.identity
		end
		local holder = next(record.pieces)
		if holder then
			record.hum = loopSound(holder, "TeslaLoop", 0.5, 1, 70) -- the buzz while it waits
		end
		playSound(record.at, "ShockZap", 0.5, 1.2, 80)
	end)
end

-- Our own view while we are dazed by one: it sways, twitches, blurs and pales, clearing up.
local dazeUntil = 0
local dazeShaken = Vector2.zero -- degrees it has the view turned by now
local dazeBlur: BlurEffect? = nil
local dazeTint: ColorCorrectionEffect? = nil

local function daze()
	dazeUntil = os.clock() + AbilityConfig.Shock.Daze
	if not dazeBlur then
		local blur = Instance.new("BlurEffect")
		blur.Name, blur.Size, blur.Parent = "ShockBlur", 0, Lighting
		dazeBlur = blur
		local tint = Instance.new("ColorCorrectionEffect")
		tint.Name, tint.Parent = "ShockTint", Lighting
		dazeTint = tint
	end
end

local function updateDaze()
	if not dazeBlur then
		return
	end
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local left = dazeUntil - os.clock()
	if left <= 0 or not humanoid or humanoid.Health <= 0 or camera.CameraType ~= Enum.CameraType.Custom then
		dazeUntil, dazeShaken = 0, Vector2.zero -- (by the end it has turned the view all the way back)
		dazeBlur:Destroy()
		dazeBlur = nil
		if dazeTint then
			dazeTint:Destroy()
			dazeTint = nil
		end
		return
	end
	local strength = math.clamp(left / AbilityConfig.Shock.Daze, 0, 1)
	local gone = AbilityConfig.Shock.Daze - left
	local t = os.clock()
	local sway = DAZE_SWAY * strength * math.min(gone / 0.25, 1)
	local twitch = DAZE_JITTER * strength ^ 4
	local turn = Vector2.new(math.sin(t * 3.1) * 0.6 * sway, math.sin(t * 2.3) * sway)
		+ Vector2.new(math.noise(t * 26, 7.5), math.noise(7.5, t * 26)) * 2 * twitch
	local delta = turn - dazeShaken
	dazeShaken = turn
	-- the camera keeps the turns we give it, so only the change since last frame is applied; it drops roll by itself
	camera.CFrame *= CFrame.Angles(math.rad(delta.X), math.rad(delta.Y), math.rad(math.sin(t * 2.7) * 0.8 * sway))
	dazeBlur.Size = DAZE_BLUR * strength
	if dazeTint then
		dazeTint.Brightness = 0.35 * math.clamp(1 - gone / 0.18, 0, 1) -- the flash as it hits
		dazeTint.Saturation = -0.6 * strength
		dazeTint.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(190, 200, 255), strength)
	end
end

-- Electricity all over someone's body for as long as it slows them.
local function shockBody(body: Model)
	local mine = body == Players.LocalPlayer.Character
	for _, name in SHOCK_BODY do
		local limb = body:FindFirstChild(name)
		if limb and limb:IsA("BasePart") and (not mine or SHOCK_OWN[name]) then
			local copy = shockPiece("Body")
			if copy then
				copy.Name = "ShockArcs"
				copy.Parent = limb
				task.delay(AbilityConfig.Shock.SlowTime, stopLook, copy, 0.6)
			end
		end
	end
	if mine then
		daze()
	end
end

-- The spark that runs from the gadget to someone, leaving a crackling trail, and what it does to them.
local function shockRun(from: Vector3, body: Model?, at: Vector3)
	local root = body and body:FindFirstChild("HumanoidRootPart")
	local function goal(): Vector3
		return if root and root:IsA("BasePart") and root.Parent then root.Position else at
	end
	local carrier = Instance.new("Part")
	carrier.Size, carrier.Transparency = Vector3.one * 0.2, 1
	still(carrier)
	carrier.CFrame = CFrame.new(from)
	local spark = shockPiece("Runner")
	if spark then
		spark.Parent = carrier
	end
	carrier.Parent = home()
	local began, last = os.clock(), from
	while true do
		task.wait()
		local k = math.min((os.clock() - began) / SHOCK_RUN, 1)
		local wild = math.sin(k * math.pi) * 0.8 -- it strays from the straight line on the way
		local place = from:Lerp(goal(), k) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * wild
		carrier.CFrame = CFrame.new(place)
		Lightning.bolt(home(), last, place, { color = SHOCK_ARC, core = SHOCK_CORE, width = 0.07, life = 0.22, pieces = 3, branches = 1 })
		last = place
		if k >= 1 then
			break
		end
	end
	stopLook(carrier, 0.5)
	playSound(last, "ShockZap", 0.8, 0.9 + math.random() * 0.2, 90) -- the zap
	if body and body.Parent then
		shockBody(body)
	end
end

-- `caught`: { who (a body's id, or a dummy), at (where they were) } for each it runs to.
local function shockZap(id: string, from: Vector3, caught: { any })
	local record = shocks[id]
	if record then
		for piece in record.pieces do
			for _, item in piece:GetDescendants() do
				if item:IsA("ParticleEmitter") and item.Enabled then
					item:Emit(3)
				end
			end
		end
	end
	playSound(from, "TeslaEnd", 0.8, 1.5, 90)
	for _, one in caught do
		local body: any = if type(one.who) == "number" then Bodies.of(one.who) else one.who
		task.spawn(shockRun, from, body, one.at)
	end
end

-- It shorts out: showers of sparks, smoke, its hum climbing.
local function shockFuse(id: string)
	local record = shocks[id]
	if not record then
		return
	end
	local holder = record.gadget or next(record.pieces)
	local fuse = shockPiece("Fuse")
	if holder and fuse then
		fuse.Position = if record.gadget then Vector3.new(0, 0, -holder.Size.Z * 0.6) else Vector3.zero
		fuse.Parent = holder
	end
	if record.hum then
		tween(record.hum, AbilityConfig.Shock.Fuse, { PlaybackSpeed = 2.4, Volume = 0.9 })
	end
	playSound(record.at, "ShockArc", 0.6, 0.9, 80)
end

-- `quiet`: without the sound of it switching off.
local function shockEnd(id: string, quiet: boolean?)
	local record = shocks[id]
	shocks[id] = nil
	if record then
		if next(record.pieces) and not quiet then
			playSound(record.at, "TeslaEnd", 0.6, 1, 70)
		end
		if record.hum then
			record.hum:Stop()
		end
		for piece in record.pieces do
			if piece ~= record.gadget then
				stopLook(piece, 0.6)
			end
		end
		if record.gadget then
			record.gadget:Destroy()
		end
	end
end

-- It blows up: a small explosion, each of its emitters throwing its EmitCount after its EmitDelay.
local function shockBurst(id: string, at: Vector3)
	shockEnd(id, true)
	playSound(at, "Explosions", 0.7, 1.45, 170)
	local effect = shockPiece("Burst")
	if not effect then
		return
	end
	effect.Position = at
	effect.Parent = workspace.Terrain
	local longest = 0
	for _, item in effect:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			local wait = (item:GetAttribute("EmitDelay") or 0) :: number
			longest = math.max(longest, wait + item.Lifetime.Max)
			task.delay(wait, item.Emit, item, item:GetAttribute("EmitCount") or 10)
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 190, 120), 20, 5
	light.Parent = effect
	tween(light, 0.3, { Brightness = 0 })
	task.delay(longest + 1, effect.Destroy, effect)
end

-- The Mud Puddle: the EarthquakeGround made in Studio. Its HandBall flies the throw; its Ground Particles shake
-- where it lands, with what it landed on if that moves, until the server says it is over.
type Mud = { ball: BasePart?, ground: BasePart?, surface: BasePart?, offset: CFrame? }
local muds: { [string]: Mud } = {}
local waves: { [BasePart]: boolean } = {} -- the Scan's, rolling down their lanes

-- How far up the Ground Particles go so that all of them are above the floor: their lowest attachment sits
-- just over it (one is made below the part, under the ground, where it can't be seen).
local function aboveFloor(ground: BasePart): number
	-- the lowest attachment with particles, wherever it is inside (an inner part's too), just over the floor
	local lowest = math.huge
	for _, item in ground:GetDescendants() do
		if item:IsA("Attachment") and item:FindFirstChildWhichIsA("ParticleEmitter") then
			lowest = math.min(lowest, ground.CFrame:PointToObjectSpace(item.WorldPosition).Y)
		end
	end
	if lowest == math.huge then
		lowest = -ground.Size.Y / 2
	end
	return -lowest + 0.1
end

local MUD_SPIN = 9 -- radians a second the thrown rock turns

local function mudThrow(id: string, points: { Vector3 }, step: number)
	if #points < 1 then
		return
	end
	local record: Mud = {}
	muds[id] = record
	local ball = AbilityLooks.particles("EarthquakeGround", "HandBall", nil, true)
	if not ball then
		return
	end
	ball.CFrame = CFrame.new(points[1])
	ball.Parent = home()
	record.ball = ball
	task.spawn(function()
		local began = os.clock()
		while muds[id] == record and record.ball == ball do
			local along = (os.clock() - began) / step + 1
			if along >= #points then
				break
			end
			local i = math.floor(along)
			local turn = (os.clock() - began) * MUD_SPIN -- the rock tumbles as it flies
			ball.CFrame = CFrame.new(points[i]:Lerp(points[i + 1], along - i)) * CFrame.Angles(turn, turn * 0.6, turn * 0.3)
			task.wait()
		end
	end)
end

local MUD_SMOKE = { Particle_4 = true, Particle_5 = true } -- the Ground Particles' smoke clouds
local MUD_SMOKE_SEE = 0.4 -- how much of the smoke shows

-- The thrown rock hits and breaks: it is gone, and smaller copies of it scatter, bounce and fade.
local ROCK_PIECES = 7
local function breakRock(ball: BasePart?)
	if not ball then
		return
	end
	for _ = 1, ROCK_PIECES do
		local piece = ball:Clone()
		for _, item in piece:GetChildren() do
			if not item:IsA("SurfaceAppearance") then
				item:Destroy()
			end
		end
		piece.Size = ball.Size * (0.25 + math.random() * 0.2)
		piece.CFrame = ball.CFrame * CFrame.new((Vector3.new(math.random(), math.random(), math.random()) - Vector3.one * 0.5) * ball.Size)
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch, piece.Massless = false, true, false, false, true
		piece.Parent = home()
		local angle = math.random() * math.pi * 2
		piece.AssemblyLinearVelocity = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (8 + math.random() * 8) + Vector3.yAxis * (10 + math.random() * 8)
		piece.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
		task.delay(1.2, function()
			TweenService:Create(piece, TweenInfo.new(0.6), { Size = piece.Size * 0.05 }):Play() -- (a rock doesn't turn to glass)
			task.delay(0.6, piece.Destroy, piece)
		end)
	end
	-- the rock itself goes at once; its particles fade out
	ball.Transparency = 1
	stopLook(ball, 0.4)
end

local function mudLand(id: string, center: Vector3, surface: Instance?)
	local record = muds[id] or {}
	muds[id] = record
	breakRock(record.ball)
	record.ball = nil
	local ground = AbilityLooks.particles("EarthquakeGround", "Ground Particles")
	if not ground then
		return
	end
	-- its smoke, more see-through than made
	for _, item in ground:GetDescendants() do
		if item:IsA("ParticleEmitter") and MUD_SMOKE[item.Name] then
			local points = {}
			for i, point in item.Transparency.Keypoints do
				points[i] = NumberSequenceKeypoint.new(point.Time, 1 - (1 - point.Value) * MUD_SMOKE_SEE, point.Envelope)
			end
			item.Transparency = NumberSequence.new(points)
		end
	end
	ground.Parent = home() -- in first, so the parts welded inside it move with it
	ground.CFrame = CFrame.new(center + Vector3.yAxis * aboveFloor(ground)) * ground.CFrame.Rotation
	if surface and surface:IsA("BasePart") then
		record.surface = surface
		record.offset = surface.CFrame:ToObjectSpace(ground.CFrame)
	end
	record.ground = ground
end

local function mudEnd(id: string)
	local record = muds[id]
	muds[id] = nil
	if record then
		stopLook(record.ball, 0.4)
		stopLook(record.ground, 1)
	end
end

-- The Scan's rock, lobbed underhand from the hand onto the ground in front, where it breaks.
local SCAN_TOSS = 0.4 -- seconds in the air
local SCAN_ARC = 2 -- studs the lob rises over a straight line
local function scanThrow(from: Vector3, to: Vector3)
	local ball = AbilityLooks.particles("EarthquakeGround", "HandBall", nil, true)
	if not ball then
		return
	end
	ball.CFrame = CFrame.new(from)
	ball.Parent = home()
	task.spawn(function()
		local began = os.clock()
		local land = to + Vector3.yAxis * ball.Size.Y / 2
		while ball.Parent do
			local t = math.min((os.clock() - began) / SCAN_TOSS, 1)
			local turn = (os.clock() - began) * MUD_SPIN
			ball.CFrame = CFrame.new(from:Lerp(land, t) + Vector3.yAxis * math.sin(t * math.pi) * SCAN_ARC) * CFrame.Angles(turn, turn * 0.6, turn * 0.3)
			if t >= 1 then
				break
			end
			task.wait()
		end
		breakRock(ball)
	end)
end

-- The Scan's wave: the EarthquakeGround's Scan rolling down the lane from `low`, through walls.
local function scanWave(low: Vector3, forward: Vector3, range: number, speed: number)
	local wave = AbilityLooks.particles("EarthquakeGround", "Scan")
	if not wave then
		return
	end
	wave.Parent = home()
	low += Vector3.yAxis * aboveFloor(wave)
	wave.CFrame = CFrame.lookAlong(low, forward)
	waves[wave] = true
	task.spawn(function()
		local began = os.clock()
		while waves[wave] do
			local reach = math.min((os.clock() - began) * speed, range)
			wave.CFrame = CFrame.lookAlong(low + forward * reach, forward)
			if reach >= range then
				break
			end
			task.wait()
		end
		waves[wave] = nil
		stopLook(wave, 1)
	end)
end

-- Fire Crackers: the Firecrackers made in Studio, as made, where they land (with what they landed on if that
-- moves); each pop bursts it.
type Crackers = { look: BasePart, surface: BasePart?, offset: CFrame?, fizz: AudioPlayer? }
local crackerLooks: { [string]: Crackers } = {}

local function crackersOn(id: string, at: Vector3, surface: Instance?)
	local look = AbilityLooks.particles("Firecrackers", "Ground Particles")
	if not look then
		return
	end
	look.Parent = home()
	look.CFrame = CFrame.new(at + Vector3.yAxis * aboveFloor(look)) * look.CFrame.Rotation
	local record: Crackers = { look = look }
	if surface and surface:IsA("BasePart") then
		record.surface = surface
		record.offset = surface.CFrame:ToObjectSpace(look.CFrame)
	end
	record.fizz = loopSound(look, "CrackerFizz", 2.5, 1.2, 70) -- the fuses, under the bangs
	crackerLooks[id] = record
end

local function crackersPop(id: string, big: boolean)
	local record = crackerLooks[id]
	if not record then
		return
	end
	for _, item in record.look:GetChildren() do -- the bang: those on the part itself, not the scorch under it
		if item:IsA("ParticleEmitter") then
			item:Emit((if big then 4 else 2) * ((item:GetAttribute("Burst") or 1) :: number)) -- Burst: that many times as many
		end
	end
end

local function crackersOff(id: string)
	local record = crackerLooks[id]
	crackerLooks[id] = nil
	if record then
		if record.fizz then
			tween(record.fizz, 0.4, { Volume = 0 })
		end
		stopLook(record.look, 5.5) -- its smoke lasts
	end
end

-- The Heal made in Studio, for agent select (AgentSelect): the ability itself is the Stim Pistol now.
local soothes: { [string]: BasePart } = {}

-- Soothe: your Heal rings, lying flat on the ground under the healer and following them. Flat, they stay out of
-- the way, so the healer sees them too.
local function sootheOn(id: string, root: Instance?)
	if not root or not root:IsA("BasePart") then
		return
	end
	local look = AbilityLooks.particles("Heal", "Complete")
	if not look then
		return
	end
	look.Anchored, look.Massless = false, true
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local down = root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2)
	local joint = Instance.new("Weld")
	joint.Part0, joint.Part1 = root, look
	joint.C0 = CFrame.new(0, -down + 0.15, 0) -- just over the floor, so the rings don't sink into it
	joint.Parent = look
	look.CFrame = root.CFrame * joint.C0
	look.Parent = home()
	soothes[id] = look
end

local function soothePulse(id: string)
	local look = soothes[id]
	if not look then
		return
	end
	for _, item in look:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item:Emit(1)
		end
	end
end

local function sootheOff(id: string)
	local look = soothes[id]
	soothes[id] = nil
	stopLook(look, 1.5)
end

local function updateMuds()
	for _, record in muds do
		local ground, surface, offset = record.ground, record.surface, record.offset
		if ground and surface and offset and surface.Parent then
			ground.CFrame = surface.CFrame * offset
		end
	end
	for _, record in crackerLooks do
		local surface, offset = record.surface, record.offset
		if surface and offset and surface.Parent then
			record.look.CFrame = surface.CFrame * offset
		end
	end
end

-- The Fire Armor: the flames made in Studio (FireArmor.Armor), just as made, at the feet while it is lit (the
-- server tags the character FireArmored); when it goes, its Impact bursts once.
local ARMOR_TAG = "FireArmored"
local armored: { [Instance]: { Attachment } } = {}
local ARMOR_SEE = 0.5 -- how much of your flames shows: more see-through than made

-- Your Armor rig's ArmorAtt (its flames), put as made into every body part of theirs: the rig the game uses has
-- more parts than yours, so each gets the same one. Our own head gets none, or it would fill our view.
local function armorOn(character: Instance)
	if not character:IsA("Model") or armored[character] or Bodies.isConcealed(character) then
		return
	end
	local template = AbilityLooks.get("FireArmor", "Armor")
	local flame = template and template:FindFirstChild("ArmorAtt", true)
	if not flame or not flame:IsA("Attachment") then
		return
	end
	local mine = character == Players.LocalPlayer.Character
	local enemy = EnemyFlames.isEnemyBody(character)
	local placed = {}
	for _, item in character:GetChildren() do
		if item:IsA("BasePart") and not (mine and item.Name == "Head") then
			local copy = flame:Clone()
			copy.Name = "FireArmorFlames"
			if enemy then
				EnemyFlames.blue(copy)
			end
			for _, emitter in copy:GetDescendants() do
				if emitter:IsA("ParticleEmitter") then
					local points = {}
					for i, point in emitter.Transparency.Keypoints do
						points[i] = NumberSequenceKeypoint.new(point.Time, 1 - (1 - point.Value) * ARMOR_SEE, point.Envelope)
					end
					emitter.Transparency = NumberSequence.new(points)
				end
			end
			copy.Parent = item
			if item.Name == "UpperTorso" then
				loopSound(copy :: any, "FireBurn", 0.3, 1.15, 45) -- it burns, heard close up
			end
			table.insert(placed, copy)
		end
	end
	armored[character] = placed
end

local function armorOff(character: Instance)
	local placed = armored[character]
	armored[character] = nil
	for _, copy in placed or {} do
		for _, item in copy:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item.Enabled = false
			elseif item:IsA("AudioPlayer") then
				tween(item, 1, { Volume = 0 })
			end
		end
		task.delay(1.5, copy.Destroy, copy)
	end
end

-- An armor orb is gone from `at`, `shot` or burnt out by itself: its fire shrinks and dies down instead of vanishing.
-- (The server's orb takes its own particles with it, so these take over from them.)
local ORB_DIES = 0.5 -- seconds the last of it keeps burning, less and less
local function orbOut(at: Vector3, shot: boolean?, scale: number?, owner: number?)
	local ball = AbilityLooks.particles("FireArmor", "FireBall", scale)
	if not ball then
		return
	end
	if EnemyFlames.isEnemy(owner) then
		EnemyFlames.blue(ball)
	end
	ball.CFrame = CFrame.new(at)
	ball.Parent = home()
	local emitters: { [ParticleEmitter]: { rate: number, size: NumberSequence } } = {}
	for _, item in ball:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			emitters[item] = { rate = item.Rate, size = item.Size }
			item.Enabled = true
			if shot then
				item.Speed = NumberRange.new(1.5, 5) -- the shot tears it open
				item.Drag = 3
			end
			item:Emit(if item.Name == "Embers" then (if shot then 16 else 5) else 7)
		end
	end
	task.spawn(function()
		local began = os.clock()
		while ball.Parent do
			local left = 1 - (os.clock() - began) / ORB_DIES
			if left <= 0 then
				break
			end
			for emitter, made in emitters do
				emitter.Rate = made.rate * left
				local points = {}
				for i, point in made.size.Keypoints do
					points[i] = NumberSequenceKeypoint.new(point.Time, point.Value * (0.35 + 0.65 * left), point.Envelope)
				end
				emitter.Size = NumberSequence.new(points)
			end
			task.wait(1 / 30)
		end
		stopLook(ball, 0)
	end)
end

-- An armor's orb, which the server makes with its fire in it: blue if it is the other side's.
local function orbOn(orb: Instance)
	if EnemyFlames.isEnemy(orb:GetAttribute("Owner")) then
		EnemyFlames.blue(orb)
		orb.DescendantAdded:Connect(EnemyFlames.blue) -- (whatever of it comes a moment later)
	end
end

local function updateShocks()
	for _, record in shocks do
		local wall = record.wall
		if wall and wall.Parent then
			for piece, offset in record.pieces do
				piece.CFrame = wall.CFrame * offset
			end
		end
	end
end

---------------------------------------------------------------------
-- The Voltage Rift
---------------------------------------------------------------------
-- Each portal is the Portal made in Studio (Shared/AbilityLooks, Portal); the trip between them is its
-- LightningTrail, carried along the route; while someone aims (their character tagged RiftAiming) electricity
-- crawls up their arms.
local RIFT = Color3.fromHex("00D9FF")
local AIM_TAG = "RiftAiming"
local ARMS = { "RightHand", "LeftHand", "RightLowerArm", "LeftLowerArm", "RightUpperArm", "LeftUpperArm", "Right Arm", "Left Arm" }

local shownPortals: { [string]: BasePart } = {}
local armSparks: { [Model]: { ParticleEmitter } } = {}

local function emitting(root: Instance, on: boolean)
	for _, item in root:GetDescendants() do
		if item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Light") then
			item.Enabled = on
		end
	end
end

local function riftPortal(id: string, frame: CFrame, _opening: number)
	local template = AbilityLooks.get("Portal", "Portal")
	local made: BasePart
	if template and template:IsA("BasePart") then
		made = template:Clone()
		for _, item in made:GetDescendants() do
			if item:IsA("BasePart") then
				still(item)
			end
		end
	else
		local plain = Instance.new("Part")
		plain.Size = Vector3.new(4.2, 7, 0.2)
		plain.Material = Enum.Material.Neon
		plain.Color = RIFT
		plain.Transparency = 0.3
		made = plain
	end
	still(made)
	made.CFrame = frame
	made.Parent = home()
	shownPortals[id] = made
end

local function riftClose(id: string)
	local made = shownPortals[id]
	shownPortals[id] = nil
	if not made then
		return
	end
	emitting(made, false) -- what is out already fades as it goes
	if made.Transparency < 1 then
		tween(made, 0.2, { Transparency = 1 })
	end
	task.delay(1, made.Destroy, made)
end

-- The lightning carried from `from` to `to` over `seconds`, streaking out behind.
local function riftTravel(from: Vector3, to: Vector3, seconds: number)
	local way = to - from
	if way.Magnitude < 1e-3 then
		return
	end
	local carrier = Instance.new("Part")
	carrier.Size = Vector3.one * 0.2
	carrier.Transparency = 1
	still(carrier)
	carrier.CFrame = CFrame.lookAlong(from, way)
	local template = AbilityLooks.get("Portal", "LightningTrail")
	if template and template:IsA("Attachment") then
		local trail = template:Clone()
		trail.CFrame = CFrame.identity -- facing the way it goes, so what it sends Back streaks out behind
		trail.Parent = carrier
	else
		carrier.Transparency = 0
		carrier.Material = Enum.Material.Neon
		carrier.Color = RIFT
		carrier.Size = Vector3.new(0.3, 0.3, 2)
	end
	carrier.Parent = home()
	task.spawn(function()
		local started = os.clock()
		while true do
			local along = math.min((os.clock() - started) / math.max(seconds, 1e-3), 1)
			carrier.CFrame = CFrame.lookAlong(from:Lerp(to, along), way)
			if along >= 1 then
				break
			end
			task.wait()
		end
		emitting(carrier, false)
		carrier.Transparency = 1
		task.delay(1, carrier.Destroy, carrier)
	end)
end

local function aimOn(character: Instance)
	if not character:IsA("Model") or armSparks[character] or Bodies.isConcealed(character) then
		return
	end
	local list = {}
	for _, name in ARMS do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local sparks = Instance.new("ParticleEmitter")
			sparks.Color = ColorSequence.new(RIFT)
			sparks.LightEmission = 1
			sparks.Rate = 25
			sparks.Lifetime = NumberRange.new(0.08, 0.22)
			sparks.Speed = NumberRange.new(0.5, 2)
			sparks.SpreadAngle = Vector2.new(180, 180)
			sparks.Size = NumberSequence.new(0.16, 0)
			sparks.Transparency = NumberSequence.new(0, 1)
			sparks.Acceleration = Vector3.yAxis * 10
			sparks.Parent = limb
			table.insert(list, sparks)
		end
	end
	armSparks[character] = list
end

local function aimOff(character: Instance)
	local list = armSparks[character :: Model]
	armSparks[character :: Model] = nil
	for _, sparks in list or {} do
		sparks:Destroy()
	end
end

-- A new round: every wall and portal goes at once.
local function wallsClear()
	for id in table.clone(walls) do
		clearWall(id, 0.2)
	end
	for id in table.clone(shownPortals) do
		riftClose(id)
	end
	for id in table.clone(shocks) do
		shockEnd(id)
	end
	for id in table.clone(muds) do
		mudEnd(id)
	end
	for id in table.clone(crackerLooks) do
		crackersOff(id)
	end
	for id in table.clone(soothes) do
		sootheOff(id)
	end
	table.clear(waves) -- each stops where it is
end

---------------------------------------------------------------------
-- What is in each hand
---------------------------------------------------------------------
type Holding = { name: string, item: BasePart, hover: Weld?, spins: { [Weld]: CFrame }, rest: CFrame?, phase: number }
local held: { [Model]: Holding } = {}

local function handOf(character: Model): BasePart?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function weld(a: BasePart, b: BasePart, name: string): Weld
	local joint = Instance.new("Weld")
	joint.Name = name
	joint.Part0, joint.Part1 = a, b
	joint.C0 = a.CFrame:ToObjectSpace(b.CFrame)
	joint.Parent = b
	return joint
end

local function loose(item: BasePart)
	item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.Massless, item.CastShadow = false, false, false, false, true, false
end

local function drop(character: Model)
	local had = held[character]
	held[character] = nil
	if had then
		had.item:Destroy()
	end
end

-- What is held as it is, of GadgetLooks: how far down the palm its middle is, in its heights, and how it is turned.
local HELD_LOOKS: { [string]: { Name: string, Off: number, Turn: CFrame } } = {
	Fog = { Name = "FogCanister", Off = 0.5, Turn = CFrame.identity },
	Shroud = { Name = "Smoke", Off = 0.45, Turn = CFrame.identity },
	Airstrike = { Name = "StrikeRadio", Off = 0.4, Turn = CFrame.identity },
	Crackers = { Name = "FireCrackers", Off = 0.45, Turn = CFrame.identity },
	Coffin = { Name = "Skull", Off = 0.5, Turn = CFrame.identity },
	Eye = { Name = "GhostOrb", Off = 0.75, Turn = CFrame.identity },
}

local function makeHeld(character: Model, name: string)
	local hand = handOf(character)
	if not hand then
		return
	end
	local below = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0)
	if name == "Soothe" then
		if not Held.look(character) then -- (a weapon just put away may still be in the hand: updateHeld tries again)
			local pistol = StimLooks.hold(character, hand)
			if pistol then
				held[character] = { name = name, item = pistol :: any, spins = {}, phase = 0 }
			end
		end
		return
	end
	local record: Holding = { name = name, item = nil :: any, spins = {}, phase = math.random() * 10 }
	local drone = if name == "WaterWall" then AbilityLooks.get("WaterWall", "Drone") else nil
	local ball = if name == "FlameWall" then AbilityLooks.get("FlameWall", "Ball") else nil
	local spark = if name == "Shock"
		then shockGadget(SHOCK_HELD, SHOCK_HELD_SIZE)
		elseif name == "Mud" or name == "Scan" then AbilityLooks.particles("EarthquakeGround", "HandBall", nil, true)
		elseif name == "Dropcam" then GadgetLooks.model("Dropcam")
		elseif HELD_LOOKS[name] then GadgetLooks.model(HELD_LOOKS[name].Name)
		else nil
	local droneBase = drone and drone:FindFirstChild("Base")
	if drone and drone:IsA("Model") and droneBase and droneBase:IsA("BasePart") then
		-- the drone, small, hovering over the hand on a weld ("Hover"), each propeller on its own
		local copy = drone:Clone()
		local base = copy:FindFirstChild("Base") :: BasePart
		copy.PrimaryPart = base
		copy:ScaleTo(0.4)
		copy:PivotTo(below * CFrame.new(0, -base.Size.Y / 2, 0))
		for _, item in copy:GetDescendants() do
			if item:IsA("JointInstance") then
				item:Destroy()
			end
		end
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				loose(item)
				if item ~= base then
					local joint = weld(base, item, "Hold")
					if item.Name == "Propeller" then
						record.spins[joint] = joint.C0
					end
					item.Parent = base
				end
			end
		end
		base.Name = "AbilityOrb"
		record.hover = weld(hand, base, "Hover")
		record.rest = (record.hover :: Weld).C0
		base.Parent = character
		copy:Destroy()
		loopSound(base, "DroneHum", 0.25, 2.6, 40) -- a quiet whir in the hand
		record.item = base
	elseif ball and ball:IsA("BasePart") then
		local copy = ball:Clone()
		if EnemyFlames.isEnemyBody(character) then
			EnemyFlames.blue(copy)
		end
		loose(copy)
		copy.CFrame = below * CFrame.new(0, -copy.Size.Y / 2, 0)
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				loose(item)
				weld(copy, item, "Hold")
			end
		end
		copy.Name = "AbilityOrb"
		weld(hand, copy, "Hold")
		copy.Parent = character
		record.item = copy
	elseif spark then
		-- the Shock's gadget or the Dropcam, its back in the palm, or the rock (the HandBall, as made)
		loose(spark)
		spark.CFrame = if name == "Shock" or name == "Dropcam"
			then below * CFrame.new(0, -spark.Size.Z / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
			elseif HELD_LOOKS[name] then below * CFrame.new(0, 0.1 - HELD_LOOKS[name].Off * spark.Size.Y, 0) * CFrame.Angles(math.pi, 0, 0) * HELD_LOOKS[name].Turn -- (the hand's down is its up)
			else below * CFrame.new(0, -0.3, 0)
		spark.Name = "AbilityOrb"
		weld(hand, spark, "Hold")
		spark.Parent = character
		if name == "Shock" then
			loopSound(spark, "TeslaLoop", 0.15, 1.5, 35) -- a crackle in the hand
		end
		record.item = spark
	else
		local color = COLORS[name] or Color3.new(1, 1, 1)
		local orb = Instance.new("Part")
		orb.Name = "AbilityOrb"
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.one * 0.7
		orb.Material = Enum.Material.Neon
		orb.Color = color
		orb.Transparency = 0.1
		loose(orb)
		orb.CFrame = below * CFrame.new(0, -0.3, 0)
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = color, 6, 1.5
		glow.Parent = orb
		weld(hand, orb, "Hold")
		orb.Parent = character
		record.item = orb
	end
	held[character] = record
end

local function refresh(character: Instance)
	if not character:IsA("Model") then
		return
	end
	local name = character:GetAttribute("HeldAbility")
	local had = held[character]
	if had and (had.name ~= name or not had.item.Parent) then
		drop(character)
		had = nil
	end
	if not had and type(name) == "string" and CollectionService:HasTag(character, HELD_TAG) then
		makeHeld(character, name)
	end
end

local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watch(character: Instance)
	if Bodies.isConcealed(character) then
		return -- its puppet is drawn instead (PuppetController)
	end
	refresh(character)
	if character:IsA("Model") and not watched[character] then
		watched[character] = true
		character:GetAttributeChangedSignal("HeldAbility"):Connect(function()
			refresh(character)
		end)
	end
end

local function updateHeld()
	local t = os.clock()
	for _, character in CollectionService:GetTagged(HELD_TAG) do
		if character:GetAttribute("HeldAbility") == "Soothe" and not held[character :: Model] and not Bodies.isConcealed(character) then
			refresh(character)
		end
	end
	for character, record in held do
		if not character.Parent or not record.item.Parent then
			drop(character)
			continue
		end
		local hover = record.hover
		if hover and record.rest then
			local phase = t + record.phase
			local bob = math.sin(phase * 3) * BOB
			local rock = CFrame.Angles(math.sin(phase * 2.1) * 0.08, 0, math.sin(phase * 1.7) * 0.1)
			hover.C0 = record.rest * CFrame.new(0, -(LIFT + bob), 0) * rock -- the hand's down is the drone's up
		end
		for joint, rest in record.spins do
			joint.C0 = rest * CFrame.Angles(0, (t + record.phase) * SPIN, 0)
		end
	end
end

function AbilityLooksController.init(_self)
	-- what the server says to show (AbilityController.fx)
	local fx = AbilityFx :: any
	fx.flameWallStart = flameWallStart
	fx.flamePiece = flamePiece
	fx.flameIgnite = flameIgnite
	fx.flameDrop = flameDrop
	fx.waterWall = waterWall
	fx.waterWallState = waterWallState
	fx.wallsClear = wallsClear
	fx.riftPortal = riftPortal
	fx.riftClose = riftClose
	fx.riftTravel = riftTravel
	fx.shockThrow = shockThrow
	fx.shockZap = shockZap
	fx.shockFuse = shockFuse
	fx.shockBurst = shockBurst
	fx.shockEnd = shockEnd
	fx.mudThrow = mudThrow
	fx.mudLand = mudLand
	fx.mudEnd = mudEnd
	fx.scanWave = scanWave
	fx.scanThrow = scanThrow
	fx.crackersOn = crackersOn
	fx.crackersPop = crackersPop
	fx.crackersOff = crackersOff
	fx.stimShot = function(id: number, to: Vector3, target: any, healed: number, struck: boolean, reloads: boolean)
		StimLooks.fired(id, to, target, healed, struck, reloads)
		if id == Players.LocalPlayer.UserId and target ~= nil then
			StimRushController:flash() -- (into ourselves it is a whole rush, which that controller sees by itself)
		end
	end
	fx.orbOut = orbOut
	fx.sootheOn = sootheOn
	fx.soothePulse = soothePulse
	fx.sootheOff = sootheOff
end

function AbilityLooksController.start(_self)
	CollectionService:GetInstanceAddedSignal(HELD_TAG):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(HELD_TAG):Connect(function(character)
		if character:IsA("Model") then
			drop(character)
		end
	end)
	for _, character in CollectionService:GetTagged(HELD_TAG) do
		watch(character)
	end
	CollectionService:GetInstanceAddedSignal(AIM_TAG):Connect(aimOn)
	CollectionService:GetInstanceRemovedSignal(AIM_TAG):Connect(aimOff)
	for _, character in CollectionService:GetTagged(AIM_TAG) do
		aimOn(character)
	end
	CollectionService:GetInstanceAddedSignal(ARMOR_TAG):Connect(armorOn)
	CollectionService:GetInstanceRemovedSignal(ARMOR_TAG):Connect(armorOff)
	for _, character in CollectionService:GetTagged(ARMOR_TAG) do
		armorOn(character)
	end
	CollectionService:GetInstanceAddedSignal(EnemyFlames.Tag):Connect(orbOn)
	RunService.RenderStepped:Connect(function(dt)
		updateWalls(dt)
		updateHeld()
		updateShocks()
		updateMuds()
		updateDaze()
	end)
	-- their pictures ahead of time, or the first of each would show without them
	task.spawn(function()
		local effects = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Effects")
		ContentProvider:PreloadAsync(effects:GetChildren())
	end)
end

return AbilityLooksController
