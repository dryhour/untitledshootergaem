-- Short-lived visuals, all local to this client: bullet tracers, muzzle flash and smoke,
-- impacts that depend on the surface, bullet holes, and ejected casings and magazines.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Audio = require(Shared:WaitForChild("Audio"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local Ground = require(Shared:WaitForChild("Ground"))
local GrenadeConfig = require(Shared:WaitForChild("GrenadeConfig"))
local GunStats = require(Shared:WaitForChild("GunStats"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local KnifeConfig = require(Shared:WaitForChild("KnifeConfig"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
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
local MAX_FLESH = 24 -- at once; the oldest is taken over when there are more
local IMPACT_POOL_SIZE = 24 -- a few shotgun blasts' worth
local CLOUDS = { metal = 1, wood = 1, soft = 3, glass = 0, cloth = 1, hard = 2 } -- big slow puffs of dust off each surface
local COVER_DUST = Color3.fromRGB(104, 94, 82) -- what comes off cover that bullets can break: darker than it, to show against it
local COVER_DUST_EVERY = 0.03 -- seconds between full puffs of that: the other pellets of a shell add a little each
local KICK_POOL = 6 -- puffs off the floor under a muzzle at once (kickDust)
local KICK_REACH = 7 -- studs below the muzzle that it still blows dust up from
local LAND_POOL = 4 -- people landing on sand at once (landDust)
-- A foot in the thin water on a wet floor (splash). The pictures: art/vfx/splash.py
local SPLASH_POOL = 24 -- at once: everyone running near by, each splash lasting about half a second
local SPLASH_RANGE = 110 -- studs from the camera: further off they are too small to see
local SPLASH_WIDE = 2.5 -- studs across the picture of a running step's; the water itself goes about two thirds as far
local SPLASH_FLOOR = 0.147 -- of its height, how far under its middle the floor is in it
local CROWN_TEXTURES = { "rbxassetid://110791199495475", "rbxassetid://89323476226075" }
local RIPPLE_TEXTURE = "rbxassetid://126937524690213"
local DROP_TEXTURE = "rbxassetid://138866702022649"
local KICK_EVERY = 0.05 -- seconds between them, for everyone's shots together
local MAX_SLASHES = 14 -- cuts from knives at once
local CUT_STEPS = 16 -- places along a cut where the wall is looked for
local CUT_LIFETIME = 20 -- seconds a cut stays; in sand and cloth, which close up again, SOFT_LIFETIME
local SOFT_LIFETIME = 6
local CUT_THICK = 1.35 -- how much wider a cut is than it is painted
local CUT_LONG = 2.6 -- studs a cut is, whatever knife it is from and however far off the wall is
local CUT_BEYOND = 0.6 -- and how far off its line it still goes on, round a corner
-- The cuts are all in one picture (art/vfx/cuts.py), on the Decal Assets.Effects.KnifeCut: long ones in rows CUT_ROW of its
-- height each, and the stabs along its bottom in squares a quarter of its size. Which of them each surface has:
local CUT_ROW = 96 / 1024
local CUT_ROWS = { hard = { 0, 1 }, wood = { 2, 3 }, metal = { 4, 5 }, glass = { 6 }, cloth = { 7 }, soft = { 7 } }
local STABS = { hard = 0, wood = 1, metal = 2, glass = 2, cloth = 3, soft = 3 }
local STAB_LONG = 0.55 -- studs across a stab's square; the slit is a little over half of it
-- how far the fresh edges are from the surface's own colour, toward what is under it
local FRESH = {
	hard = { Color3.new(1, 1, 1), 0.5 },
	wood = { Color3.fromRGB(224, 184, 128), 0.55 },
	metal = { Color3.new(1, 1, 1), 0.6 },
	glass = { Color3.new(1, 1, 1), 0.75 },
}
local CUT_SOUNDS = { metal = "Cover/CoverHit", wood = "Cover/WoodHit", glass = "Cover/GlassHit", soft = "Footsteps/Sand", cloth = "Footsteps/Sand", hard = "Cover/CoverHit" }
-- and of a bullet hitting them
local HIT_SOUNDS = {
	metal = "GunSounds/GunHits/HitMetal",
	wood = "GunSounds/GunHits/HitWood",
	glass = "GunSounds/GunHits/HitGlass",
	soft = "GunSounds/GunHits/HitSand",
	cloth = "GunSounds/GunHits/HitSand",
	hard = "GunSounds/GunHits/HitConcrete",
}
local HIT_EVERY = 0.03 -- seconds between those: the pellets of one shell are heard as one
local hitHeardAt = 0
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
local FLASH_RANGE, FLASH_BRIGHTNESS = 10, 2 -- a muzzle flash's light
local LIT_RANGE, LIT_BRIGHTNESS = 24, 2.5 -- and with the Muzzle flash lighting setting on, when it casts shadows too
local lights = {} -- [PointLight] = when to switch it off
local hotMuzzles = {} -- [muzzle fx] = true while the barrel still smokes
local impactPool = {}
local kickPool: { ParticleEmitter } = {}
local nextKick, kickedAt = 0, 0
local landPool: { ParticleEmitter } = {}
local nextLand = 0
type Splash = { up: Attachment, down: Attachment, crowns: { ParticleEmitter }, ripple: ParticleEmitter, drops: ParticleEmitter, mist: ParticleEmitter }
local splashPool: { Splash } = {}
local nextSplash = 0
local kickParams = RaycastParams.new()
kickParams.FilterType = Enum.RaycastFilterType.Exclude
local slashes: { { on: Instance, pieces: { BasePart } } } = {} -- cuts on walls, oldest first
local nextImpact = 0
local coverDustAt = 0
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
		Size = keypoints(0, 0.15, 1, 1.1),
		Transparency = keypoints(0, 0.3, 1, 1),
		LightInfluence = 1,
	})
	dust.Parent = attachment
	-- and a bigger puff that hangs there a little longer
	local cloud = emitter({
		Name = "Cloud",
		Texture = SMOKE_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.9, 1.7),
		Speed = NumberRange.new(1, 3.5),
		SpreadAngle = Vector2.new(35, 35),
		Drag = 3,
		Acceleration = Vector3.new(0, -0.5, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-35, 35),
		Size = keypoints(0, 0.3, 0.3, 1.4, 1, 2.3),
		Transparency = keypoints(0, 0.6, 0.4, 0.78, 1, 1),
		LightInfluence = 1,
	})
	cloud.Parent = attachment
	-- off cover that bullets can break: thick dust that bursts out and hangs, and grains of it falling
	local coverDust = emitter({
		Name = "CoverDust",
		Texture = SMOKE_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(3, 15),
		SpreadAngle = Vector2.new(60, 60),
		Drag = 5,
		Acceleration = Vector3.new(0, -1.2, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-50, 50),
		Size = keypoints(0, 0.4, 0.2, 1.5, 1, 2.8),
		Transparency = keypoints(0, 0.4, 0.3, 0.68, 1, 1),
		LightInfluence = 1,
	})
	coverDust.Parent = attachment
	local coverGrit = emitter({
		Name = "CoverGrit",
		Texture = GLOW_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(5, 14),
		SpreadAngle = Vector2.new(55, 55),
		Drag = 1.5,
		Acceleration = GRAVITY,
		Size = keypoints(0, 0.13, 1, 0.07),
		Transparency = keypoints(0, 0, 0.8, 0, 1, 1),
		LightInfluence = 1,
	})
	coverGrit.Parent = attachment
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
	return {
		attachment = attachment,
		sparks = sparks,
		chips = chips,
		dust = dust,
		cloud = cloud,
		coverDust = coverDust,
		coverGrit = coverGrit,
		zap = zap,
		zapGlow = zapGlow,
	}
end

-- Dust that spreads out low over the floor (kickDust; landDust, `thick`).
local function newKick(thick: boolean?): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Name = "KickFx"
	local dust = emitter({
		Name = "Dust",
		Texture = SMOKE_TEXTURE,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.6, 1.3),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.one * (if thick then 66 else 78), -- nearly along the floor
		Drag = 4.5,
		Acceleration = Vector3.new(0, 0.6, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
		Size = if thick then keypoints(0, 0.6, 0.3, 1.6, 1, 2.6) else keypoints(0, 0.3, 1, 1.9),
		Transparency = if thick then keypoints(0, 0.15, 0.35, 0.45, 1, 1) else keypoints(0, 0.72, 0.4, 0.82, 1, 1),
		LightInfluence = 1,
	})
	dust.Parent = attachment
	attachment.Parent = workspace.Terrain
	return dust
end

-- One flat disc of a bullet hole, `lift` studs off the surface frame `base`.
-- Water thrown up by a foot (splash): the sheet of it that breaks into drops, a few drops that go further, a breath of
-- spray, and the ripple that runs out over the floor.
local function newSplash(): Splash
	local up, down = Instance.new("Attachment"), Instance.new("Attachment")
	up.Name, down.Name = "SplashFx", "SplashFloorFx"
	local crowns = {}
	for _, texture in CROWN_TEXTURES do
		local crown = emitter({
			Name = "Crown",
			Texture = texture,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Lifetime = NumberRange.new(0.34, 0.38),
			Speed = NumberRange.new(0),
			Transparency = keypoints(0, 0.22, 0.6, 0.2, 1, 0.5),
			LightInfluence = 1,
			Brightness = 1.3,
			ZOffset = 1.1, -- in front of the floor, which would cut its near side off
		})
		crown.Parent = up
		table.insert(crowns, crown)
	end
	local ripple = emitter({
		Name = "Ripple",
		Texture = RIPPLE_TEXTURE,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, -- flat on the floor
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.5, 0.6),
		Speed = NumberRange.new(0.01),
		Rotation = NumberRange.new(0, 360),
		LightInfluence = 1,
	})
	ripple.Parent = down
	local drops = emitter({
		Name = "Drops",
		Texture = DROP_TEXTURE,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.22, 0.42),
		Speed = NumberRange.new(4, 8.5),
		SpreadAngle = Vector2.one * 58,
		Rotation = NumberRange.new(90), -- (the picture stands upright; along the way they go is across)
		Acceleration = Vector3.new(0, -35, 0),
		Size = keypoints(0, 0.17, 1, 0.1),
		Transparency = keypoints(0, 0.1, 0.8, 0.2, 1, 1),
		LightInfluence = 1,
		Brightness = 1.3,
	})
	drops.Parent = down
	local mist = emitter({
		Name = "Mist",
		Texture = SMOKE_TEXTURE,
		Color = ColorSequence.new(Color3.fromRGB(214, 222, 230)),
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.one * 70,
		Drag = 5,
		Rotation = NumberRange.new(0, 360),
		Size = keypoints(0, 0.35, 1, 1.3),
		Transparency = keypoints(0, 0.86, 0.4, 0.9, 1, 1),
		LightInfluence = 1,
	})
	mist.Parent = down
	up.Parent, down.Parent = workspace.Terrain, workspace.Terrain
	return { up = up, down = down, crowns = crowns, ripple = ripple, drops = drops, mist = mist }
end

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

local function removeSlash(index: number)
	local slash = slashes[index]
	table.remove(slashes, index)
	for _, piece in slash.pieces do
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
	if part:GetAttribute("NoHoles") then
		return -- unseen: the Airstrike's jet is drawn on its own
	end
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
				Audio.play("Casing", hit.Position, { Sound = item.sound, Volume = math.clamp(speed / 30, 0.25, 1) })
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

	for i = #slashes, 1, -1 do
		local slash = slashes[i]
		local on = slash.on
		if not on:IsDescendantOf(workspace) or (on:IsA("BasePart") and not on.CanQuery) or not slash.pieces[1].Parent then
			removeSlash(i) -- the wall is gone, or it has faded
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
	-- In our own hands (ViewmodelController's anchor) there is more of it, and gas and flame blow back out of the action.
	local anchor = attachment.Parent
	local own = anchor ~= nil and anchor.Name == "MuzzleAnchor"
	local big = if own then 1.5 else 1
	local port: Attachment? = nil
	if own then
		port = Instance.new("Attachment")
		;(port :: Attachment).Name = "Port"
		;(port :: Attachment).Parent = anchor
	end
	local function atPort(properties): ParticleEmitter?
		local e = port and emitter(properties)
		if e then
			e.Parent = port
		end
		return e or nil
	end
	local fx = {
		port = port, -- its -Z points back and out of the action (muzzleFlash)
		spit = atPort({
			Name = "PortFlame",
			Texture = FIREBALL_TEXTURE,
			LockedToPart = true,
			EmissionDirection = Enum.NormalId.Front,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Lifetime = NumberRange.new(0.03, 0.055),
			Speed = NumberRange.new(4, 9),
			SpreadAngle = Vector2.new(22, 22),
			Size = keypoints(0, 0.07, 0.4, 0.1, 1, 0.02),
			Squash = keypoints(0, 1.2, 1, 1.2),
			Transparency = keypoints(0, 0.05, 1, 0.75),
			Color = ColorSequence.new(Color3.fromRGB(255, 205, 140)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 3,
			ZOffset = 0.2,
		}),
		gas = atPort({
			Name = "PortGas",
			Texture = SMOKE_TEXTURE,
			EmissionDirection = Enum.NormalId.Front,
			Lifetime = NumberRange.new(0.25, 0.55),
			Speed = NumberRange.new(2.5, 5),
			SpreadAngle = Vector2.new(20, 20),
			Drag = 5,
			Acceleration = Vector3.new(0, 1.2, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-90, 90),
			Size = keypoints(0, 0.05, 1, 0.5),
			Transparency = keypoints(0, 0.72, 1, 1),
			Color = ColorSequence.new(Color3.fromRGB(205, 203, 198)),
			LightInfluence = 1,
		}),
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
			Size = keypoints(0, 0.22 * big, 1, 0.38 * big),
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
			Size = keypoints(0, 0.16 * big, 1, 0.1 * big),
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
			Speed = NumberRange.new(9 * big, 15 * big),
			SpreadAngle = Vector2.new(12, 12),
			Size = keypoints(0, 0.12 * big, 1, 0.05 * big),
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
	fx.light.Range = FLASH_RANGE
	fx.light.Brightness = FLASH_BRIGHTNESS
	fx.light.Shadows = false
	fx.light.Enabled = false
	fx.light.Parent = attachment
	return fx
end

-- `cfg` is the gun's; with no Flash there is only smoke. `action`: where the casings come out of a gun in our own hands,
-- in the world, for what blows back out of it.
function EffectsController.muzzleFlash(_self, fx, cfg, action: Vector3?)
	local flash = not cfg or cfg.Flash
	if flash then
		fx.flash:Emit(1)
		fx.core:Emit(1)
		fx.flames:Emit(if fx.port then rng:NextInteger(4, 7) else rng:NextInteger(2, 4))
		fx.vent:Emit(rng:NextInteger(1, 3))
	end
	if fx.port or rng:NextNumber() < 0.5 then
		fx.smoke:Emit(1)
	end
	if fx.port and action then
		local view = camera.CFrame
		local out = view.RightVector * 0.75 + view.UpVector * 0.5 - view.LookVector * 0.45
		fx.port.WorldCFrame = CFrame.lookAlong(action, out.Unit)
		if flash then
			fx.spit:Emit(rng:NextInteger(2, 4))
		end
		fx.gas:Emit(rng:NextInteger(2, 3))
	end
	if flash then
		local lit = ComfortSettings.muzzlelight == true
		fx.light.Range = if lit then LIT_RANGE else FLASH_RANGE
		fx.light.Brightness = if lit then LIT_BRIGHTNESS else FLASH_BRIGHTNESS
		fx.light.Shadows = lit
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
type Flesh = { effect: Attachment, emitters: { ParticleEmitter }, sounds: { Sound }, longest: number, token: number }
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
			table.insert(flesh.sounds, item)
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
		local sound = Audio.play("Flesh", effect, { Sound = item })
		if sound then
			ReplayLog.sound(sound, result.Position)
		end
	end
	local bullet = Audio.play("BodyHit", effect)
	if bullet then
		ReplayLog.sound(bullet, result.Position)
	end
	task.delay(use.longest + 1, function()
		if use.token == token then
			releaseFlesh(use)
		end
	end)
	return true
end

-- Whether `part` is on an agent made of metal (Agents.All[id].Metal).
local function isMetal(part: BasePart): boolean
	local owner = Bodies.ownerOf(part.Parent)
	local info = Agents.All[(owner and owner:GetAttribute("Agent") or "") :: string]
	return info ~= nil and info.Metal == true
end

local metalHeardAt = 0

-- Sparks and a ring, where a bullet hit a robot.
local function clang(position: Vector3, normal: Vector3)
	nextImpact = nextImpact % #impactPool + 1
	local fx = impactPool[nextImpact]
	fx.attachment.WorldCFrame = facing(position, normal)
	fx.sparks:Emit(rng:NextInteger(8, 14))
	if os.clock() - metalHeardAt < HIT_EVERY then
		return
	end
	metalHeardAt = os.clock()
	local sound = Audio.play("MetalHit", position)
	if sound then
		ReplayLog.sound(sound, position)
	end
end

-- Blood on `part` where a bullet did damage to a person (GunService says where), or sparks if they are made of metal.
-- `metal`: whether they are, for the kill cam, whose bodies are nobody's.
function EffectsController.wound(_self, part: BasePart, position: Vector3, normal: Vector3, metal: boolean?)
	if ReplayLog.ignoring() then
		return
	end
	local robot = if metal == nil then isMetal(part) else metal
	ReplayLog.event("wound", nil, { position = position, normal = normal, metal = robot })
	if robot then
		clang(position, normal)
		return
	end
	flesh({ Instance = part, Position = position, Normal = normal } :: any)
end

-- What a knife adds to that: the sound of it cutting them (a robot has rung already), and `deep`, for a kill or a stab
-- in the back, as much again of what a hit gives off.
function EffectsController.knifeHit(_self, part: BasePart, position: Vector3, normal: Vector3, deep: boolean)
	if EffectsController.muted or ReplayLog.ignoring() then
		return
	end
	local robot = isMetal(part)
	if not robot then
		local sound = Audio.play(if deep then "KnifeDeep" else "KnifeFlesh", position)
		if sound then
			ReplayLog.sound(sound, position)
		end
	end
	if deep and not robot then
		flesh({ Instance = part, Position = position, Normal = normal } :: any)
	end
end

-- The sound of a bullet hitting a surface. Cover's comes from the server (GrenadeController.coverShot).
local function hitSound(result: RaycastResult, kind: string)
	if os.clock() - hitHeardAt < HIT_EVERY or result.Instance:FindFirstAncestor("Cover") then
		return
	end
	hitHeardAt = os.clock()
	local sound = Audio.play("BulletHit", result.Position, { Sound = HIT_SOUNDS[kind] })
	if sound then
		ReplayLog.sound(sound, result.Position)
	end
end

-- Whether shooting this can break it (GrenadeService.shootCover).
local function canShootOut(hit: Instance): boolean
	return hit:IsA("BasePart")
		and not table.find(GrenadeConfig.UnshootableMaterials, hit.Material)
		and hit:FindFirstAncestor("Cover") ~= nil
end

-- What a bullet does to the surface it hit: metal sparks, stone chips, wood splinters,
-- dirt sprays, glass shards; dust, a hole and the sound. Characters only get a puff.
-- `bare`: no hole or sound (a knife). `quiet`: no sound.
function EffectsController.impact(_self, result: RaycastResult, bare: boolean?, quiet: boolean?)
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

	if not bare and canShootOut(result.Instance) then
		local now = os.clock()
		local full = now - coverDustAt > COVER_DUST_EVERY
		coverDustAt = if full then now else coverDustAt
		local shade = color:Lerp(COVER_DUST, 0.9)
		fx.dust.Color = ColorSequence.new(shade) -- (the usual dust, below)
		fx.coverDust.Color = ColorSequence.new(shade)
		fx.coverGrit.Color = ColorSequence.new(shade:Lerp(BLACK, 0.25))
		fx.coverDust:Emit(if full then rng:NextInteger(7, 10) else 2)
		fx.coverGrit:Emit(if full then rng:NextInteger(8, 12) else 3)
	end

	local sand, up = Ground.sand(result)
	if not bare and not quiet then
		hitSound(result, if sand then "soft" else surfaceKind[result.Material] or "hard")
	end
	if sand then
		-- a burst of it thrown up where it is seen, over whatever is under it. No hole: it closes again
		fx.attachment.WorldCFrame = facing(sand, up)
		fx.dust.Color = ColorSequence.new(Ground.SandColor)
		fx.cloud.Color = fx.dust.Color
		fx.chips.Color = ColorSequence.new(Ground.SandColor:Lerp(BLACK, 0.25))
		fx.chips.Orientation = Enum.ParticleOrientation.FacingCamera
		fx.chips.Squash = NumberSequence.new(0)
		fx.chips:Emit(rng:NextInteger(10, 15))
		fx.dust:Emit(rng:NextInteger(11, 15))
		fx.cloud:Emit(4)
		return
	end

	local kind = surfaceKind[result.Material] or "hard"
	local function hole(...)
		if not bare then
			addHole(result, ...)
		end
	end
	fx.cloud.Color = fx.dust.Color
	fx.cloud:Emit(CLOUDS[kind])
	local light, dark = color:Lerp(WHITE, 0.35), color:Lerp(BLACK, 0.4)
	fx.chips.Color = ColorSequence.new(dark)
	fx.chips.Orientation = Enum.ParticleOrientation.FacingCamera
	fx.chips.Squash = NumberSequence.new(0)
	if kind == "metal" then
		fx.sparks:Emit(rng:NextInteger(8, 14))
		fx.dust:Emit(2)
		hole(Color3.new(0.05, 0.05, 0.05), 0.06, color:Lerp(WHITE, 0.55), 0.11)
	elseif kind == "wood" then
		fx.chips.Color = ColorSequence.new(light)
		fx.chips.Orientation = Enum.ParticleOrientation.VelocityParallel
		fx.chips.Squash = NumberSequence.new(2.5) -- splinters
		fx.chips:Emit(rng:NextInteger(4, 7))
		fx.dust:Emit(4)
		hole(dark:Lerp(BLACK, 0.6), 0.065, light, 0.13)
	elseif kind == "soft" then
		fx.dust.Color = ColorSequence.new(color)
		fx.chips:Emit(rng:NextInteger(5, 9))
		fx.dust:Emit(rng:NextInteger(7, 10))
		hole(dark:Lerp(BLACK, 0.5), 0.11)
	elseif kind == "glass" then
		fx.chips.Color = ColorSequence.new(Color3.fromRGB(230, 240, 245))
		fx.chips:Emit(rng:NextInteger(5, 8))
		hole(Color3.new(0.1, 0.1, 0.1), 0.05, Color3.new(0.92, 0.95, 1), 0.17)
	elseif kind == "cloth" then
		fx.dust:Emit(2)
		hole(dark:Lerp(BLACK, 0.6), 0.07)
	else -- concrete, brick, stone, plastic
		if rng:NextNumber() < 0.5 then
			fx.sparks:Emit(rng:NextInteger(1, 3))
		end
		fx.chips:Emit(rng:NextInteger(4, 7))
		fx.dust:Emit(rng:NextInteger(6, 9))
		hole(dark:Lerp(BLACK, 0.7), 0.07, light, 0.15)
	end
end

-- The dust a shot blows up off the floor under the muzzle: more the closer the muzzle is to it, and for heavier guns.
-- `ignore`: whoever fired it.
function EffectsController.kickDust(_self, from: Vector3, cfg: any, ignore: Instance?)
	local now = os.clock()
	if EffectsController.muted or now - kickedAt < KICK_EVERY then
		return
	end
	kickParams.FilterDescendantsInstances = if ignore then { camera, ignore } else { camera }
	local hit = workspace:Raycast(from, Vector3.yAxis * -KICK_REACH, kickParams)
	if not hit or Ballistics.humanoidFromPart(hit.Instance) then
		return
	end
	kickedAt = now
	nextKick = nextKick % #kickPool + 1
	local dust = kickPool[nextKick]
	local near = 1 - hit.Distance / KICK_REACH
	local heavy = cfg and cfg.Recoil and cfg.Recoil.Kick or 1
	local sand, up = Ground.sand(hit)
	local soft = sand ~= nil or surfaceKind[hit.Material] == "soft"
	dust.Color = ColorSequence.new(if sand then Ground.SandColor else surfaceColor(hit):Lerp(WHITE, if soft then 0.15 else 0.4))
	;(dust.Parent :: Attachment).WorldCFrame = facing((sand or hit.Position) + up * 0.1, up)
	dust:Emit(math.clamp(math.round((2 + 9 * near) * heavy * (if soft then 1.5 else 1)), 1, 14))
end

-- A little dust off the sand that someone lands on. `hard`: 1 for a jump on the flat, more the further they fell;
-- `replay`: in the kill cam.
function EffectsController.landDust(_self, floor: RaycastResult, hard: number, replay: boolean?)
	if EffectsController.muted and not replay then
		return
	end
	local sand, up = Ground.sand(floor)
	if not sand then
		return
	end
	nextLand = nextLand % #landPool + 1
	local dust = landPool[nextLand]
	;(dust.Parent :: Attachment).WorldCFrame = facing(sand + up * 0.1, up)
	dust:Emit(math.clamp(math.round(16 * hard), 10, 32))
end

-- The water a foot throws up off a wet floor, at `position` on it. `hard`: 1 for a step at a run, more for a landing;
-- `replay`: in the kill cam.
function EffectsController.splash(_self, position: Vector3, normal: Vector3, hard: number, replay: boolean?)
	if (EffectsController.muted and not replay) or (position - camera.CFrame.Position).Magnitude > SPLASH_RANGE then
		return
	end
	nextSplash = nextSplash % #splashPool + 1
	local fx = splashPool[nextSplash]
	local wide = SPLASH_WIDE * (0.45 + 0.55 * hard) * rng:NextNumber(0.88, 1.12)
	fx.down.WorldCFrame = facing(position + normal * 0.04, normal)
	fx.up.WorldPosition = position + Vector3.yAxis * wide * SPLASH_FLOOR
	local crown = fx.crowns[rng:NextInteger(1, #fx.crowns)]
	crown.Size = NumberSequence.new(wide)
	crown:Emit(1)
	fx.ripple.Size = NumberSequence.new(wide * 1.15)
	fx.ripple:Emit(1)
	fx.drops:Emit(math.clamp(math.round(rng:NextNumber(4, 8) * hard), 2, 16))
	fx.mist:Emit(if hard > 1.2 then 4 else 2)
end

local cutTemplate: Decal? = nil
local function newCut(): Decal
	local template = cutTemplate
	if not template then
		local effects = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Effects")
		local found = effects and effects:FindFirstChild("KnifeCut")
		template = if found and found:IsA("Decal") then found else Instance.new("Decal")
		cutTemplate = template
	end
	return (template :: Decal):Clone()
end

-- A piece of the picture lying on a wall, `middle` in its middle and `along` its way from left to right. `offset` and
-- `scale` are which part of the picture.
local function mark(middle: Vector3, along: Vector3, normal: Vector3, size: Vector2, offset: Vector2, scale: Vector2, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "Slash"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(size.X, size.Y, 0.05)
	along = (along - normal * along:Dot(normal)).Unit
	-- its front, which looks out along the normal, just off the wall
	part.CFrame = CFrame.fromMatrix(middle + normal * (0.008 - 0.025), -along, normal:Cross(along), -normal)
	local cut = newCut()
	cut.Face = Enum.NormalId.Front
	cut.UVOffset, cut.UVScale = offset, scale
	cut.Color3 = color
	cut.Parent = part
	part.Parent = camera
	return part
end

-- What a knife leaves on the walls it is swung across: a cut along the blade's way, deep where it goes in and running out
-- to a scratch, chipped, splintered or bright as the surface is, with sparks or dust off it and the sound of it. Round a
-- corner it goes on on the other side. A stab leaves a slit. `style` and `backhand` are KnifeSwing's; `ignore` is whoever
-- swung it. `way`: the blade's way as seen from the eyes, if not the usual one.
function EffectsController.slash(_self, origin: Vector3, direction: Vector3, style: string, backhand: boolean, ignore: Instance?, way: Vector3?)
	if EffectsController.muted or ReplayLog.ignoring() then
		return
	end
	local ignored: { Instance } = if ignore then { camera, ignore } else { camera }
	local middle = Ballistics.cast(origin, direction, KnifeConfig.Range, ignored)
	if not middle or Ballistics.humanoidFromPart(middle.Instance) then
		return -- thin air, or somebody: the server says what that did
	end
	EffectsController:impact(middle, true)
	if middle.Instance:FindFirstAncestor("TeamWalls") then
		return
	end
	local kind = surfaceKind[middle.Material] or "hard"
	local sound = Audio.play("KnifeWall", middle.Position, { Sound = CUT_SOUNDS[kind] or CUT_SOUNDS.hard })
	if sound then
		ReplayLog.sound(sound, middle.Position)
	end

	local function tint(result: RaycastResult, on: string): Color3
		local fresh = FRESH[on]
		local color = surfaceColor(result)
		return if fresh then color:Lerp(fresh[1], fresh[2]) else color
	end
	local function holds(part: BasePart): boolean
		return (part.Anchored or part == workspace.Terrain) and not part:GetAttribute("NoHoles") and not Ballistics.humanoidFromPart(part)
	end
	local side = if backhand then -1 else 1
	local aim = CFrame.lookAlong(origin, direction)
	local pieces: { BasePart } = {}
	if style == "Stab" then
		if holds(middle.Instance :: BasePart) then
			local slit = aim * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-80, -55) * side))
			local along = slit.RightVector
			if math.abs(along:Dot(middle.Normal)) > 0.95 then
				along = aim.UpVector
			end
			local offset = Vector2.new((STABS[kind] or 0) / 4, 0.75)
			table.insert(pieces, mark(middle.Position, along, middle.Normal, Vector2.one * STAB_LONG, offset, Vector2.one / 4, tint(middle, kind)))
		end
	else
		-- the blade's way over the wall, as seen from the eyes: falling to one side, or to the other going back
		local over = aim:VectorToWorldSpace(way or Vector3.new(side, if style == "Hook" then -0.68 else -0.32, 0))
		local facing = aim.LookVector:Dot(middle.Normal)
		over -= (if math.abs(facing) > 0.15 then aim.LookVector / facing else middle.Normal) * over:Dot(middle.Normal)
		over = if over.Magnitude > 0.05 then over.Unit else (aim.LookVector - middle.Normal * facing).Unit
		local wide = CUT_LONG * CUT_ROW * CUT_THICK
		local rows = CUT_ROWS[kind] or CUT_ROWS.hard
		local row = rows[rng:NextInteger(1, #rows)]
		local first: RaycastResult? = nil -- where the piece being followed began, and how far along the cut that is
		local last: RaycastResult? = nil
		local from, to = 0, 0
		local function finish()
			if first and last and to > from then
				local along = last.Position - first.Position
				local long = along.Magnitude
				if long > 0.05 then
					local size, offset = Vector2.new(long, wide), Vector2.new(from, row * CUT_ROW)
					table.insert(pieces, mark(first.Position + along / 2, along, first.Normal, size, offset, Vector2.new(to - from, CUT_ROW), tint(first, kind)))
				end
			end
			first, last = nil, nil
		end
		for step = 0, CUT_STEPS do
			local done = step / CUT_STEPS
			local spot = middle.Position + over * (done - 0.5) * CUT_LONG
			local hit = Ballistics.cast(origin, (spot - origin).Unit, (spot - origin).Magnitude + CUT_BEYOND, ignored)
			if hit and (not holds(hit.Instance :: BasePart) or (hit.Position - spot).Magnitude > CUT_BEYOND) then
				hit = nil
			end
			-- another wall, or the same one further back: this piece ends here
			if hit and first and (hit.Normal:Dot(first.Normal) < 0.995 or math.abs((hit.Position - first.Position):Dot(first.Normal)) > 0.04) then
				finish()
			end
			if hit then
				if not first then
					first, from = hit, done
				end
				last, to = hit, done
				if step % 4 == 2 then
					EffectsController:impact(hit, true) -- it throws up bits all along it
				end
			else
				finish()
			end
		end
		finish()
	end
	if #pieces == 0 then
		return
	end
	if #slashes >= MAX_SLASHES then
		removeSlash(1)
	end
	table.insert(slashes, { on = middle.Instance, pieces = pieces })
	local stays = if kind == "soft" or kind == "cloth" then SOFT_LIFETIME else CUT_LIFETIME
	local fade = TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, stays - 1.5)
	for _, piece in pieces do
		local cut = piece:FindFirstChildOfClass("Decal")
		if cut then
			TweenService:Create(cut, fade, { Transparency = 1 }):Play()
		end
		Debris:AddItem(piece, stays)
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

-- The whizz of a shot going past us, on the side it does and the way it flies: the closest of its bullets, once.
local function whizz(from: Vector3, shots: { { Vector3 } })
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local ear = camera.CFrame.Position
	local closest: Vector3?, way = nil, Vector3.zAxis
	local nearest, travelled = WHIZZ_DISTANCE, 0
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
			closest, way, nearest, travelled = point, path / length, distance, along
		end
	end
	if closest then
		GunSounds.playWhizz(closest, way, travelled / TRACER_SPEED)
	end
end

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

	local owner = Bodies.ownerOf(tool.Parent)
	local unheard = RoundController:isMuted(if owner and owner:IsA("Player") then owner else nil)
	local from = muzzle.WorldPosition
	self:kickDust(from, cfg, tool.Parent)
	local traced = self:isTracer(cfg, tool:GetAttribute("Ammo") or 0)
	for _, shot in shots do
		if traced then
			self:tracer(from, shot[1], tool.Parent.Name)
		end
		for i = 2, #shot, 2 do
			local position, normal = shot[i], shot[i + 1]
			local result = Ballistics.cast(position + normal * 0.3, -normal, 0.6, { tool.Parent })
			if result then
				self:impact(result, false, unheard)
			end
		end
	end

	if unheard then
		return
	end
	whizz(from, shots)

	-- from where the gun is now, not from the gun: it is still heard to its end if they put that away
	local sound = cfg and GunSounds.play(cfg, "Fire", (body :: BasePart).Position)
	if sound then
		ReplayLog.sound(sound, from, tool.Parent.Name)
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
	if cfg then
		GunSounds.play(cfg, "Fire", from)
	end
end

function EffectsController.init(_self)
	for _ = 1, IMPACT_POOL_SIZE do
		table.insert(impactPool, newImpactFx())
	end
	for _ = 1, KICK_POOL do
		table.insert(kickPool, newKick())
	end
	for _ = 1, LAND_POOL do
		local dust = newKick(true)
		dust.Color = ColorSequence.new(Ground.SandColor:Lerp(WHITE, 0.25)) -- to show against the sand
		table.insert(landPool, dust)
	end
	for _ = 1, SPLASH_POOL do
		table.insert(splashPool, newSplash())
	end
end

function EffectsController.start(_self)
	-- right after GunController (Camera + 2), so a shot fired this frame is drawn this frame
	RunService:BindToRenderStep("EffectsController", Enum.RenderPriority.Camera.Value + 3, update)
	task.spawn(function()
		ContentProvider:PreloadAsync({ FIREBALL_TEXTURE, SMOKE_TEXTURE, HOLE_TEXTURE, GLOW_TEXTURE })
		ContentProvider:PreloadAsync({ CROWN_TEXTURES[1], CROWN_TEXTURES[2], RIPPLE_TEXTURE, DROP_TEXTURE })
	end)
end

return EffectsController
