-- Short-lived visuals, all local to this client: bullet tracers, muzzle flash and smoke,
-- impacts that depend on the surface, bullet holes, and ejected casings and magazines.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local GunStats = require(Shared:WaitForChild("GunStats"))
local Echo = require(Shared:WaitForChild("Echo"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))
local Volume = require(Shared:WaitForChild("Volume"))
local RoundController = require(script.Parent.RoundController)

local camera = workspace.CurrentCamera
local rng = Random.new()

-- Built-in textures, so nothing has to be uploaded.
local FIREBALL_TEXTURE = "rbxasset://textures/particles/explosion01_core_main.dds"
local GLOW_TEXTURE = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- a soft white dot
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
-- A white dot, tinted to suit the surface. An image used here needs a wide clear border: its edge
-- pixels get stretched over the rest of the wall, and from far away the whole image blurs into them (see HOLE_MIN_PIXELS).
local HOLE_TEXTURE = GLOW_TEXTURE
local HOLE_TEXTURE_FILL = 0.3 -- how much of the image's width the dot takes up
local HOLE_MIN_PIXELS = 12 -- an image narrower than this on screen starts to blur over the wall, so discs take over

local TRACER_SPEED = 950 -- studs per second, about what a .45 round does
local TRACER_LENGTH = 7
local WHIZZ_FROM = 3 -- studs the bullet must have flown by then, so a shooter beside us firing away makes none
local WHIZZ_DISTANCE = 12 -- studs from your head that a miss can be heard going past
local TRACER_WIDTH = 0.0025 -- per stud from the camera, so the streak stays about 2 px wide at any range
local GRAVITY = Vector3.new(0, -80, 0)
local SHELL_LIFETIME = 2.5
local CASING_SOUND = "BulletCase" -- in Assets.Sounds, when a casing hits the floor
local CASING_MIN_SPEED = 4 -- studs/second into the floor; slower than that it is only rolling
local MAG_LIFETIME = 4
local HOLE_LIFETIME = 10
local MAX_HOLES = 60
local HOLE_RANGE = 200 -- holes further off than this aren't made
local MAX_DECAL_HOLES = 6 -- decals are expensive: only this many at once, the oldest is removed for a new one
local MAX_HOLES_PER_PART = 20 -- each decal is drawn over the whole face, so they add up on a big wall
local FLESH_EFFECT = "ContactFlesh" -- in Assets.Effects: an Attachment of emitters (EmitCount, EmitDelay) and a sound
local FLESH_NEAR, FLESH_FAR = 8, 70 -- studs its sound is heard from
local MAX_FLESH = 24 -- at once; the oldest is taken over when there are more
local IMPACT_POOL_SIZE = 24 -- a few shotgun blasts' worth
local BRASS = Color3.fromRGB(196, 152, 72)
local SHELL_SCALE = Vector3.new(0.72, 0.82, 0.82) -- the kit's casing is oversized for a .45
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- How surfaces react to a hit. Materials not listed count as "hard" (concrete, brick, plastic...).
local SURFACES = {
	metal = { "Metal", "DiamondPlate", "CorrodedMetal", "Foil" },
	wood = { "Wood", "WoodPlanks" },
	soft = { "Grass", "LeafyGrass", "Ground", "Mud", "Sand", "Snow", "Salt" },
	glass = { "Glass", "Ice", "Glacier" },
	cloth = { "Fabric", "Carpet", "Leather", "Rubber", "Cardboard" },
}

local EffectsController = {}

EffectsController.muted = false -- set while the kill cam plays: nothing new that happens is drawn

local tracers = {}
local loose = {} -- casings and magazines falling or lying on the floor
-- Oldest first: { on = the part hit, pieces = everything it is drawn with }, and on blocks also
-- { decals, discs, offsets = where the discs sit on the part, cframe = where the part was, width = of the smallest image }
local holes: { any } = {}
local holeLayer = 10 -- ZIndex of the newest hole, so it is drawn over older ones
local lights = {} -- [PointLight] = when to switch it off
local hotMuzzles = {} -- [muzzle fx] = true while the barrel still smokes
local impactPool = {}
local nextImpact = 0
local muzzleByTool = setmetatable({}, { __mode = "k" })
local looseParams = RaycastParams.new()
looseParams.FilterType = Enum.RaycastFilterType.Exclude

local surfaceKind = {} -- [Enum.Material] = a key of SURFACES
for kind, names in SURFACES do
	for _, name in names do
		local ok, material = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and material then
			surfaceKind[material] = kind
		end
	end
end

-- keypoints(time0, value0, time1, value1, ...)
local function keypoints(...: number): NumberSequence
	local values = { ... }
	local list = {}
	for i = 1, #values, 2 do
		table.insert(list, NumberSequenceKeypoint.new(values[i], values[i + 1]))
	end
	return NumberSequence.new(list)
end

local function emitter(properties: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for key, value in properties do
		(e :: any)[key] = value
	end
	return e
end

-- A frame at `position` whose +Y points along `normal`.
local function facing(position: Vector3, normal: Vector3): CFrame
	local right = normal:Cross(Vector3.zAxis)
	if right.Magnitude < 1e-3 then
		right = normal:Cross(Vector3.xAxis)
	end
	right = right.Unit
	return CFrame.fromMatrix(position, right, normal, right:Cross(normal))
end

local function surfaceColor(result: RaycastResult): Color3
	local hit = result.Instance
	if hit == workspace.Terrain then
		local ok, color = pcall(workspace.Terrain.GetMaterialColor, workspace.Terrain, result.Material)
		return if ok then color else Color3.fromRGB(120, 110, 100)
	end
	return hit.Color
end

local function newImpactFx()
	local attachment = Instance.new("Attachment")
	attachment.Name = "ImpactFx"
	-- hot streaks off metal (and now and then off stone)
	local sparks = emitter({
		Name = "Sparks",
		Texture = GLOW_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.06, 0.2),
		Speed = NumberRange.new(15, 35),
		SpreadAngle = Vector2.new(60, 60),
		Drag = 4,
		Acceleration = GRAVITY,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = keypoints(0, 2, 1, 2),
		Size = keypoints(0, 0.05, 1, 0.01),
		Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 140, 40)),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 6,
	})
	sparks.Parent = attachment
	-- bits of whatever was hit: chips, splinters, clods, shards
	local chips = emitter({
		Name = "Chips",
		Texture = GLOW_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.35, 0.7),
		Speed = NumberRange.new(6, 16),
		SpreadAngle = Vector2.new(50, 50),
		Drag = 2,
		Acceleration = GRAVITY,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-400, 400),
		Size = keypoints(0, 0.05, 1, 0.04),
		Transparency = keypoints(0, 0, 0.8, 0, 1, 1),
		LightEmission = 0,
		LightInfluence = 1,
	})
	chips.Parent = attachment
	local dust = emitter({
		Name = "Dust",
		Texture = SMOKE_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.4, 0.9),
		Speed = NumberRange.new(2, 7),
		SpreadAngle = Vector2.new(30, 30),
		Drag = 5,
		Acceleration = Vector3.new(0, -1.5, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
		Size = keypoints(0, 0.15, 1, 0.9),
		Transparency = keypoints(0, 0.3, 1, 1),
		LightInfluence = 1,
	})
	dust.Parent = attachment
	-- off a team barrier: blue electric sparks, and a quick glow where it was hit
	local zap = emitter({
		Name = "Zap",
		Texture = GLOW_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.12, 0.4),
		Speed = NumberRange.new(14, 42),
		SpreadAngle = Vector2.new(75, 75),
		Drag = 5,
		Acceleration = GRAVITY * 0.5,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = keypoints(0, 2.2, 1, 2),
		Size = keypoints(0, 0.09, 1, 0.01),
		Color = ColorSequence.new(Color3.fromRGB(205, 235, 255), Color3.fromRGB(40, 120, 255)),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 6,
	})
	zap.Parent = attachment
	local zapGlow = emitter({
		Name = "ZapGlow",
		Texture = GLOW_TEXTURE,
		Lifetime = NumberRange.new(0.12, 0.16),
		Speed = NumberRange.new(0),
		Size = keypoints(0, 0.5, 0.3, 1.6, 1, 2),
		Transparency = keypoints(0, 0.35, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(70, 150, 255)),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 2,
		ZOffset = 0.2,
	})
	zapGlow.Parent = attachment
	attachment.Parent = workspace.Terrain
	return { attachment = attachment, sparks = sparks, chips = chips, dust = dust, zap = zap, zapGlow = zapGlow }
end

-- One flat disc of a bullet hole, `lift` studs off the surface frame `base`.
local function disc(base: CFrame, color: Color3, diameter: number, lift: number): Part
	local part = Instance.new("Part")
	part.Name = "BulletHole"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.01, diameter, diameter)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.CFrame = base * CFrame.new(lift, 0, 0)
	part.Parent = camera
	return part
end

-- Where `result` hit a block: the face, how far across and down it (0 to 1), and its size in studs.
-- Nil for shapes that don't have flat rectangular faces to put a decal on.
local function blockFace(result: RaycastResult): (Enum.NormalId?, Vector2, Vector2)
	local part = result.Instance
	if not part:IsA("Part") or part.Shape ~= Enum.PartType.Block or part:FindFirstChildWhichIsA("DataModelMesh") then
		return nil, Vector2.zero, Vector2.zero
	end
	local size = part.Size
	local normal = part.CFrame:VectorToObjectSpace(result.Normal)
	local at = part.CFrame:PointToObjectSpace(result.Position) / size
	if math.abs(normal.Z) > 0.9 then
		local front = normal.Z < 0
		local u = if front then 0.5 - at.X else 0.5 + at.X
		return if front then Enum.NormalId.Front else Enum.NormalId.Back, Vector2.new(u, 0.5 - at.Y), Vector2.new(size.X, size.Y)
	elseif math.abs(normal.X) > 0.9 then
		local right = normal.X > 0
		local u = if right then 0.5 - at.Z else 0.5 + at.Z
		return if right then Enum.NormalId.Right else Enum.NormalId.Left, Vector2.new(u, 0.5 - at.Y), Vector2.new(size.Z, size.Y)
	end
	local top = normal.Y > 0
	local u = if top then 0.5 - at.X else 0.5 + at.X
	return if top then Enum.NormalId.Top else Enum.NormalId.Bottom, Vector2.new(u, 0.5 - at.Z), Vector2.new(size.X, size.Z)
end

-- A circle on one face of a block: the image is shrunk until its dot is `diameter` wide, and slid to `at`.
-- It doesn't repeat, so the rest of the face stays clear.
local function holeDecal(part: Instance, face: Enum.NormalId, at: Vector2, faceSize: Vector2, color: Color3, diameter: number): Decal
	local scale = faceSize / (diameter / HOLE_TEXTURE_FILL)
	local decal = Instance.new("Decal")
	decal.Name = "BulletHole"
	decal.Face = face
	decal.Texture = HOLE_TEXTURE
	decal.Color3 = color
	decal.UVScale = scale
	decal.UVOffset = Vector2.one * 0.5 - at * scale
	holeLayer += 1
	decal.ZIndex = holeLayer
	decal.Parent = part
	return decal
end

local function removeHole(index: number)
	local hole = holes[index]
	table.remove(holes, index)
	for _, piece in hole.pieces do
		piece:Destroy()
	end
end

-- Whether a direction from the camera is on screen (a little margin for the corners).
local function inView(direction: Vector3): boolean
	local vertical = math.rad(camera.FieldOfView) / 2
	local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local corner = math.atan(math.tan(vertical) * math.sqrt(1 + aspect * aspect)) + 0.15
	return corner >= math.pi / 2 or direction:Dot(camera.CFrame.LookVector) >= math.cos(corner)
end

-- Up close a hole on a block is its decals, further off its discs; both follow the part if it moves.
local function updateHole(hole: any)
	local part = hole.on
	if hole.cframe ~= part.CFrame then
		hole.cframe = part.CFrame
		for i, piece in hole.discs do
			piece.CFrame = part.CFrame * hole.offsets[i]
		end
	end
	local offset = hole.discs[1].Position - camera.CFrame.Position
	local distance = math.max(offset.Magnitude, 0.1)
	-- only what is in front of the camera is drawn
	local mode = 0 -- hidden
	if inView(offset / distance) then
		local perStud = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)) * distance)
		local slant = math.abs(hole.discs[1].CFrame.RightVector:Dot(offset / distance)) -- narrower seen from the side
		mode = if hole.width and hole.width * perStud * slant >= HOLE_MIN_PIXELS then 1 else 2 -- decals up close, discs further
	end
	if mode ~= hole.mode then
		hole.mode = mode
		for _, decal in hole.decals do
			decal.LocalTransparencyModifier = if mode == 1 then 0 else 1
		end
		for _, piece in hole.discs do
			piece.LocalTransparencyModifier = if mode == 2 then 0 else 1
		end
	end
end

-- A dark core, inside a lighter rim of chipped surface when `rimColor` is given.
-- Blocks get decals with discs for a distance; anything else (terrain, meshes, round parts) just discs.
local function addHole(result: RaycastResult, coreColor: Color3, coreSize: number, rimColor: Color3?, rimSize: number?)
	local part = result.Instance
	local away = result.Position - camera.CFrame.Position
	if away.Magnitude > HOLE_RANGE or (away.Magnitude > 3 and not inView(away.Unit)) then
		return -- not in front of us, so nobody would see it
	end
	local scale = rng:NextNumber(0.85, 1.15)
	-- a cylinder's axis is its X: turn it to stick out of the surface
	local base = facing(result.Position, result.Normal) * CFrame.Angles(0, 0, math.pi / 2)
	local discs: { BasePart } = {}
	if rimColor and rimSize then
		table.insert(discs, disc(base, rimColor, rimSize * scale, 0.008))
	end
	table.insert(discs, disc(base, coreColor, coreSize * scale, 0.011))

	local pieces: { Instance } = table.clone(discs) :: any
	local hole: any = { on = part, pieces = pieces, decals = {}, discs = discs, offsets = {}, cframe = part.CFrame }
	for i, piece in discs do
		hole.offsets[i] = part.CFrame:ToObjectSpace(piece.CFrame)
	end
	local face, at, faceSize = blockFace(result)
	if face then
		local decals: { Instance } = {}
		if rimColor and rimSize then
			table.insert(decals, holeDecal(part, face, at, faceSize, rimColor, rimSize * scale))
		end
		table.insert(decals, holeDecal(part, face, at, faceSize, coreColor, coreSize * scale))
		table.move(decals, 1, #decals, #pieces + 1, pieces)
		hole.decals = decals
		hole.width = coreSize * scale / HOLE_TEXTURE_FILL
	end
	updateHole(hole)

	-- forget the ones that have faded, then make room
	local oldest, count = nil, 0
	for i = #holes, 1, -1 do
		if not holes[i].pieces[1].Parent then
			table.remove(holes, i)
			oldest = oldest and oldest - 1
		elseif face and holes[i].on == part then
			oldest, count = i, count + 1
		end
	end
	if oldest and count >= MAX_HOLES_PER_PART then
		removeHole(oldest)
	elseif #holes >= MAX_HOLES then
		removeHole(1)
	end
	if face then
		local decalHoles, first = 0, nil
		for i, other in holes do
			if #other.decals > 0 then
				decalHoles += 1
				first = first or i
			end
		end
		if first and decalHoles >= MAX_DECAL_HOLES then
			removeHole(first)
		end
	end
	table.insert(holes, hole)

	local fade = TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, HOLE_LIFETIME - 1.5)
	for _, piece in pieces do
		TweenService:Create(piece, fade, { Transparency = 1 }):Play()
		Debris:AddItem(piece, HOLE_LIFETIME)
	end
end

-- Moves a tracer along its path. Returns false once its tail has reached the end.
-- The streak covers all the ground the bullet crossed since the last frame, like motion blur:
-- on its first frame it reaches back to the muzzle, and it never skips a stretch.
local function stepTracer(tracer, dt: number): boolean
	local before = tracer.traveled
	tracer.traveled += TRACER_SPEED * dt
	local headAt = math.min(tracer.traveled, tracer.distance)
	local tailAt = math.clamp(math.min(before, tracer.traveled - TRACER_LENGTH), 0, tracer.distance)
	local head = tracer.from + tracer.direction * headAt
	tracer.head.WorldPosition = head
	tracer.tail.WorldPosition = tracer.from + tracer.direction * tailAt
	local width = math.max(0.02, (head - camera.CFrame.Position).Magnitude * TRACER_WIDTH)
	tracer.beam.Width0 = width * 0.25
	tracer.beam.Width1 = width
	return tailAt < tracer.distance
end

-- The rotation that lays something on a surface with normal `normal`: thinnest side down,
-- turned as little as possible from `rotation`.
local function lyingFlat(rotation: CFrame, size: Vector3, normal: Vector3): CFrame
	local thin = if size.X <= size.Y and size.X <= size.Z
		then rotation.RightVector
		elseif size.Y <= size.Z then rotation.UpVector
		else rotation.LookVector
	if thin:Dot(normal) < 0 then
		thin = -thin
	end
	local axis = thin:Cross(normal)
	if axis.Magnitude < 1e-4 then
		return rotation
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(thin:Dot(normal), -1, 1))) * rotation
end

-- Falls, bounces, tips over and comes to rest lying flat on the floor.
local function stepLoose(item, dt: number)
	if item.resting then
		return
	end
	item.velocity += GRAVITY * dt
	local position = item.cframe.Position
	local rotation = item.cframe.Rotation
	local move = item.velocity * dt
	local hit = workspace:Raycast(position, move, looseParams)
	if hit then
		-- bounce, losing most of the speed
		position = hit.Position + hit.Normal * item.radius
		local v = item.velocity
		if item.sound and hit.Normal.Y > 0.6 then
			local speed = -v:Dot(hit.Normal)
			if speed > CASING_MIN_SPEED then
				WorldSound.play(item.sound, hit.Position, 0.15, 8, 70, math.clamp(speed / 30, 0.25, 1))
			end
		end
		item.velocity = (v - 2 * v:Dot(hit.Normal) * hit.Normal) * 0.3
		item.spin *= 0.35
		if hit.Normal.Y > 0.6 then
			-- on a floor (not a wall): tip toward lying flat, and stop once slow
			local flat = lyingFlat(rotation, item.part.Size, hit.Normal)
			item.resting = item.velocity.Magnitude < 2
			rotation = if item.resting then flat else rotation:Lerp(flat, 0.5)
		end
	else
		position += move
		local turn = item.spin * dt
		rotation *= CFrame.Angles(turn.X, turn.Y, turn.Z)
	end
	item.cframe = CFrame.new(position) * rotation
	item.part.CFrame = item.cframe
end

local function update(dt: number)
	for i = #holes, 1, -1 do
		local hole = holes[i]
		if not hole.on:IsDescendantOf(workspace) or not hole.on.CanQuery then
			removeHole(i) -- the part is gone (or a team wall has dropped), and its holes with it
		elseif hole.discs[1].Parent then
			updateHole(hole)
		else
			table.remove(holes, i) -- faded away
		end
	end

	for i = #tracers, 1, -1 do
		local tracer = tracers[i]
		if not stepTracer(tracer, dt) then
			tracer.head:Destroy()
			tracer.tail:Destroy()
			tracers[i] = tracers[#tracers]
			tracers[#tracers] = nil
		end
	end

	local now = os.clock()
	for light, offAt in lights do
		if now >= offAt then
			light.Enabled = false
			lights[light] = nil
		end
	end

	-- a hot barrel keeps smoking for a while after a burst
	for fx in hotMuzzles do
		fx.heat = math.max(0, fx.heat - dt * 0.5)
		local smoking = fx.heat > 0.1 and now - fx.lastShot > 0.2
		fx.haze.Rate = if smoking then fx.heat * 16 else 0
		if fx.heat <= 0 or not fx.haze.Parent then
			fx.haze.Rate = 0
			hotMuzzles[fx] = nil
		end
	end

	if #loose > 0 then
		-- falling magazines and casings go through every character (and body), the reloader's too: not onto them
		local passThrough: { Instance } = { camera }
		for _, model in workspace:GetChildren() do
			if model:IsA("Model") and (model.Name == "Body" or model:FindFirstChildOfClass("Humanoid")) then
				table.insert(passThrough, model)
			end
		end
		looseParams.FilterDescendantsInstances = passThrough
		for i = #loose, 1, -1 do
			local item = loose[i]
			item.age += dt
			if item.age >= item.lifetime then
				item.part:Destroy()
				loose[i] = loose[#loose]
				loose[#loose] = nil
				continue
			end
			stepLoose(item, dt)
			local fade = item.age - (item.lifetime - 0.4)
			if fade > 0 then
				item.part.Transparency = fade / 0.4
			end
		end
	end
end

-- A streak that flies from `from` to `to` at bullet speed.
-- `by` is the name of whoever else fired it.
function EffectsController.tracer(_self, from: Vector3, to: Vector3, by: string?)
	if ReplayLog.ignoring() then
		return -- nothing new shows during the kill cam
	end
	ReplayLog.event("tracer", by, { from = from, to = to })
	local offset = to - from
	local distance = offset.Magnitude
	if distance < 1 then
		return
	end
	local tail = Instance.new("Attachment")
	local head = Instance.new("Attachment")
	local beam = Instance.new("Beam")
	beam.Attachment0 = tail
	beam.Attachment1 = head
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 4
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 110, 50), Color3.fromRGB(255, 205, 150))
	beam.Transparency = keypoints(0, 1, 0.7, 0.45, 1, 0)
	beam.Parent = tail
	tail.Parent = workspace.Terrain
	head.Parent = workspace.Terrain
	local tracer = {
		from = from,
		direction = offset / distance,
		distance = distance,
		traveled = 0,
		head = head,
		tail = tail,
		beam = beam,
	}
	stepTracer(tracer, 0) -- both ends at the muzzle; update() moves it this same frame
	table.insert(tracers, tracer)
end

-- Which rounds are tracers: one in the gun's TracerEvery, plus the last three in the
-- magazine, which tell the shooter it is nearly empty. `ammoLeft` is the count after the shot.
function EffectsController.isTracer(_self, cfg, ammoLeft: number): boolean
	if cfg and not cfg.Tracers then
		return false
	end
	local every = cfg and cfg.TracerEvery or 1
	return ammoLeft % every == 0 or ammoLeft < 3
end

-- Flash, smoke and light for a gun's Muzzle attachment (its -Z points out of the barrel).
-- Pass the result to muzzleFlash().
function EffectsController.muzzle(_self, attachment: Attachment)
	local function add(properties): ParticleEmitter
		local e = emitter(properties)
		e.Parent = attachment
		return e
	end
	local fx = {
		heat = 0,
		lastShot = 0,
		-- a small fireball, gone within two frames
		flash = add({
			Name = "MuzzleFlash",
			Texture = FIREBALL_TEXTURE,
			LockedToPart = true,
			Lifetime = NumberRange.new(0.03, 0.045),
			Speed = NumberRange.new(0),
			Rotation = NumberRange.new(0, 360),
			Size = keypoints(0, 0.22, 1, 0.38),
			Transparency = keypoints(0, 0, 1, 0.6),
			Color = ColorSequence.new(Color3.fromRGB(255, 225, 180)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 2.5,
			ZOffset = 0.3,
		}),
		-- its white-hot middle
		core = add({
			Name = "MuzzleCore",
			Texture = GLOW_TEXTURE,
			LockedToPart = true,
			Lifetime = NumberRange.new(0.02, 0.03),
			Speed = NumberRange.new(0),
			Size = keypoints(0, 0.16, 1, 0.1),
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 210)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 4,
			ZOffset = 0.4,
		}),
		-- tongues of flame out of the barrel, stretched along their path
		flames = add({
			Name = "MuzzleFlames",
			Texture = FIREBALL_TEXTURE,
			LockedToPart = true,
			EmissionDirection = Enum.NormalId.Front,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Lifetime = NumberRange.new(0.02, 0.035),
			Speed = NumberRange.new(9, 15),
			SpreadAngle = Vector2.new(12, 12),
			Size = keypoints(0, 0.12, 1, 0.05),
			Squash = keypoints(0, 1.5, 1, 1.5),
			Transparency = keypoints(0, 0.05, 1, 0.7),
			Color = ColorSequence.new(Color3.fromRGB(255, 210, 150)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 2.5,
		}),
		-- gas thrown up out of the muzzle brake
		vent = add({
			Name = "MuzzleVent",
			Texture = FIREBALL_TEXTURE,
			LockedToPart = true,
			EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Lifetime = NumberRange.new(0.02, 0.03),
			Speed = NumberRange.new(5, 8),
			SpreadAngle = Vector2.new(15, 15),
			Size = keypoints(0, 0.07, 1, 0.03),
			Squash = keypoints(0, 1, 1, 1),
			Transparency = keypoints(0, 0.2, 1, 0.8),
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 140)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 2,
		}),
		-- a puff with each shot
		smoke = add({
			Name = "MuzzleSmoke",
			Texture = SMOKE_TEXTURE,
			EmissionDirection = Enum.NormalId.Front,
			Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(1.5, 3),
			SpreadAngle = Vector2.new(12, 12),
			Drag = 3,
			Acceleration = Vector3.new(0, 1.5, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-45, 45),
			Size = keypoints(0, 0.12, 1, 0.7),
			Transparency = keypoints(0, 0.8, 1, 1),
			Color = ColorSequence.new(Color3.fromRGB(210, 210, 210)),
			LightInfluence = 1,
		}),
		-- and a thin trail curling off the hot barrel after a burst (see update)
		haze = add({
			Name = "BarrelSmoke",
			Texture = SMOKE_TEXTURE,
			EmissionDirection = Enum.NormalId.Top,
			Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(0.2, 0.6),
			SpreadAngle = Vector2.new(25, 25),
			Drag = 1,
			Acceleration = Vector3.new(0, 1, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
			Size = keypoints(0, 0.05, 1, 0.5),
			Transparency = keypoints(0, 1, 0.15, 0.86, 1, 1),
			Color = ColorSequence.new(Color3.fromRGB(225, 225, 225)),
			LightInfluence = 1,
		}),
		light = Instance.new("PointLight"),
	}
	fx.haze.Rate = 0
	fx.haze.Enabled = true
	fx.light.Name = "MuzzleLight"
	fx.light.Color = Color3.fromRGB(255, 190, 110)
	fx.light.Range = 10
	fx.light.Brightness = 2
	fx.light.Shadows = false
	fx.light.Enabled = false
	fx.light.Parent = attachment
	return fx
end

-- `cfg` is the gun's; with no Flash there is only smoke.
function EffectsController.muzzleFlash(_self, fx, cfg)
	local flash = not cfg or cfg.Flash
	if flash then
		fx.flash:Emit(1)
		fx.core:Emit(1)
		fx.flames:Emit(rng:NextInteger(2, 4))
		fx.vent:Emit(rng:NextInteger(1, 3))
	end
	if rng:NextNumber() < 0.5 then
		fx.smoke:Emit(1)
	end
	if flash then
		fx.light.Enabled = true
		lights[fx.light] = os.clock() + 0.03
	end
	fx.heat = math.min(fx.heat + 0.07, 1.6)
	fx.lastShot = os.clock()
	hotMuzzles[fx] = true
end

-- Blood where a bullet hit a person: Assets.Effects.ContactFlesh, put on the part that was hit (so it moves
-- with them) at the spot and facing out of the wound, where it emits once. The effects are made once and kept
-- (fleshFree, with no parent) to be put on the next hit, rather than cloned and destroyed every time; one that
-- has finished, or whose body is gone, comes back to the cache. False when there is no such effect, and the
-- caller makes do.
type Flesh = { effect: Attachment, emitters: { ParticleEmitter }, sounds: { { sound: Sound, speed: number } }, longest: number, token: number }
local fleshFree: { Flesh } = {}
local fleshBusy: { Flesh } = {} -- on someone now, oldest first

local function newFlesh(source: Attachment): Flesh
	local effect = source:Clone()
	local flesh: Flesh = { effect = effect, emitters = {}, sounds = {}, longest = 0, token = 0 }
	for _, item in effect:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.LockedToPart = true -- the particles stay with the body
			item.Enabled = false
			table.insert(flesh.emitters, item)
			flesh.longest = math.max(flesh.longest, ((item:GetAttribute("EmitDelay") or 0) :: number) + item.Lifetime.Max)
		elseif item:IsA("Sound") then
			item.SoundGroup = Volume.group()
			item.RollOffMode = Enum.RollOffMode.InverseTapered
			item.RollOffMinDistance = FLESH_NEAR
			item.RollOffMaxDistance = FLESH_FAR
			item.Looped = false
			table.insert(flesh.sounds, { sound = item, speed = item.PlaybackSpeed })
			flesh.longest = math.max(flesh.longest, item.TimeLength)
		end
	end
	return flesh
end

-- Takes it off whoever it was on and keeps it for later. A body that has been destroyed took the effect with
-- it, which can't be put back: that one is simply let go.
local function releaseFlesh(flesh: Flesh)
	local index = table.find(fleshBusy, flesh)
	if index then
		table.remove(fleshBusy, index)
	end
	flesh.token += 1 -- any wait still running for the last use no longer applies
	if not flesh.effect.Parent then
		return -- its body was destroyed (a puppet hidden, say), and it with it
	end
	local ok = pcall(function()
		for _, emitter in flesh.emitters do
			emitter:Clear()
		end
		for _, item in flesh.sounds do
			item.sound:Stop()
		end
		flesh.effect.Parent = nil
	end)
	if ok then
		table.insert(fleshFree, flesh)
	end
end

local function flesh(result: RaycastResult): boolean
	local source = ReplicatedStorage.Assets.Effects:FindFirstChild(FLESH_EFFECT) :: Attachment?
	local part = result.Instance
	if not source or not source:IsA("Attachment") or not part:IsA("BasePart") then
		return false
	end
	-- one from the cache, or a new one; with too many in use, the oldest is taken over
	local use = table.remove(fleshFree)
	if not use then
		if #fleshBusy >= MAX_FLESH then
			releaseFlesh(fleshBusy[1])
			use = table.remove(fleshFree)
		end
		use = use or newFlesh(source)
	end
	local effect = use.effect
	effect.CFrame = part.CFrame:ToObjectSpace(facing(result.Position, result.Normal))
	effect.Parent = part -- on the body: it goes with it
	table.insert(fleshBusy, use)
	use.token += 1
	local token = use.token

	for _, emitter in use.emitters do
		local delay = (emitter:GetAttribute("EmitDelay") or 0) :: number
		task.delay(delay, function()
			if use.token == token and emitter.Parent then
				emitter:Emit((emitter:GetAttribute("EmitCount") or 10) :: number)
			end
		end)
	end
	for _, item in use.sounds do
		item.sound.PlaybackSpeed = item.speed * (1 + rng:NextNumber(-0.1, 0.1))
		item.sound.TimePosition = 0
		item.sound:Play()
		ReplayLog.sound(item.sound, result.Position)
	end
	task.delay(use.longest + 1, function()
		if use.token == token then
			releaseFlesh(use)
		end
	end)
	return true
end

-- Blood on `part` where a bullet did damage to a person (GunService says where).
function EffectsController.wound(_self, part: BasePart, position: Vector3, normal: Vector3)
	if ReplayLog.ignoring() then
		return
	end
	ReplayLog.event("wound", nil, { position = position, normal = normal })
	flesh({ Instance = part, Position = position, Normal = normal } :: any)
end

-- What a bullet does to the surface it hit: metal sparks, stone chips, wood splinters,
-- dirt sprays, glass shards; dust, and a hole. Characters only get a puff.
function EffectsController.impact(_self, result: RaycastResult)
	if EffectsController.muted then
		return -- no sparks or bullet holes
	end
	local color = surfaceColor(result)
	nextImpact = nextImpact % #impactPool + 1
	local fx = impactPool[nextImpact]
	fx.attachment.WorldCFrame = facing(result.Position, result.Normal)
	if result.Instance:FindFirstAncestor("TeamWalls") then
		fx.zap:Emit(rng:NextInteger(14, 20)) -- a barrier: electricity, and no hole
		fx.zapGlow:Emit(1)
		return
	end
	fx.dust.Color = ColorSequence.new(color:Lerp(WHITE, 0.25))
	if Ballistics.humanoidFromPart(result.Instance) then
		fx.dust:Emit(3) -- a puff only: blood comes from wound(), where the bullet did damage
		return
	end

	local kind = surfaceKind[result.Material] or "hard"
	local light, dark = color:Lerp(WHITE, 0.35), color:Lerp(BLACK, 0.4)
	fx.chips.Color = ColorSequence.new(dark)
	fx.chips.Orientation = Enum.ParticleOrientation.FacingCamera
	fx.chips.Squash = NumberSequence.new(0)
	if kind == "metal" then
		fx.sparks:Emit(rng:NextInteger(8, 14))
		fx.dust:Emit(1)
		addHole(result, Color3.new(0.05, 0.05, 0.05), 0.06, color:Lerp(WHITE, 0.55), 0.11)
	elseif kind == "wood" then
		fx.chips.Color = ColorSequence.new(light)
		fx.chips.Orientation = Enum.ParticleOrientation.VelocityParallel
		fx.chips.Squash = NumberSequence.new(2.5) -- splinters
		fx.chips:Emit(rng:NextInteger(4, 7))
		fx.dust:Emit(2)
		addHole(result, dark:Lerp(BLACK, 0.6), 0.065, light, 0.13)
	elseif kind == "soft" then
		fx.dust.Color = ColorSequence.new(color)
		fx.chips:Emit(rng:NextInteger(5, 9))
		fx.dust:Emit(rng:NextInteger(4, 6))
		addHole(result, dark:Lerp(BLACK, 0.5), 0.11)
	elseif kind == "glass" then
		fx.chips.Color = ColorSequence.new(Color3.fromRGB(230, 240, 245))
		fx.chips:Emit(rng:NextInteger(5, 8))
		addHole(result, Color3.new(0.1, 0.1, 0.1), 0.05, Color3.new(0.92, 0.95, 1), 0.17)
	elseif kind == "cloth" then
		fx.dust:Emit(2)
		addHole(result, dark:Lerp(BLACK, 0.6), 0.07)
	else -- concrete, brick, stone, plastic
		if rng:NextNumber() < 0.5 then
			fx.sparks:Emit(rng:NextInteger(1, 3))
		end
		fx.chips:Emit(rng:NextInteger(4, 7))
		fx.dust:Emit(rng:NextInteger(3, 5))
		addHole(result, dark:Lerp(BLACK, 0.7), 0.07, light, 0.15)
	end
end

-- A copy of `template` that falls and bounces on its own (anchored, so nothing touches it).
local function looseCopy(template: BasePart): BasePart
	local part = template:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("DataModelMesh") then
			child:Destroy()
		end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.LocalTransparencyModifier = 0
	part.Parent = camera
	return part
end

-- `sound` is the one that plays when it hits the floor.
local function throw(part: BasePart, cframe: CFrame, velocity: Vector3, spin: number, lifetime: number, sound: string?)
	local size = part.Size
	table.insert(loose, {
		part = part,
		cframe = cframe,
		velocity = velocity,
		spin = Vector3.new(rng:NextNumber(-spin, spin), rng:NextNumber(-spin, spin), rng:NextNumber(-spin, spin)),
		radius = math.min(size.X, size.Y, size.Z) / 2,
		age = 0,
		lifetime = lifetime,
		resting = false,
		sound = sound,
	})
end

-- Throws a brass casing out of the ejection port. `template` is the casing inside the gun.
-- Shotgun shells pass their `color` and come out fatter.
function EffectsController.ejectShell(_self, template: BasePart, from: CFrame, velocity: Vector3, color: Color3?)
	if EffectsController.muted then
		return
	end
	local part = looseCopy(template)
	part.Size = template.Size * SHELL_SCALE * (if color then Vector3.new(1.3, 1.7, 1.7) else Vector3.one)
	part.Color = color or BRASS
	part.Transparency = 0
	part.Material = if color then Enum.Material.SmoothPlastic else Enum.Material.Metal
	throw(part, from, velocity, 25, SHELL_LIFETIME, CASING_SOUND)
end

-- Lets go of a magazine: a copy of `template` drops from where it is.
function EffectsController.dropMagazine(_self, template: BasePart, from: CFrame, velocity: Vector3)
	throw(looseCopy(template), from, velocity, 3, MAG_LIFETIME)
end

-- Did a bullet that hit something at `finish` hit us? With some room, as the server saw us a moment ago.
local function hitUs(character: Model, finish: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { character }
	for _, part in workspace:GetPartBoundsInRadius(finish, 0.8, params) do
		if part.Name ~= "Collider" then -- bullets go through that one
			return true
		end
	end
	return false
end

-- The whizz of a shot going past us: the closest of its bullets, once, as it passes.
local function whizz(from: Vector3, shots: { { Vector3 } })
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local ear = camera.CFrame.Position
	local closest, nearest, travelled = nil, WHIZZ_DISTANCE, 0
	for _, shot in shots do
		local finish = shot[1]
		local path = finish - from
		local length = path.Magnitude
		if length < 1 then
			continue
		end
		for i = 2, #shot, 2 do -- it may have gone on through us
			if hitUs(character, shot[i]) then
				return
			end
		end
		local along = math.clamp((ear - from):Dot(path / length), 0, length)
		local point = from + path / length * along
		local distance = (point - ear).Magnitude
		-- one that ends in a wall beside us counts too, but not somebody beside us firing away
		if distance < nearest and along > WHIZZ_FROM then
			closest, nearest, travelled = point, distance, along
		end
	end
	if closest then
		task.delay(travelled / TRACER_SPEED, GunSounds.playWhizz, closest)
	end
end

-- Studs: other people's shots are at full volume up to the first, silent past the second
local SHOT_NEAR, SHOT_FAR = SoundConfig.Gunshot.Near, SoundConfig.Gunshot.Far

-- Other players' shots: flash on their gun, and a tracer and an impact for each bullet or pellet.
-- Each of `shots` is one bullet: where it ended, then the position and normal of every surface it
-- went into or came out of.
function EffectsController.otherShot(self, tool: any, shots: { { Vector3 } })
	if EffectsController.muted then
		return
	end
	local body = tool and tool:FindFirstChild("gun")
	local muzzle = body and body:FindFirstChild("Muzzle")
	if not muzzle then
		return
	end
	local fx = muzzleByTool[tool]
	if not fx or fx.flash.Parent ~= muzzle then -- a new one comes with new attachments
		fx = self:muzzle(muzzle)
		muzzleByTool[tool] = fx
	end
	local cfg = GunStats.of(tool)
	self:muzzleFlash(fx, cfg)

	local from = muzzle.WorldPosition
	local traced = self:isTracer(cfg, tool:GetAttribute("Ammo") or 0)
	for _, shot in shots do
		if traced then
			self:tracer(from, shot[1], tool.Parent.Name)
		end
		for i = 2, #shot, 2 do
			local position, normal = shot[i], shot[i + 1]
			local result = Ballistics.cast(position + normal * 0.3, -normal, 0.6, { tool.Parent })
			if result then
				self:impact(result)
			end
		end
	end

	local owner = Bodies.ownerOf(tool.Parent)
	if RoundController:isMuted(if owner and owner:IsA("Player") then owner else nil) then
		return
	end
	whizz(from, shots)

	local s = cfg and GunSounds.new(cfg, "Fire")
	if s then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = SHOT_NEAR
		s.RollOffMaxDistance = SHOT_FAR * cfg.Loudness
		s.Parent = body
		Echo.apply(s, from, { tool.Parent })
		GunSounds.playShot(s, cfg, s.PlaybackSpeed)
		ReplayLog.sound(s, from, tool.Parent.Name, nil, nil, true)
		Debris:AddItem(s, 4)
	end
end

-- Called for a shot by someone we aren't shown (GunService): only its sound, from where it was fired. `attrs` are
-- the gun's, which say what it sounds like.
function EffectsController.heardShot(_self, from: Vector3, attrs: { [string]: any })
	if EffectsController.muted or typeof(from) ~= "Vector3" or type(attrs) ~= "table" then
		return
	end
	local standIn = Instance.new("Configuration")
	for name, value in attrs do
		standIn:SetAttribute(name, value)
	end
	local cfg = GunStats.of(standIn)
	standIn:Destroy()
	local s = cfg and GunSounds.new(cfg, "Fire")
	if not s then
		return
	end
	local holder = Instance.new("Attachment")
	holder.Position = from
	holder.Parent = workspace.Terrain
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = SHOT_NEAR
	s.RollOffMaxDistance = SHOT_FAR * cfg.Loudness
	s.Parent = holder
	Echo.apply(s, from, {})
	GunSounds.playShot(s, cfg, s.PlaybackSpeed)
	Debris:AddItem(holder, 4)
end

function EffectsController.init(_self)
	for _ = 1, IMPACT_POOL_SIZE do
		table.insert(impactPool, newImpactFx())
	end
end

function EffectsController.start(_self)
	-- right after GunController (Camera + 2), so a shot fired this frame is drawn this frame
	RunService:BindToRenderStep("EffectsController", Enum.RenderPriority.Camera.Value + 3, update)
	task.spawn(function()
		ContentProvider:PreloadAsync({ FIREBALL_TEXTURE, SMOKE_TEXTURE, HOLE_TEXTURE, GLOW_TEXTURE })
	end)
end

return EffectsController
