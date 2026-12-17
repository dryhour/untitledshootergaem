-- The tower abilities: Voltage Rift, Shock, Flame Armor, Water Wall, Soothe, Fire Crackers, Dropcam, Mud
-- Puddle and Scan. AbilityService hands each of them a phase: "equip" when Q or E takes it out (an orb in
-- hand), "use" when the left button uses it (with what the player aimed at), "cancel" when it is put away,
-- and for the ones already out: "toggle" (Water Wall), "drop" and "blow" (Dropcam).
-- Everything they make goes in Workspace.Abilities so everyone sees it. Tuning is in Shared/AbilityConfig,
-- where each may go in Shared/AbilityAim (the client's aiming preview uses the same rules).
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.AbilityConfig)
local Aim = require(Shared.AbilityAim)
local Lightning = require(Shared.Lightning)
local CurrentMap = require(Shared.CurrentMap)

local Services = script.Parent.Parent:WaitForChild("Services")
local DamageService = require(Services.DamageService)
local DeathService = require(Services.DeathService)
local GrenadeService = require(Services.GrenadeService)
local TeamService = require(Services.TeamService)

local MAX_ORIGIN_DISTANCE = 8

export type Cast = {
	player: Player,
	key: string,
	root: BasePart,
	head: BasePart,
	a: any, -- what the client sent along: aim origin, target...
	b: any,
	c: any,
	ready: () -> boolean, -- bought, off cooldown and not in the buy phase
	spend: (cooldown: number?) -> (), -- uses the charge (once a round) and starts the cooldown, if given
}

export type Kit = {
	folder: () -> Folder,
	device: (Player, CFrame, Vector3, Color3, number, (() -> ())?) -> BasePart,
	devices: { [BasePart]: any },
	walls: { BasePart },
	networker: any,
	cooldown: (Player, string, number) -> (),
	reveal: (Player, number) -> (), -- shows them on the other team's minimap for that long
}

type Target = { character: Model, humanoid: Humanoid, root: BasePart, player: Player? }

local C = {
	riftCore = Color3.fromHex("FFFFFF"),
	riftPrimary = Color3.fromHex("00D9FF"),
	riftSecondary = Color3.fromHex("287BFF"),
	riftGlow = Color3.fromHex("5046FF"),
	riftInside = Color3.fromHex("050D26"),
	riftSpark = Color3.fromHex("A4F6FF"),
	shockCore = Color3.fromHex("FFFDE0"),
	shockArc = Color3.fromHex("FFE23D"),
	shockRing = Color3.fromHex("FFAA22"),
	shockSpark = Color3.fromHex("FFF38A"),
	orbCore = Color3.fromHex("FFF4B8"),
	flame = Color3.fromHex("FFAD21"),
	seams = Color3.fromHex("FF5A16"),
	embers = Color3.fromHex("C62815"),
	charred = Color3.fromHex("321C22"),
	waterDense = Color3.fromHex("075987"),
	ripple = Color3.fromHex("009FC4"),
	waterLine = Color3.fromHex("33E6FF"),
	foam = Color3.fromHex("E5FCFF"),
	sootheRing = Color3.fromHex("45F2B2"),
	sootheRipple = Color3.fromHex("43D9DE"),
	drops = Color3.fromHex("ACFFE7"),
	halo = Color3.fromHex("F0FFF7"),
	cluster = Color3.fromHex("FF342E"),
	crackRing = Color3.fromHex("FF7829"),
	crackSpark = Color3.fromHex("FFD24A"),
	star = Color3.fromHex("FFF2CC"),
	eye = Color3.fromHex("36E4FF"),
	lights = Color3.fromHex("B18AFF"),
	warn = Color3.fromHex("FFB12E"),
	wave = Color3.fromHex("924BFF"),
	mudWet = Color3.fromHex("583A28"),
	mudEdge = Color3.fromHex("976039"),
	mudBubble = Color3.fromHex("EAB977"),
	quakeGround = Color3.fromHex("5E4A3A"),
	quakeEdge = Color3.fromHex("8C7560"),
	quakeCrack = Color3.fromHex("1C1410"),
	quakeRock = Color3.fromHex("6E6258"),
	quakeDust = Color3.fromHex("B8A58C"),
	wallCore = Color3.fromHex("FFE9A8"),
	wallFlame = Color3.fromHex("FF7A1A"),
	wallEmber = Color3.fromHex("C2300F"),
	scanGuide = Color3.fromHex("C9A27A"),
	scanWave = Color3.fromHex("A9825A"),
	scanOutline = Color3.fromHex("FF6045"),
}

local Tower = { handlers = {} :: { [string]: (string, Cast) -> () } }
local handlers = Tower.handlers

local kit: Kit
local round = 0
local rng = Random.new()
type Drawing = { steer: Vector3, steering: boolean }
local drawing: { [Player]: Drawing } = {} -- each one's Flame Wall flame, while it is still running out

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function now(): number
	return workspace:GetServerTimeNow()
end

local function living(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return character, humanoid, root
end

local function part(props: { [string]: any }): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	for key, value in props do
		(new :: any)[key] = value
	end
	if not props.Parent then
		new.Parent = kit.folder()
	end
	return new
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function emitter(parent: Instance, color: Color3, rate: number, props: { [string]: any }?): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Color = ColorSequence.new(color)
	new.LightEmission = 1
	new.Rate = rate
	new.Lifetime = NumberRange.new(0.2, 0.45)
	new.Speed = NumberRange.new(4, 9)
	new.SpreadAngle = Vector2.new(180, 180)
	new.Size = NumberSequence.new(0.3, 0)
	new.Transparency = NumberSequence.new(0, 1)
	for key, value in props or {} do
		(new :: any)[key] = value
	end
	new.Parent = parent
	return new
end

local function light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local new = Instance.new("PointLight")
	new.Color = color
	new.Range = range
	new.Brightness = brightness
	new.Parent = parent
	return new
end

-- Sparks flying out from a point once.
local function sparks(at: Vector3, color: Color3, count: number, speed: number?)
	local holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	local spray = emitter(holder, color, 0, { Speed = NumberRange.new(speed or 8, (speed or 8) * 2), Drag = 3 })
	spray:Emit(count)
	Debris:AddItem(holder, 1.2)
end

-- One of the sounds in Assets.Sounds, from a point.
local function sound(at: Vector3 | BasePart, name: string, volume: number?, pitch: number?, range: number?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local source = sounds and sounds:FindFirstChild(name, true)
	if not source or not source:IsA("Sound") then
		return
	end
	local holder: BasePart
	if typeof(at) == "Vector3" then
		holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
		Debris:AddItem(holder, 4)
	else
		holder = at
	end
	local copy = source:Clone()
	copy.Volume *= volume or 1
	copy.PlaybackSpeed = pitch or 1
	copy.RollOffMaxDistance = range or 140
	copy.Parent = holder
	copy:Play()
	Debris:AddItem(copy, 4)
end

-- A flat ring lying on the ground, which moves with its anchor.
local function groundRing(at: Vector3, radius: number, color: Color3, thickness: number?): (BasePart, CylinderHandleAdornment)
	local anchor = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee = anchor
	ring.Radius = radius
	ring.InnerRadius = math.max(radius - (thickness or 0.35), 0)
	ring.Height = 0.08
	ring.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	ring.Color3 = color
	ring.Transparency = 0.2
	ring.Parent = anchor
	return anchor, ring
end

-- A ring of light that spreads over the ground and fades.
local function shockwave(at: Vector3, color: Color3, radius: number, seconds: number)
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 1, 1),
		CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Transparency = 0.15,
	})
	tween(ring, seconds, { Size = Vector3.new(0.12, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(ring, seconds + 0.05)
end

-- Everyone (and every dummy) who is alive.
local function bodies(): { Target }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character, humanoid, root = living(player)
		if character and humanoid and root then
			table.insert(list, { character = character, humanoid = humanoid, root = root, player = player })
		end
	end
	for _, dummy in CollectionService:GetTagged("Dummy") do
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart?
		if dummy:IsA("Model") and humanoid and root and humanoid.Health > 0 then
			table.insert(list, { character = dummy, humanoid = humanoid, root = root })
		end
	end
	return list
end

local function isFoe(owner: Player, target: Target): boolean
	return target.player == nil or (target.player ~= owner and not TeamService:areTeammates(owner, target.player))
end

-- Nothing solid between the two points.
local function clear(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, Aim.params()) == nil
end

local function hurt(target: Target, amount: number, from: Vector3, killer: Player, weapon: string)
	if target.humanoid.Health <= 0 then
		return
	end
	DamageService:damage(target.humanoid, amount)
	DamageService:hurt(target.humanoid, from)
	if target.humanoid.Health <= 0 then
		DeathService:die(target.character, target.root, Vector3.yAxis * 10, nil, { killer = killer, weapon = weapon })
	end
end

local function aimed(cast: Cast): (Vector3?, Vector3?)
	local origin, direction = cast.a, cast.b
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return nil, nil
	end
	if not (math.abs(direction.Magnitude - 1) < 0.01) or not ((origin - cast.head.Position).Magnitude < MAX_ORIGIN_DISTANCE) then
		return nil, nil
	end
	return origin, direction
end

-- Hides a character (its gun too) or brings it back as it was.
local hidden: { [Model]: { [Instance]: number } } = {}
local function setVisible(character: Model, visible: boolean)
	if not visible then
		local saved = {}
		for _, item in character:GetDescendants() do
			if (item:IsA("BasePart") or item:IsA("Decal")) and item.Name ~= "HumanoidRootPart" then
				saved[item] = (item :: any).Transparency
				;(item :: any).Transparency = 1
			end
		end
		hidden[character] = saved
		return
	end
	local saved = hidden[character]
	hidden[character] = nil
	for item, transparency in saved or {} do
		if item.Parent then
			(item :: any).Transparency = transparency
		end
	end
end

---------------------------------------------------------------------
-- 01 Voltage Rift
---------------------------------------------------------------------
type Portal = {
	inside: BasePart,
	mid: BasePart,
	core: BasePart,
	rim: { BasePart },
	glow: PointLight,
	frame: CFrame,
	width: number,
	height: number,
	nextRim: number,
	nextArc: number,
	spin: number,
	-- the entrance only: where it goes and who may not use it
	exit: Vector3?,
	travel: number?,
	caster: Player?,
	closes: number?,
}

local RIM = 18
local portals: { Portal } = {}
local aiming: { [Player]: { Instance } } = {}
local traveling: { [Player]: boolean } = {}

local function stopAim(player: Player)
	for _, thing in aiming[player] or {} do
		thing:Destroy()
	end
	aiming[player] = nil
end

-- Electricity crawling up the arms while they hold Q.
local function startAim(player: Player, character: Model)
	stopAim(player)
	local list = {}
	for _, name in { "RightHand", "LeftHand", "RightLowerArm", "LeftLowerArm", "RightUpperArm", "LeftUpperArm", "Right Arm", "Left Arm" } do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			table.insert(list, emitter(limb, C.riftPrimary, 25, {
				Size = NumberSequence.new(0.16, 0),
				Speed = NumberRange.new(0.5, 2),
				Lifetime = NumberRange.new(0.08, 0.22),
				Acceleration = Vector3.yAxis * 10,
			}))
		end
	end
	aiming[player] = list
end

-- A bolt out of the sky onto a point.
local function strike(at: Vector3)
	local top = at + Vector3.new(rng:NextNumber(-4, 4), 34, rng:NextNumber(-4, 4))
	Lightning.bolt(kit.folder(), top, at, { color = C.riftPrimary, core = C.riftCore, width = 0.22, life = 0.12, branches = 3 })
	local flash = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at + Vector3.yAxis * 2), Transparency = 1 })
	light(flash, C.riftPrimary, 24, 6)
	Debris:AddItem(flash, 0.15)
end

local function ellipsoid(frame: CFrame, size: Vector3, color: Color3, transparency: number): Part
	local new = part({ Size = size, CFrame = frame, Color = color, Transparency = transparency })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = new
	return new
end

-- An oval in the air at `frame` (facing the way through), opening out of a crack over `opening` seconds.
local function openPortal(frame: CFrame, opening: number): Portal
	local width, height = 4.2, 7
	local inside = ellipsoid(frame, Vector3.new(0.15, height, 0.25), C.riftInside, 0.05)
	local mid = ellipsoid(frame, Vector3.new(0.1, height * 0.7, 0.3), C.riftSecondary, 0.55)
	local core = ellipsoid(frame, Vector3.new(0.05, height * 0.3, 0.35), C.riftCore, 0.15)
	-- the part's X is across, Y up and Z through; sizes are swapped in as it opens
	for piece, share in { [inside] = 1, [mid] = 0.68, [core] = 0.28 } do
		tween(piece, opening, { Size = Vector3.new(width * share, height * share, piece.Size.Z) }, Enum.EasingStyle.Back)
	end
	local glow = light(inside, C.riftPrimary, 16, 3)
	emitter(inside, C.riftSpark, 22, {
		Speed = NumberRange.new(1, 3),
		Lifetime = NumberRange.new(0.6, 1.2),
		Drag = 2,
		Acceleration = Vector3.yAxis * 1.5,
		Size = NumberSequence.new(0.18, 0),
	})
	local rim = {}
	for _ = 1, RIM do
		table.insert(rim, part({ Size = Vector3.new(0.18, 0.18, 1), CFrame = frame, Color = C.riftPrimary }))
	end
	local portal: Portal = {
		inside = inside,
		mid = mid,
		core = core,
		rim = rim,
		glow = glow,
		frame = frame,
		width = width,
		height = height,
		nextRim = 0,
		nextArc = os.clock() + 0.3,
		spin = 0,
	}
	table.insert(portals, portal)
	return portal
end

local function collapse(portal: Portal)
	local index = table.find(portals, portal)
	if index then
		table.remove(portals, index)
	end
	task.spawn(function()
		local pieces = { portal.inside, portal.mid, portal.core }
		for _, piece in portal.rim do
			table.insert(pieces, piece)
		end
		local was = {}
		for _, piece in pieces do
			was[piece] = piece.Transparency
		end
		for flicker = 1, 4 do -- flicker
			for _, piece in pieces do
				piece.Transparency = if flicker % 2 == 1 then 0.8 else was[piece]
			end
			task.wait(0.05)
		end
		for _, piece in pieces do -- contract
			tween(piece, 0.2, { Size = Vector3.new(0.05, 0.05, piece.Size.Z) }, Enum.EasingStyle.Back)
		end
		task.wait(0.2)
		sparks(portal.frame.Position, C.riftSpark, 50, 14) -- the final snap
		sound(portal.frame.Position, "RockHit", 0.7, 2.2)
		for _, piece in pieces do
			piece:Destroy()
		end
	end)
end

local function updatePortal(portal: Portal, dt: number)
	if not portal.inside.Parent then
		return
	end
	local clock = os.clock()
	-- the inside spirals toward the white middle
	portal.spin += dt * 4
	portal.mid.CFrame = portal.frame * CFrame.Angles(0, 0, portal.spin)
	portal.core.CFrame = portal.frame * CFrame.Angles(0, 0, -portal.spin * 1.6)
	portal.glow.Brightness = 2.5 + math.sin(clock * 9) * 1.2
	-- the rim, jagged lightning redrawn all the time
	if clock >= portal.nextRim then
		portal.nextRim = clock + 0.07
		local w = portal.inside.Size.X / 2
		local h = portal.inside.Size.Y / 2
		local points = {}
		for i = 1, RIM do
			local angle = (i / RIM) * math.pi * 2
			local jitter = 1 + rng:NextNumber(-0.12, 0.12)
			table.insert(points, portal.frame * Vector3.new(math.cos(angle) * w * jitter, math.sin(angle) * h * jitter, 0))
		end
		for i, piece in portal.rim do
			piece.Color = if rng:NextNumber() < 0.25 then C.riftCore else C.riftPrimary
			Lightning.place(piece, points[i], points[i % RIM + 1])
		end
	end
	-- stray arcs strike the ground beside it
	if clock >= portal.nextArc then
		portal.nextArc = clock + rng:NextNumber(0.35, 0.8)
		local side = portal.frame.RightVector * (if rng:NextNumber() < 0.5 then -1 else 1) * portal.width * 0.5
		local from = portal.frame.Position + side
		local ground = Aim.below(from + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), 8)
		if ground then
			Lightning.bolt(kit.folder(), from, ground.Position, { color = C.riftPrimary, width = 0.06, life = 0.08, branches = 0 })
		end
	end
end

-- Moves a player from where they are to `to` (their root) in `seconds`: unseen, untouchable, unsteerable,
-- and nothing pushes them. Then they reform there.
local function warp(player: Player, to: Vector3, seconds: number, look: Vector3, opensExit: boolean)
	local character, humanoid, root = living(player)
	if not character or not humanoid or not root or traveling[player] then
		return
	end
	traveling[player] = true
	character:SetAttribute("Phased", true)
	root:SetAttribute("Busy", true)
	root.Anchored = true
	local start = root.Position
	-- dissolve into sparks
	sparks(start, C.riftSpark, 60, 10)
	setVisible(character, false)
	sound(start, "RockBreak", 0.8, 1.8) -- the crack of going in
	kit.networker:fire(player, "warp", seconds, start, to)
	-- the bolt that traces the route
	Lightning.bolt(kit.folder(), start, to, { color = C.riftPrimary, core = C.riftCore, width = 0.16, life = seconds + 0.1, branches = 3 })
	local began = os.clock()
	while true do
		local along = math.min((os.clock() - began) / seconds, 1)
		if root.Parent then
			root.CFrame = CFrame.lookAlong(start:Lerp(to, along), look)
		end
		if along >= 1 then
			break
		end
		task.wait()
	end
	local feet = to - Vector3.yAxis * Aim.rootHeight(root, humanoid)
	if opensExit then
		strike(feet)
	end
	task.wait(0.1)
	-- reform, and a ring of electricity across the platform
	setVisible(character, true)
	sparks(to, C.riftSpark, 40, 6)
	shockwave(feet + Vector3.yAxis * 0.1, C.riftPrimary, 9, 0.35)
	sound(feet, "Explostion 2", 0.6, 1.4) -- thunder
	task.wait(Config.Rift.Recover)
	-- land still, as if it had not fallen at all
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		root:SetAttribute("Velocity", Vector3.zero)
		root:SetAttribute("Airborne", false)
		root.Anchored = false
		root:SetAttribute("Busy", nil)
	end
	character:SetAttribute("Phased", nil)
	traveling[player] = nil
	-- small arcs for a moment more
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if torso then
		local arcs = emitter(torso, C.riftPrimary, 30, { Size = NumberSequence.new(0.14, 0), Speed = NumberRange.new(2, 5) })
		Debris:AddItem(arcs, 0.5)
	end
end

local function rift(player: Player, root: BasePart, feet: Vector3, landing: Vector3)
	local info = Config.Rift
	local this = round
	local _, humanoid = living(player)
	local height = Aim.rootHeight(root, humanoid)
	local look = Aim.flat(landing - feet) or Aim.flat(root.CFrame.LookVector) or Vector3.zAxis
	local travel = Aim.riftTravel((landing - feet).Magnitude)
	local entrance = CFrame.lookAlong(root.Position + look * 2.2 + Vector3.yAxis * 0.4, look)
	local exit = CFrame.lookAlong(landing + Vector3.yAxis * 3.4, look)
	local toRoot = landing + Vector3.yAxis * height
	-- 0.00 the arm sweeps down: a flick of sparks from the hand
	local hand = (player.Character and player.Character:FindFirstChild("RightHand")) :: BasePart?
	sparks(if hand then hand.Position else root.Position, C.riftPrimary, 15, 6)
	task.wait(0.1)
	-- 0.10 lightning strikes just ahead
	strike(entrance.Position - Vector3.yAxis * (height + 0.4))
	task.wait(0.1)
	-- 0.20 the air cracks open, and 0.35 the entrance is open
	if round ~= this then
		return
	end
	local door = openPortal(entrance, 0.15)
	door.exit, door.travel, door.caster = toRoot, travel, player
	door.closes = os.clock() + 0.15 + info.Open
	task.wait(0.2)
	-- 0.40 into it
	local door2: Portal? = nil
	task.delay(travel, function()
		if round == this then
			door2 = openPortal(exit, 0.1) -- opens as the lightning strikes it
		end
	end)
	warp(player, toRoot, travel, look, true)
	-- both close 5 seconds after the entrance opened
	task.wait(math.max((door.closes :: number) - os.clock(), 0))
	if round == this then
		collapse(door)
		if door2 then
			collapse(door2)
		end
	end
end

handlers.Rift = function(phase: string, cast: Cast)
	local player = cast.player
	if phase == "equip" then
		if not traveling[player] then
			startAim(player, player.Character :: Model)
		end
	elseif phase == "cancel" then
		stopAim(player)
	elseif phase == "use" then
		stopAim(player)
		if traveling[player] or not cast.ready() or typeof(cast.a) ~= "Vector3" then
			return
		end
		local _, humanoid, root = living(player)
		if not root then
			return
		end
		local feet = Aim.feet(root, humanoid)
		local ok, _, landing = Aim.riftCheck(feet, cast.a)
		-- it has to be somewhere they could see
		local looked = landing and (clear(cast.head.Position, landing + Vector3.yAxis * 2.5) or clear(cast.head.Position, landing + Vector3.yAxis * 4.5))
		if not ok or not landing or not looked then
			return
		end
		cast.spend(Config.Rift.Cooldown)
		task.spawn(rift, player, root, feet, landing)
	end
end

-- Anyone else who walks into an open entrance follows it to the exit.
local function follow(portal: Portal)
	if not portal.exit or not portal.closes or os.clock() >= portal.closes then
		return
	end
	for _, other in Players:GetPlayers() do
		if other == portal.caster or traveling[other] then
			continue
		end
		local _, _, root = living(other)
		local at = root and portal.frame:PointToObjectSpace(root.Position)
		if at and math.abs(at.X) < portal.width / 2 + 0.6 and math.abs(at.Y) < portal.height / 2 + 1 and math.abs(at.Z) < 1.6 then
			local spare = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) -- not right on top of the caster
			task.spawn(warp, other, portal.exit :: Vector3 + spare, portal.travel :: number, portal.frame.LookVector, false)
		end
	end
end

---------------------------------------------------------------------
-- 02 Shock
---------------------------------------------------------------------
local shocked: { [Player]: { ends: number, fx: Instance } } = {}

local function slow(player: Player)
	local _, humanoid, root = living(player)
	if not root then
		return
	end
	local info = Config.Shock
	local ends = now() + info.SlowTime
	root:SetAttribute("SlowScale", info.Slow) -- a refresh, never stronger
	root:SetAttribute("SlowUntil", ends)
	local current = shocked[player]
	if current and current.fx.Parent then
		current.ends = ends
		return
	end
	local feet = Instance.new("Attachment")
	feet.Position = Vector3.new(0, -Aim.rootHeight(root, humanoid) + 0.3, 0)
	feet.Parent = root
	emitter(feet, C.shockSpark, 30, { Speed = NumberRange.new(1, 4), Lifetime = NumberRange.new(0.1, 0.3), Size = NumberSequence.new(0.2, 0) })
	shocked[player] = { ends = ends, fx = feet }
end

-- `points`: the throw (Aim.shockPath); `hit`: what it sticks to at the end of it.
local function shock(player: Player, points: { Vector3 }, hit: RaycastResult)
	local info = Config.Shock
	local this = round
	-- the ball is thrown like a grenade, trailing yellow sparks
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = CFrame.new(points[1]), Color = C.shockCore })
	emitter(ball, C.shockArc, 60, { Speed = NumberRange.new(0.5, 2), Lifetime = NumberRange.new(0.15, 0.3) })
	local began = os.clock()
	while round == this do
		local along = (os.clock() - began) / Aim.SHOCK_STEP + 1
		if along >= #points then
			break
		end
		local i = math.floor(along)
		ball.Position = points[i]:Lerp(points[i + 1], along - i)
		task.wait()
	end
	ball:Destroy()
	if round ~= this then
		return
	end
	-- it sticks, flattened into a disc on what it touched (wall, floor or ceiling), and stays with it if that moves
	local wall = hit.Instance
	local discFrame = CFrame.lookAlong(hit.Position + hit.Normal * 0.1, hit.Normal) * CFrame.Angles(0, math.pi / 2, 0)
	local offset = wall.CFrame:ToObjectSpace(discFrame)
	local disc = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.4, 2.4), CFrame = discFrame, Color = C.shockArc, Transparency = 0.3 })
	local glow = light(disc, C.shockArc, 10, 1)
	local hum = emitter(disc, C.shockSpark, 15, { Speed = NumberRange.new(1, 3) })
	sound(disc, "RockHit", 0.8, 2.4) -- the electric pop
	local ground = Aim.below(disc.Position, 40)
	local ringAnchor = groundRing(if ground then ground.Position + Vector3.yAxis * 0.06 else disc.Position, info.Radius, C.shockRing)
	local function place(): (Vector3, Vector3)
		if wall.Parent then
			disc.CFrame = wall.CFrame * offset
		end
		local found = Aim.below(disc.Position, 40)
		if found then
			ringAnchor.CFrame = CFrame.new(found.Position + Vector3.yAxis * 0.06)
		end
		return disc.Position, disc.CFrame.RightVector -- the cylinder's axis, out of the wall
	end
	-- branches spread across the wall as the buzz rises
	local function crawl(stop: number, brighten: boolean)
		local started = os.clock()
		while os.clock() < stop and round == this do
			local position, normal = place()
			local across = normal:Cross(Vector3.yAxis)
			across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
			local up = across:Cross(normal).Unit
			local angle = rng:NextNumber(0, math.pi * 2)
			local reach = position + (across * math.cos(angle) + up * math.sin(angle)) * rng:NextNumber(1.5, 4.5) + normal * 0.05
			Lightning.bolt(kit.folder(), position + normal * 0.08, reach, { color = C.shockArc, core = C.shockCore, width = 0.06, life = 0.07, pieces = 4, jag = 0.35 })
			if brighten then
				local share = math.clamp((os.clock() - started) / math.max(stop - started, 0.01), 0, 1)
				disc.Transparency = 0.3 - share * 0.3
				glow.Brightness = 1 + share * 4
			end
			task.wait(0.05)
		end
	end
	crawl(os.clock() + info.Charge, true)
	for pulse = 1, info.Pulses do
		if round ~= this then
			return
		end
		local position, normal = place()
		local from = position + normal * 0.6
		sparks(from, C.shockArc, 25, 10)
		sound(from, "RockHit", 1, 3)
		-- arcs snap out to everyone in range at once, the thrower too; walls and floors stop them
		for _, target in bodies() do
			if (target.root.Position - position).Magnitude <= info.Radius and clear(from, target.root.Position) then
				Lightning.bolt(kit.folder(), from, target.root.Position, { color = C.shockArc, core = C.shockCore, width = 0.1, life = 0.12, branches = 1 })
				if target.player then
					slow(target.player)
				end
			end
		end
		if pulse < info.Pulses then
			crawl(os.clock() + info.Every, false)
		end
	end
	-- the disc fizzles out
	hum.Enabled = false
	sparks(disc.Position, C.shockSpark, 30, 5)
	tween(disc, 0.25, { Transparency = 1, Size = Vector3.new(0.15, 0.5, 0.5) })
	ringAnchor:Destroy()
	Debris:AddItem(disc, 0.3)
end

handlers.Shock = function(phase: string, cast: Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local origin, direction = aimed(cast)
	if not origin or not direction then
		return
	end
	local points, hit = Aim.shockPath(origin, direction)
	if not hit then
		return
	end
	cast.spend(Config.Shock.Cooldown)
	task.spawn(shock, cast.player, points, hit)
end

---------------------------------------------------------------------
-- 03 Flame Armor
---------------------------------------------------------------------
local lit: { [Player]: Model } = {} -- lit once already in this life
local tokens: { [Player]: number } = {}
local token = 0

local function torsoOf(character: Model): BasePart?
	return (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
end

-- Glowing plates over the chest and shoulders, reforming over `seconds`.
local function plates(character: Model, seconds: number)
	local torso = torsoOf(character)
	if not torso then
		return
	end
	local old = character:FindFirstChild("FlameArmorPlates")
	if old then
		old:Destroy()
	end
	local holder = Instance.new("Model")
	holder.Name = "FlameArmorPlates"
	local shapes = {
		{ Vector3.new(1.9, 1.2, 0.2), CFrame.new(0, 0.15, -0.62) },
		{ Vector3.new(1.9, 1.2, 0.2), CFrame.new(0, 0.15, 0.62) },
		{ Vector3.new(0.75, 0.25, 1.15), CFrame.new(1.05, 0.72, 0) * CFrame.Angles(0, 0, math.rad(-18)) },
		{ Vector3.new(0.75, 0.25, 1.15), CFrame.new(-1.05, 0.72, 0) * CFrame.Angles(0, 0, math.rad(18)) },
	}
	for _, shape in shapes do
		local plate = part({
			Size = shape[1],
			CFrame = torso.CFrame * shape[2],
			Color = C.seams,
			Transparency = 1,
			Anchored = false,
			Massless = true,
			Parent = holder,
		})
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = torso, plate
		weld.Parent = plate
		tween(plate, seconds, { Transparency = 0.35 })
	end
	local flames = emitter(holder:GetChildren()[1] :: BasePart, C.flame, 14, {
		Speed = NumberRange.new(1, 2.5),
		Lifetime = NumberRange.new(0.3, 0.6),
		Acceleration = Vector3.yAxis * 6,
		Size = NumberSequence.new(0.6, 0),
		SpreadAngle = Vector2.new(40, 40),
	})
	flames.Name = "Flames"
	holder.Parent = character
end

-- The plates crack, fly apart and cool into embers.
local function shatter(character: Model, where: Vector3?)
	local holder = character:FindFirstChild("FlameArmorPlates")
	if not holder then
		return
	end
	if where then
		local flash = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.2, CFrame = CFrame.new(where), Color = Color3.new(1, 1, 1) })
		tween(flash, 0.15, { Size = Vector3.one * 3, Transparency = 1 })
		Debris:AddItem(flash, 0.2)
	end
	local torso = torsoOf(character)
	for _, plate in holder:GetChildren() do
		if plate:IsA("BasePart") then
			plate:ClearAllChildren()
			plate.Parent = kit.folder()
			local away = if torso then (plate.Position - torso.Position) else Vector3.yAxis
			plate.AssemblyLinearVelocity = (if away.Magnitude > 1e-3 then away.Unit else Vector3.yAxis) * 14 + Vector3.yAxis * 8
			plate.Color = C.embers
			tween(plate, 0.6, { Color = C.charred, Transparency = 1 })
			sparks(plate.Position, C.embers, 8, 4)
			Debris:AddItem(plate, 0.7)
		end
	end
	holder:Destroy()
	sound(character:GetPivot().Position, "RockBreak", 0.8, 1.5) -- the sharp pop
end

local function armorUp(player: Player, character: Model)
	token += 1
	local mine = token
	tokens[player] = mine
	character:SetAttribute("FlameArmor", true)
	character:SetAttribute("FlameArmorUntil", now() + Config.FlameArmor.Time)
	plates(character, 0.25)
	-- a roar of flame as it lights, heard around them
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		sound(root, "Explostion 2", 0.45, 0.7, 90)
		sound(root, "GrenadeThrow", 1, 0.5, 90)
	end
	local this = round
	task.delay(Config.FlameArmor.Time, function()
		if tokens[player] == mine and round == this and character:GetAttribute("FlameArmor") then
			character:SetAttribute("FlameArmor", nil)
			character:SetAttribute("FlameArmorUntil", nil)
			shatter(character, nil)
		end
	end)
end

-- DamageService: their armor just took a hit in their place.
local function absorbed(character: Model)
	character:SetAttribute("FlameArmorUntil", nil)
	local torso = torsoOf(character)
	shatter(character, if torso then torso.Position else nil)
end

handlers.FlameArmor = function(phase: string, cast: Cast)
	local player = cast.player
	local character = player.Character
	if phase ~= "use" or not character or not cast.ready() or lit[player] == character then
		return -- once a life
	end
	lit[player] = character
	cast.spend(nil)
	local torso = torsoOf(character)
	if torso then
		local wrap = emitter(torso, C.flame, 0, { Speed = NumberRange.new(3, 6), Size = NumberSequence.new(0.7, 0), Acceleration = Vector3.yAxis * 8 })
		wrap:Emit(40)
		Debris:AddItem(wrap, 1)
	end
	armorUp(player, character)
end

-- A kill by someone who lit their armor this life: an orb over where the victim fell, for them to shoot.
local function orb(killer: Player, at: Vector3)
	local info = Config.FlameArmor
	local this = round
	local claimed = false
	local ball: BasePart
	ball = kit.device(killer, CFrame.new(at), Vector3.one * info.OrbSize, C.orbCore, 1, function()
		claimed = true
		local character = killer.Character
		local _, _, root = living(killer)
		if round ~= this or not character or not root or lit[killer] ~= character then
			return
		end
		-- a ribbon of fire races back, and the plates snap into place
		local ribbon = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = CFrame.new(ball.Position), Color = C.flame })
		emitter(ribbon, C.flame, 80, { Speed = NumberRange.new(0.5, 1.5), Lifetime = NumberRange.new(0.2, 0.4), Size = NumberSequence.new(0.6, 0) })
		tween(ribbon, 0.25, { Position = root.Position + Vector3.yAxis })
		Debris:AddItem(ribbon, 0.3)
		armorUp(killer, character) -- at once, even while the flame is still on its way
	end)
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	local found = kit.devices[ball]
	if found then
		found.mine = true -- only the killer may shoot it
		found.sees = false
	end
	light(ball, C.flame, 10, 2)
	emitter(ball, C.flame, 10, { Speed = NumberRange.new(0.5, 1.5), Acceleration = Vector3.yAxis * 4 })
	tween(ball, 0.25, { Position = at + Vector3.yAxis * info.OrbHeight })
	sound(ball, "BombTick", 0.6, 1.8) -- a short chime
	-- a thin ring around it shrinks to show the time left
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee = ball
	ring.Radius = info.OrbSize * 0.9
	ring.InnerRadius = info.OrbSize * 0.9 - 0.12
	ring.Height = 0.05
	ring.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	ring.Color3 = C.flame
	ring.Parent = ball
	tween(ring, info.OrbTime, { Radius = 0.15, InnerRadius = 0.03 }, Enum.EasingStyle.Linear)
	task.delay(info.OrbTime - 0.4, function()
		if not claimed and ball.Parent then
			tween(ball, 0.35, { Color = C.embers }) -- dims to red
		end
	end)
	task.delay(info.OrbTime, function()
		if not claimed and ball.Parent then
			sparks(ball.Position, Color3.fromRGB(90, 85, 85), 25, 3) -- crumbles into ash
			sound(ball.Position, "Sand", 0.5, 0.7)
			ball:Destroy()
		end
	end)
end

-- AbilityService: every death. Each kill makes its own orb, even with the armor already gone.
function Tower.killed(_victim: Player?, killer: Player?, character: Model?)
	if not killer or not character or lit[killer] ~= killer.Character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		orb(killer, root.Position)
	end
end

---------------------------------------------------------------------
-- 04 Water Wall
---------------------------------------------------------------------
type Column = { body: BasePart, skin: BasePart, foam: BasePart, base: Vector3, along: number }
type Water = {
	key: string,
	columns: { Column },
	start: Vector3,
	direction: Vector3,
	across: Vector3,
	up: boolean,
	supply: number,
	ends: number,
	toggled: number,
	sides: { [Player]: number },
	nextCheck: number,
}
local waters: { [Player]: Water } = {}

local function setHeight(column: Column, height: number, seconds: number)
	local base = column.base
	local frame = column.body.CFrame - column.body.Position
	tween(column.body, seconds, { Size = Vector3.new(column.body.Size.X, height, column.body.Size.Z), CFrame = frame + base + Vector3.yAxis * height / 2 })
	tween(column.skin, seconds, { Size = Vector3.new(column.skin.Size.X, height, column.skin.Size.Z), CFrame = frame + base + Vector3.yAxis * height / 2 })
	tween(column.foam, seconds, { CFrame = frame + base + Vector3.yAxis * (height + 0.2) })
end

local function lowerOrRaise(water: Water, up: boolean, seconds: number)
	water.up = up
	local height = if up then Config.WaterWall.Height else 0.35
	for _, column in water.columns do
		setHeight(column, height, seconds)
		column.body.Color = if up then C.waterDense else C.waterLine
	end
end

local function dryUp(player: Player, water: Water)
	if waters[player] ~= water then
		return
	end
	waters[player] = nil
	player:SetAttribute("WaterLeft", nil)
	for _, column in water.columns do
		local index = table.find(kit.walls, column.body)
		if index then
			table.remove(kit.walls, index)
		end
		-- the crest breaks into foam and the rest falls in a sheet to mist
		sparks(column.foam.Position, C.foam, 3, 3)
		setHeight(column, 0, 0.5)
		for _, piece in { column.body, column.skin, column.foam } do
			tween(piece, 0.6, { Transparency = 1 })
			Debris:AddItem(piece, 0.65)
		end
	end
	kit.cooldown(player, water.key, Config.WaterWall.Cooldown)
end

local function waterWall(player: Player, key: string, feet: Vector3, direction: Vector3)
	local info = Config.WaterWall
	local this = round
	local across = direction:Cross(Vector3.yAxis).Unit
	local start = feet + direction * 1
	local overlap = Aim.overlap()
	local water: Water = {
		key = key,
		columns = {},
		start = start,
		direction = direction,
		across = across,
		up = false,
		supply = info.Supply,
		ends = os.clock() + info.Life,
		toggled = os.clock(),
		sides = {},
		nextCheck = 0,
	}
	waters[player] = water
	player:SetAttribute("WaterLeft", info.Supply)
	local count = math.floor(info.Length / info.Piece)
	local frame = CFrame.lookAlong(Vector3.zero, direction)
	for i = 0, count - 1 do
		local along = i * info.Piece + info.Piece / 2
		local base = start + direction * along
		-- pieces inside something solid don't show; the line carries on past it at the same height
		local box = frame + base + Vector3.yAxis * (info.Height / 2 + 0.25)
		if #workspace:GetPartBoundsInBox(box, Vector3.new(info.Thickness, info.Height - 0.5, info.Piece * 0.9), overlap) > 0 then
			continue
		end
		local stream = frame + base + Vector3.yAxis * 0.17
		local column: Column = {
			body = part({ Size = Vector3.new(info.Thickness * 0.6, 0.35, info.Piece + 0.02), CFrame = stream, Color = C.waterLine, Material = Enum.Material.SmoothPlastic, Transparency = 1 }),
			skin = part({ Size = Vector3.new(info.Thickness, 0.35, info.Piece + 0.04), CFrame = stream, Color = C.ripple, Material = Enum.Material.Glass, Transparency = 1 }),
			foam = part({ Size = Vector3.new(info.Thickness * 1.3, 0.4, info.Piece + 0.04), CFrame = stream, Color = C.foam, Material = Enum.Material.SmoothPlastic, Transparency = 1 }),
			base = base,
			along = along,
		}
		table.insert(water.columns, column)
		table.insert(kit.walls, column.body)
	end
	-- 0.00–0.35 the stream races out to the end
	task.spawn(function()
		local columns = water.columns
		for index, column in columns do
			task.delay(0.35 * (index / math.max(#columns, 1)), function()
				column.body.Transparency = 0
				column.skin.Transparency = 0.55
				column.foam.Transparency = 0.15
			end)
		end
		task.wait(0.35)
		-- 0.35–0.65 jets burst up one after another into a curtain
		if round ~= this or waters[player] ~= water then
			return
		end
		water.up = true
		for index, column in columns do
			task.delay(0.3 * (index / math.max(#columns, 1)), function()
				if waters[player] == water and water.up then
					setHeight(column, info.Height, 0.18)
					column.body.Color = C.waterDense
				end
			end)
		end
	end)
end

handlers.WaterWall = function(phase: string, cast: Cast)
	local player = cast.player
	local water = waters[player]
	if phase == "toggle" then
		-- a tap lowers it or raises it again, on the same line
		if water and os.clock() - water.toggled >= Config.WaterWall.Toggle then
			water.toggled = os.clock()
			lowerOrRaise(water, not water.up, 0.3)
		end
		return
	end
	if phase ~= "use" or water or not cast.ready() then
		return
	end
	local _, direction = aimed(cast)
	local level = direction and Aim.flat(direction)
	local _, humanoid, root = living(player)
	if not level or not root then
		return
	end
	local feet = Aim.feet(root, humanoid)
	local ground = Aim.below(feet + Vector3.yAxis * 0.5, 4)
	cast.spend(nil) -- its cooldown starts when it is gone
	waterWall(player, cast.key, if ground then ground.Position else feet, level)
end

local function updateWater(player: Player, water: Water, dt: number)
	if water.up then
		water.supply -= dt
		player:SetAttribute("WaterLeft", math.max(math.ceil(water.supply * 10) / 10, 0))
	end
	if water.supply <= 0 or os.clock() >= water.ends then
		dryUp(player, water)
		return
	end
	if os.clock() < water.nextCheck then
		return
	end
	water.nextCheck = os.clock() + 0.1
	-- a burst of spray where someone walks through
	for _, other in Players:GetPlayers() do
		local _, _, root = living(other)
		if not root then
			water.sides[other] = nil
			continue
		end
		local off = root.Position - water.start
		local along = off:Dot(water.direction)
		local side = if off:Dot(water.across) >= 0 then 1 else -1
		local within = along >= 0 and along <= Config.WaterWall.Length and off.Y > -2 and off.Y < Config.WaterWall.Height + 2
		if within and water.up and water.sides[other] and water.sides[other] ~= side then
			local point = water.start + water.direction * along + Vector3.yAxis * off.Y
			sparks(point, C.foam, 30, 7)
		end
		water.sides[other] = if within then side else nil
	end
end

---------------------------------------------------------------------
-- 05 Soothe
---------------------------------------------------------------------
local soothing: { [Player]: boolean } = {}

local function healNumber(root: BasePart, amount: number)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(80, 30)
	board.StudsOffset = Vector3.new(rng:NextNumber(-1, 1), 2.5, 0)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "+" .. math.round(amount)
	label.TextColor3 = C.sootheRing
	label.TextStrokeTransparency = 0.4
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = board
	board.Parent = root
	tween(board, 0.8, { StudsOffset = board.StudsOffset + Vector3.yAxis * 1.5 })
	tween(label, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
	Debris:AddItem(board, 0.85)
end

local function soothe(player: Player)
	local info = Config.Soothe
	local this = round
	local _, humanoid, root = living(player)
	if not root then
		soothing[player] = nil
		return
	end
	local height = Aim.rootHeight(root, humanoid)
	-- the ring, its ten lights and its ripples all hang off one anchor that follows the feet
	local anchor, ring = groundRing(root.Position - Vector3.yAxis * (height - 0.08), 1, C.sootheRing, 0.45)
	tween(ring, 0.3, { Radius = info.Radius, InnerRadius = info.Radius - 0.45 })
	local fill = Instance.new("CylinderHandleAdornment")
	fill.Adornee = anchor
	fill.Radius = info.Radius
	fill.Height = 0.04
	fill.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	fill.Color3 = C.sootheRipple
	fill.Transparency = 0.88
	fill.Parent = anchor
	local lamps = {}
	for i = 1, info.Pulses do
		local angle = (i / info.Pulses) * math.pi * 2
		local lamp = Instance.new("SphereHandleAdornment")
		lamp.Adornee = anchor
		lamp.Radius = 0.3
		lamp.CFrame = CFrame.new(math.cos(angle) * info.Radius, 0.3, math.sin(angle) * info.Radius)
		lamp.Color3 = C.halo
		lamp.Parent = anchor
		table.insert(lamps, lamp)
	end
	sparks(anchor.Position, C.drops, 30, 6) -- water swirls out from the feet
	sound(anchor, "Grass", 0.8, 0.8)
	local running = true
	task.spawn(function()
		while running and anchor.Parent do
			local _, _, body = living(player)
			if body then
				anchor.CFrame = CFrame.new(body.Position - Vector3.yAxis * (height - 0.08))
			end
			task.wait()
		end
	end)
	for pulse = 1, info.Pulses do
		task.wait(info.Every)
		if round ~= this or not living(player) then
			break
		end
		-- a ripple out to the rim, a chime, one light out
		local ripple = Instance.new("CylinderHandleAdornment")
		ripple.Adornee = anchor
		ripple.Radius = 0.5
		ripple.InnerRadius = 0.2
		ripple.Height = 0.06
		ripple.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
		ripple.Color3 = C.sootheRipple
		ripple.Parent = anchor
		tween(ripple, 0.45, { Radius = info.Radius, InnerRadius = info.Radius - 0.3, Transparency = 1 })
		Debris:AddItem(ripple, 0.5)
		lamps[pulse].Transparency = 0.85
		lamps[pulse].Color3 = C.sootheRipple
		sound(anchor, "BombTick", 0.35, 2)
		-- everyone in the ring but the caster, enemies too: health only, up to full
		local center = anchor.Position
		for _, target in bodies() do
			if target.player == player then
				continue
			end
			local off = target.root.Position - center
			if Vector3.new(off.X, 0, off.Z).Magnitude > info.Radius or math.abs(off.Y) > 8 then
				continue
			end
			local missing = target.humanoid.MaxHealth - target.humanoid.Health
			if missing <= 0 then
				continue
			end
			local amount = math.min(target.humanoid.MaxHealth * info.Heal, missing)
			target.humanoid.Health += amount
			healNumber(target.root, amount)
			sparks(target.root.Position, C.drops, 10, 3)
			if target.humanoid.Health >= target.humanoid.MaxHealth then
				local halo = Instance.new("CylinderHandleAdornment") -- a bright halo, then gone
				halo.Adornee = target.root
				halo.Radius = 1.6
				halo.InnerRadius = 1.3
				halo.Height = 0.05
				halo.CFrame = CFrame.new(0, 1.2, 0) * CFrame.Angles(math.pi / 2, 0, 0)
				halo.Color3 = C.halo
				halo.Parent = target.root
				tween(halo, 0.6, { Transparency = 1, Radius = 2.2, InnerRadius = 2 })
				Debris:AddItem(halo, 0.65)
			end
		end
	end
	-- the ring collapses into mist
	running = false
	sparks(anchor.Position, C.drops, 30, 4)
	tween(ring, 0.35, { Radius = 0.5, InnerRadius = 0.2, Transparency = 1 })
	tween(fill, 0.35, { Transparency = 1 })
	Debris:AddItem(anchor, 0.4)
	soothing[player] = nil
end

handlers.Soothe = function(phase: string, cast: Cast)
	if phase ~= "use" or soothing[cast.player] or not cast.ready() then
		return
	end
	soothing[cast.player] = true
	cast.spend(Config.Soothe.Cooldown)
	task.spawn(soothe, cast.player)
end

---------------------------------------------------------------------
-- 06 Fire Crackers
---------------------------------------------------------------------
local function streak(from: Vector3, reach: number?)
	local angle = rng:NextNumber(0, math.pi * 2)
	local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local to = from + way * rng:NextNumber(0.6, 1) * (reach or 9)
	local spark = part({ Size = Vector3.new(0.12, 0.12, 1.2), CFrame = CFrame.lookAlong(from, way), Color = C.crackSpark })
	tween(spark, 0.22, { CFrame = CFrame.lookAlong(to, way), Transparency = 1 }, Enum.EasingStyle.Linear)
	Debris:AddItem(spark, 0.25)
end

-- One marked spot: the warning ring goes down on the floor at once (for everyone, the size of the targeting
-- circle), and the cluster drops in from above it, below any ceiling.
local function crackers(player: Player, floor: RaycastResult)
	local info = Config.Crackers
	local this = round
	local landing = floor.Position + Vector3.yAxis * 0.35
	local ringAnchor, ring = groundRing(floor.Position + Vector3.yAxis * 0.06, info.Radius, C.crackRing)
	local above = workspace:Raycast(landing, Vector3.yAxis * info.Drop, Aim.params())
	local height = if above then math.max(above.Distance - 1, 1) else info.Drop
	local from = landing + Vector3.yAxis * height
	local seconds = 0.25 + height / 70
	local cluster = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = CFrame.new(from), Color = C.cluster })
	emitter(cluster, C.crackSpark, 30, { Speed = NumberRange.new(0.5, 2), Lifetime = NumberRange.new(0.15, 0.3), Size = NumberSequence.new(0.2, 0) })
	local began = os.clock()
	while os.clock() - began < seconds and round == this do
		local along = (os.clock() - began) / seconds
		cluster.Position = from:Lerp(landing, along * along) -- falling, faster and faster
		ring.Transparency = 0.1 + math.abs(math.sin(os.clock() * 10)) * 0.3
		task.wait()
	end
	if round ~= this then
		cluster:Destroy()
		ringAnchor:Destroy()
		return
	end
	-- it sticks, and moves with the platform
	local platform = floor.Instance
	local offset = platform.CFrame:ToObjectSpace(CFrame.new(landing))
	cluster.Position = landing
	sound(cluster, "GrenadeBounce", 0.8, 1.3) -- a soft clack
	local scorch = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, 3.5, 3.5),
		CFrame = CFrame.new(floor.Position + Vector3.yAxis * 0.04) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(30, 22, 22),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.4,
	})
	local hiss = emitter(cluster, Color3.fromRGB(120, 110, 110), 20, { Speed = NumberRange.new(1, 2), Lifetime = NumberRange.new(0.4, 0.8), Acceleration = Vector3.yAxis * 3, LightEmission = 0 })
	-- it bursts apart: little crackers skitter out across the ring, each hissing, and the pops go off among them
	local pieces: { { ball: BasePart, off: Vector3 } } = {}
	for i = 1, info.Pieces do
		local angle = (i / info.Pieces) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local off = Vector3.new(math.cos(angle), 0, math.sin(angle)) * info.Radius * rng:NextNumber(0.25, 0.85)
		local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.4, CFrame = CFrame.new(landing), Color = C.cluster })
		emitter(ball, C.crackSpark, 10, { Speed = NumberRange.new(0.5, 1.5), Lifetime = NumberRange.new(0.1, 0.25), Size = NumberSequence.new(0.12, 0) })
		tween(ball, 0.3, { Position = landing + off - Vector3.yAxis * 0.15 })
		table.insert(pieces, { ball = ball, off = off - Vector3.yAxis * 0.15 })
	end
	local spread = os.clock() + 0.3
	local function place(): Vector3
		if platform.Parent then
			local at = (platform.CFrame * offset).Position
			cluster.Position = at
			scorch.CFrame = CFrame.new(at - Vector3.yAxis * 0.31) * CFrame.Angles(0, 0, math.pi / 2)
			ringAnchor.CFrame = CFrame.new(at - Vector3.yAxis * 0.29)
			if os.clock() > spread then
				for _, piece in pieces do
					piece.ball.Position = at + piece.off
				end
			end
		end
		return cluster.Position
	end
	-- one pop somewhere among them: a flash, sparks and a crack, there
	local function popAt(spot: Vector3, big: boolean)
		local flash = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.4, CFrame = CFrame.new(spot), Color = C.star })
		tween(flash, 0.15, { Size = Vector3.one * (if big then 3.2 else 2), Transparency = 1, Color = C.crackRing })
		Debris:AddItem(flash, 0.2)
		for _ = 1, if big then 5 else 3 do
			streak(spot, 4)
		end
		local holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(spot), Transparency = 1 })
		local puff = emitter(holder, Color3.fromRGB(150, 140, 140), 0, { Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.3, 0.5), LightEmission = 0, Size = NumberSequence.new(0.6, 1.4) })
		puff:Emit(4)
		Debris:AddItem(holder, 0.6)
		sound(spot, "Pistol Fire", if big then 0.9 else 0.55, rng:NextNumber(1.3, 1.7) - (if big then 0.3 else 0))
	end
	local started = os.clock()
	local pops = #info.Pops
	local broke: Vector3? = nil -- where it last blew out the cover
	for burst = 0, info.Bursts - 1 do
		for pop = 1, pops do
			local at = info.Warn + burst * ((pops - 1) * info.Gap + info.Pause) + (pop - 1) * info.Gap
			while os.clock() - started < at do
				place()
				ring.Transparency = 0.1 + math.abs(math.sin(os.clock() * 10)) * 0.3
				task.wait()
			end
			if round ~= this then
				for _, piece in pieces do
					piece.ball:Destroy()
				end
				return
			end
			local center = place()
			local last = burst == info.Bursts - 1 and pop == pops
			local amount = info.Pops[pop]
			if pop == 1 and (not broke or (center - broke).Magnitude > 2) then
				broke = center
				GrenadeService:breakAt(center, player) -- like a grenade: the cover round it bursts
			end
			-- pops go off across the ring among the pieces; the last of a burst hits harder, with a few at once
			for n = 1, if pop == pops then 3 else 1 do
				local piece = pieces[rng:NextInteger(1, #pieces)]
				local spot = if piece then piece.ball.Position else center
				popAt(spot + Vector3.yAxis * 0.2, n == 1 and pop == pops)
				if piece then
					local rest = piece.ball.Position
					piece.ball.Position = rest + Vector3.yAxis * 0.6 -- it jumps with the bang
					tween(piece.ball, 0.15, { Position = rest })
				end
			end
			-- each enemy in the ring right now takes one hit; walls and floors keep them safe
			for _, target in bodies() do
				if not isFoe(player, target) then
					continue
				end
				local off = target.root.Position - center
				if Vector3.new(off.X, 0, off.Z).Magnitude <= info.Radius and math.abs(off.Y) < 6 and clear(center + Vector3.yAxis * 0.6, target.root.Position) then
					hurt(target, amount, center, player, "FIRE CRACKERS")
				end
			end
			if last then
				-- a red star, a puff of smoke, and it's over
				local star = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, CFrame = CFrame.new(center), Color = C.star })
				tween(star, 0.25, { Size = Vector3.one * 6, Transparency = 1, Color = C.cluster })
				Debris:AddItem(star, 0.3)
				hiss.Enabled = false
				hiss.Rate = 0
				local smoke = emitter(scorch, Color3.fromRGB(150, 140, 140), 0, { Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.3, 0.6), LightEmission = 0, Size = NumberSequence.new(1.2, 2) })
				smoke:Emit(20)
				for _, piece in pieces do
					popAt(piece.ball.Position + Vector3.yAxis * 0.2, false) -- they all go off at the end
					piece.ball:Destroy()
				end
				ringAnchor:Destroy()
				cluster.Transparency = 1
				tween(scorch, 0.6, { Transparency = 1 })
				Debris:AddItem(scorch, 0.7)
				Debris:AddItem(cluster, 0.7)
			end
		end
	end
end

-- "use" comes with the spots marked on the map (cast.b), in the order they were marked; one goes to each.
handlers.Crackers = function(phase: string, cast: Cast)
	if phase ~= "use" or not cast.ready() or type(cast.b) ~= "table" then
		return
	end
	local info = Config.Crackers
	local _, humanoid = living(cast.player)
	local feet = Aim.feet(cast.root, humanoid)
	local floors = {}
	for i = 1, math.min(#cast.b, info.Marks) do
		local spot = cast.b[i]
		if typeof(spot) ~= "Vector3" or spot.X ~= spot.X or spot.Y ~= spot.Y or spot.Z ~= spot.Z then
			continue
		end
		-- the same checks the map made, a little looser for the trip here
		local floor = Aim.floorAt(spot)
		if floor and Aim.mapCheck(feet, floor.Position, 4) and Aim.clearAbove(floor.Position) then
			table.insert(floors, floor)
		end
	end
	if #floors == 0 then
		return
	end
	cast.spend(info.Cooldown)
	sound(cast.head.Position, "GrenadeBounce", 0.6, 0.7) -- sent off
	for i, floor in floors do
		task.delay((i - 1) * info.Launch, crackers, cast.player, floor)
	end
end

---------------------------------------------------------------------
-- 07 Dropcam
---------------------------------------------------------------------
type Cam = {
	key: string,
	body: BasePart,
	eye: BasePart,
	wheels: { BasePart },
	lamps: { BasePart },
	mode: string, -- "mounted", "falling", "driving"
	velocity: Vector3,
	yaw: number,
	target: number, -- the yaw its owner is looking along; it turns toward it
	ends: number?, -- os.clock() it goes off, from its first landing
	beeped: boolean,
}
local cams: { [Player]: Cam } = {}

local function setMode(player: Player, cam: Cam)
	player:SetAttribute("Dropcam", cam.mode)
	kit.networker:fire(player, "dropcam", cam.body, cam.mode, if cam.ends then now() + (cam.ends - os.clock()) else nil)
end

local function blow(player: Player, cam: Cam?)
	if not cam or cams[player] ~= cam then
		return -- one blast, whatever set it off
	end
	cams[player] = nil
	player:SetAttribute("Dropcam", nil)
	kit.networker:fire(player, "dropcam", nil, nil, nil)
	local info = Config.Dropcam
	local center = cam.body.Position
	cam.body:Destroy()
	-- a grenade's blast: everyone sees and feels it, the cover round it is blown out, and close up it kills
	GrenadeService:explodeAt(center, player, info.Damage, "DROPCAM")
	kit.cooldown(player, cam.key, info.Cooldown)
end

local function mount(player: Player, key: string, hit: RaycastResult)
	local frame = Aim.mount(hit)
	local cam: Cam
	local body = kit.device(player, frame, Vector3.new(0.9, 0.8, 0.7), Color3.fromRGB(38, 42, 56), 1, function()
		blow(player, cam) -- one shot, mounted, falling or rolling
	end)
	local function attach(props: { [string]: any }): Part
		props.Anchored = false
		props.Massless = true
		local piece = part(props)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = body, piece
		weld.Parent = piece
		piece.Parent = body
		return piece
	end
	local eye = attach({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.42, CFrame = frame * CFrame.new(0, 0, -0.33), Color = C.eye })
	light(eye, C.eye, 6, 1.5)
	local wheels, lamps = {}, {}
	for _, x in { -0.55, 0.55 } do
		for _, z in { -0.25, 0.25 } do
			table.insert(wheels, attach({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.18, 0.42, 0.42),
				CFrame = frame * CFrame.new(x, -0.3, z),
				Color = Color3.fromRGB(25, 25, 30),
				Material = Enum.Material.SmoothPlastic,
				Transparency = 1,
			}))
		end
	end
	for i = 1, 4 do
		local angle = (i / 4) * math.pi * 2 + math.pi / 4
		table.insert(lamps, attach({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.12,
			CFrame = frame * CFrame.new(math.cos(angle) * 0.3, math.sin(angle) * 0.3, -0.36),
			Color = C.lights,
			Transparency = 1,
		}))
	end
	local look = frame.LookVector
	cam = {
		key = key,
		body = body,
		eye = eye,
		wheels = wheels,
		lamps = lamps,
		mode = "mounted",
		velocity = Vector3.zero,
		yaw = math.atan2(-look.X, -look.Z),
		target = math.atan2(-look.X, -look.Z),
		ends = nil,
		beeped = false,
	}
	cams[player] = cam
	body:SetAttribute("DropcamOwner", player.UserId) -- its owner finds it by this if the remote's reference to it hasn't streamed in yet
	sound(body, "Equip Secondary", 0.7, 1.4) -- the lens clicks open
	setMode(player, cam)
end

local function land(player: Player, cam: Cam, floor: RaycastResult)
	local first = cam.ends == nil
	cam.mode = "driving"
	cam.velocity = Vector3.zero
	local at = cam.body.Position
	cam.body.CFrame = cam.body.CFrame - at + Vector3.new(at.X, floor.Position.Y + 0.45, at.Z) -- CFrame, so the welded wheels come too
	if first then
		-- a bounce and a snap: the shell spreads, four wheels, four lights, and the countdown starts
		cam.ends = os.clock() + Config.Dropcam.Fuse
		for _, wheel in cam.wheels do
			wheel.Transparency = 0
		end
		for _, lamp in cam.lamps do
			lamp.Transparency = 0
		end
		sound(cam.body, "Equip Secondary", 0.9, 0.8)
		sparks(cam.body.Position, C.eye, 10, 3)
	end
	setMode(player, cam)
end

local function updateCam(player: Player, cam: Cam, dt: number)
	local info = Config.Dropcam
	local params = Aim.params()
	if not cam.body.Parent then
		cams[player] = nil
		player:SetAttribute("Dropcam", nil)
		return
	end
	if cam.mode ~= "mounted" and not living(player) then
		blow(player, cam)
		return
	end
	local position = cam.body.Position
	local forward = Vector3.new(-math.sin(cam.yaw), 0, -math.cos(cam.yaw))
	if cam.mode == "falling" then
		-- straight down, or on along the way it rolled off; nothing steers it in the air
		cam.velocity += Vector3.yAxis * -workspace.Gravity * dt
		local step = cam.velocity * dt
		local hit = workspace:Spherecast(position, 0.3, step, params)
		if hit then
			position += step.Unit * math.max(hit.Distance - 0.02, 0)
			cam.body.CFrame = CFrame.lookAlong(position, forward)
			if hit.Normal.Y > 0.6 then
				land(player, cam, hit)
			else
				cam.velocity = Vector3.new(0, math.min(cam.velocity.Y, 0), 0) -- slides down the wall
			end
		else
			cam.body.CFrame = CFrame.lookAlong(position + step, forward) -- the horizon stays level
		end
	elseif cam.mode == "driving" then
		local turn = (cam.target - cam.yaw + math.pi) % (2 * math.pi) - math.pi
		cam.yaw += math.clamp(turn, -info.Turn * dt, info.Turn * dt)
		forward = Vector3.new(-math.sin(cam.yaw), 0, -math.cos(cam.yaw))
		local step = forward * info.Speed * dt
		local blocked = workspace:Spherecast(position + Vector3.yAxis * 0.1, 0.3, step, params)
		if blocked and blocked.Normal.Y < 0.6 then
			step = Vector3.zero -- against a wall: it waits there for a turn
		end
		local nextPosition = position + step
		local ground = workspace:Raycast(nextPosition + Vector3.yAxis * 0.6, Vector3.yAxis * -1.6, params)
		if ground and ground.Normal.Y > 0.6 then
			cam.body.CFrame = CFrame.lookAlong(Vector3.new(nextPosition.X, ground.Position.Y + 0.45, nextPosition.Z), forward)
		else
			cam.mode = "falling" -- off a ledge; the countdown keeps going
			cam.velocity = forward * info.Speed
			cam.body.CFrame = CFrame.lookAlong(nextPosition, forward)
			setMode(player, cam)
		end
	end
	if cam.ends then
		local left = cam.ends - os.clock()
		-- one light goes out each second; the last flashes amber with a double beep
		for i, lamp in cam.lamps do
			if left > 1 then
				lamp.Transparency = if i <= math.ceil(left) then 0 else 0.9
			else
				lamp.Transparency = if i == 1 then (if math.floor(os.clock() * 8) % 2 == 0 then 0 else 0.6) else 0.9
				lamp.Color = C.warn
			end
		end
		if left <= 1 and not cam.beeped then
			cam.beeped = true
			sound(cam.body, "BombTick", 0.9, 1.6)
			task.delay(0.15, sound, cam.body, "BombTick", 0.9, 1.6)
		end
		if left <= 0 then
			blow(player, cam)
		end
	end
end

handlers.Dropcam = function(phase: string, cast: Cast)
	local player = cast.player
	local cam = cams[player]
	if phase == "drop" then
		if cam and cam.mode == "mounted" then
			-- off the wall: gravity takes it straight down
			cam.mode = "falling"
			cam.velocity = Vector3.zero
			sound(cam.body, "Equip Secondary", 0.6, 1.8)
			setMode(player, cam)
		end
		return
	elseif phase == "blow" then
		if cam then
			blow(player, cam)
		end
		return
	end
	if phase ~= "use" or cam or not cast.ready() then
		return
	end
	local origin, direction = aimed(cast)
	local hit = origin and direction and Aim.wall(origin, direction, Config.Dropcam.Reach)
	if not hit then
		return
	end
	cast.spend(nil) -- its cooldown starts when it goes off
	mount(player, cast.key, hit)
end

-- AbilityService: the way its owner looks, as a yaw; the drone turns to drive that way.
function Tower.drive(player: Player, yaw: number)
	if math.abs(yaw) >= 1e4 then
		return
	end
	local cam = cams[player]
	if cam then
		cam.target = yaw
	end
	local draw = drawing[player] -- a flame wall being steered
	if draw then
		draw.steer = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	end
end

---------------------------------------------------------------------
-- The orb in hand, while an ability is out
---------------------------------------------------------------------
local ORB_COLORS = {
	Rift = C.riftPrimary,
	Shock = C.shockArc,
	WaterWall = C.waterLine,
	Crackers = C.crackRing,
	Dropcam = C.eye,
	Mud = C.quakeEdge,
	Scan = C.scanWave,
	FlameWall = C.wallFlame,
}
local holding: { [Player]: BasePart } = {}
local holdSince: { [Player]: number } = {}

-- Puts an orb for ability `name` in their right hand, or with nil takes it away.
function Tower.hold(player: Player, name: string?)
	local old = holding[player]
	holding[player] = nil
	holdSince[player] = nil
	if old then
		old:Destroy()
	end
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	if not name or not character or not hand then
		return
	end
	local color = ORB_COLORS[name] or Color3.new(1, 1, 1)
	local orb = part({
		Name = "AbilityOrb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 0.7,
		CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.3, 0),
		Color = color,
		Transparency = 0.1,
		Massless = true,
		Parent = character,
	})
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, orb
	weld.Parent = orb
	orb.Anchored = false
	light(orb, color, 6, 1.5)
	holding[player] = orb
	holdSince[player] = os.clock()
end

---------------------------------------------------------------------
-- 08 Mud Puddle: an earthquake
---------------------------------------------------------------------
-- A thrown stone lands and the ground in Radius splits and shakes: cracks run out from the middle, rubble
-- jumps with every tremor and dust rises from the cracks. Enemies standing in it are slowed, their steps
-- crunch, and their screens shake (the client reads QuakeUntil on their root).
type Rubble = { piece: BasePart, rest: CFrame }
type Puddle = {
	owner: Player,
	floor: BasePart,
	offset: CFrame,
	center: Vector3,
	ends: number,
	pad: BasePart, -- the churned ground
	rim: BasePart, -- its broken edge
	marks: { BasePart }, -- cracks: they move with it and go with it
	rubble: { Rubble },
	inside: { [Model]: { at: Vector3 } },
	nextCheck: number,
	nextTremor: number,
	nextRumble: number,
	cracked: boolean,
	round: number,
}
local puddles: { Puddle } = {}
local squelched: { [Model]: number } = {} -- last crunch under each enemy, across every quake, so overlaps don't double up

local function flat(at: Vector3, size: Vector3, color: Color3, look: Vector3?): Part
	return part({
		Size = size,
		CFrame = if look then CFrame.lookAlong(at, look) else CFrame.new(at),
		Color = color,
		Material = Enum.Material.Slate,
	})
end

-- A puff of dust, with grit flying out of it.
local function dustPuff(at: Vector3, count: number, speed: number)
	local holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	local puff = emitter(holder, C.quakeDust, 0, {
		LightEmission = 0,
		Speed = NumberRange.new(speed * 0.4, speed),
		SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.yAxis * -1,
		Drag = 2,
		Lifetime = NumberRange.new(0.6, 1.2),
		Size = NumberSequence.new(0.7, 2),
		Transparency = NumberSequence.new(0.35, 1),
	})
	puff:Emit(count)
	local grit = emitter(holder, C.quakeRock, 0, {
		LightEmission = 0,
		Speed = NumberRange.new(speed, speed * 1.8),
		SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.yAxis * -45,
		Size = NumberSequence.new(0.2, 0.1),
		Transparency = NumberSequence.new(0),
	})
	grit:Emit(math.ceil(count / 2))
	Debris:AddItem(holder, 1.6)
end

-- A jagged crack from `from`, out along `out` (flat), `length` long, in kinked pieces that narrow.
local function crack(puddle: Puddle, from: Vector3, out: Vector3, length: number, width: number)
	local at = from
	local left = length
	while left > 0.3 do
		local piece = math.min(left, rng:NextNumber(1.2, 2.4))
		local way = CFrame.Angles(0, rng:NextNumber(-0.45, 0.45), 0):VectorToWorldSpace(out)
		local to = at + way * piece
		local mid = (at + to) / 2
		table.insert(puddle.marks, flat(Vector3.new(mid.X, puddle.center.Y + 0.08, mid.Z), Vector3.new(width, 0.05, piece + 0.15), C.quakeCrack, way))
		at = to
		width = math.max(width * 0.85, 0.12)
		left -= piece
	end
end

local function quake(player: Player, origin: Vector3, direction: Vector3)
	local info = Config.Mud
	local this = round
	local points, floor = Aim.mudPath(origin, direction)
	if not floor then
		return
	end
	-- a tumbling stone, trailing dust
	local stone = part({ Size = Vector3.new(0.9, 0.7, 1.1), CFrame = CFrame.new(points[1]), Color = C.quakeRock, Material = Enum.Material.Slate })
	emitter(stone, C.quakeDust, 18, {
		LightEmission = 0,
		Speed = NumberRange.new(0.3, 1),
		Lifetime = NumberRange.new(0.3, 0.6),
		Size = NumberSequence.new(0.5, 1),
		Transparency = NumberSequence.new(0.4, 1),
	})
	sound(stone, "GrenadeThrow", 0.6, 0.7)
	local began = os.clock()
	while round == this do
		local along = (os.clock() - began) / Aim.MUD_STEP
		local index = math.floor(along) + 1
		if index >= #points then
			break
		end
		local at = points[index]:Lerp(points[index + 1], along - (index - 1))
		stone.CFrame = CFrame.new(at) * CFrame.Angles(os.clock() * 9, os.clock() * 6, 0)
		task.wait()
	end
	stone:Destroy()
	if round ~= this then
		return
	end
	-- a heavy thud: the ground heaves, splits and throws up dust
	local center = floor.Position
	local surface = floor.Instance :: BasePart
	local sideways = CFrame.Angles(0, 0, math.pi / 2)
	local rim = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, 2.6, 2.6),
		CFrame = CFrame.new(center + Vector3.yAxis * 0.04) * sideways,
		Color = C.quakeEdge,
		Material = Enum.Material.Slate,
	})
	local pad = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.08, 2, 2),
		CFrame = CFrame.new(center + Vector3.yAxis * 0.06) * sideways,
		Color = C.quakeGround,
		Material = Enum.Material.Ground,
	})
	tween(rim, 0.25, { Size = Vector3.new(0.06, info.Radius * 2 + 0.8, info.Radius * 2 + 0.8) })
	tween(pad, 0.25, { Size = Vector3.new(0.08, info.Radius * 2 - 0.6, info.Radius * 2 - 0.6) })
	shockwave(center + Vector3.yAxis * 0.15, C.quakeDust, info.Radius + 2, 0.35)
	dustPuff(center + Vector3.yAxis * 0.3, 40, 10)
	sound(center, "RockBreak", 1, 0.55, 90)
	sound(center, "Explosion", 0.35, 0.45, 90)
	local puddle: Puddle = {
		owner = player,
		floor = surface,
		offset = surface.CFrame:ToObjectSpace(CFrame.new(center)),
		center = center,
		ends = os.clock() + info.Time,
		pad = pad,
		rim = rim,
		marks = {},
		rubble = {},
		inside = {},
		nextCheck = 0,
		nextTremor = os.clock() + info.Tremor,
		nextRumble = 0,
		cracked = false,
		round = this,
	}
	-- cracks running out from the middle, and shorter ones in from the broken edge
	local spokes = 7
	for i = 1, spokes do
		local angle = (i / spokes) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		crack(puddle, center, out, info.Radius * rng:NextNumber(0.75, 0.95), 0.45)
		local edgeAngle = angle + math.pi / spokes
		local edgeOut = Vector3.new(math.cos(edgeAngle), 0, math.sin(edgeAngle))
		crack(puddle, center + edgeOut * info.Radius * 0.95, -edgeOut, info.Radius * rng:NextNumber(0.25, 0.4), 0.3)
	end
	-- loose rubble that jumps with each tremor
	for _ = 1, 12 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = math.sqrt(rng:NextNumber(0.02, 1)) * (info.Radius - 1)
		local size = Vector3.new(rng:NextNumber(0.4, 0.9), rng:NextNumber(0.3, 0.6), rng:NextNumber(0.4, 0.9))
		local rest = CFrame.new(center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance + Vector3.yAxis * (0.08 + size.Y / 2))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.3, 0.3))
		local piece = part({ Size = size, CFrame = rest, Color = C.quakeRock, Material = Enum.Material.Slate })
		table.insert(puddle.rubble, { piece = piece, rest = rest })
	end
	table.insert(puddles, puddle)
end

-- A tremor: the rubble hops, dust spurts from the cracks, and the ground rumbles.
local function tremor(puddle: Puddle)
	for _, stone in puddle.rubble do
		local hop = rng:NextNumber(0.25, 0.6)
		local up = stone.rest * CFrame.new(0, hop, 0) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4))
		TweenService:Create(stone.piece, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { CFrame = up }):Play()
	end
	for _ = 1, 2 do
		local mark = puddle.marks[rng:NextInteger(1, math.max(#puddle.marks, 1))]
		if mark then
			dustPuff(mark.Position + Vector3.yAxis * 0.2, 6, 3)
		end
	end
	local clock = os.clock()
	if clock >= puddle.nextRumble then
		puddle.nextRumble = clock + 0.9
		sound(puddle.center, "RockHit", 0.5, 0.45, Config.Mud.Hearing)
	end
end

local function dryMud(puddle: Puddle)
	local index = table.find(puddles, puddle)
	if index then
		table.remove(puddles, index)
	end
	-- it settles in one last cloud of dust
	dustPuff(puddle.center + Vector3.yAxis * 0.3, 30, 4)
	local pieces = { puddle.pad, puddle.rim, table.unpack(puddle.marks) }
	for _, stone in puddle.rubble do
		table.insert(pieces, stone.piece)
	end
	for _, piece in pieces do
		tween(piece, 0.5, { Transparency = 1 })
		Debris:AddItem(piece, 0.55)
	end
end

local function updatePuddle(puddle: Puddle)
	local info = Config.Mud
	local clock = os.clock()
	if clock >= puddle.ends or round ~= puddle.round then
		dryMud(puddle)
		return
	end
	-- it moves with what it landed on
	if puddle.floor.Parent then
		local center = (puddle.floor.CFrame * puddle.offset).Position
		local moved = center - puddle.center
		if moved.Magnitude > 1e-3 then
			puddle.center = center
			for _, piece in { puddle.pad, puddle.rim, table.unpack(puddle.marks) } do
				piece.CFrame += moved
			end
			for _, stone in puddle.rubble do
				stone.rest += moved
				stone.piece.CFrame += moved
			end
		end
	end
	if clock >= puddle.nextTremor and not puddle.cracked then
		puddle.nextTremor = clock + info.Tremor
		tremor(puddle)
	end
	-- the last second: the shaking stops and the cracks fade (it still works all the way out)
	if not puddle.cracked and puddle.ends - clock <= 1 then
		puddle.cracked = true
		for _, mark in puddle.marks do
			tween(mark, 1, { Color = C.quakeEdge })
		end
		tween(puddle.pad, 1, { Color = C.quakeEdge })
	end
	if clock < puddle.nextCheck then
		return
	end
	puddle.nextCheck = clock + 0.1
	local seen = {}
	for _, target in bodies() do
		if not isFoe(puddle.owner, target) then
			continue
		end
		local root = target.root
		local feet = Aim.feet(root, target.humanoid)
		local off = feet - puddle.center
		local velocity = root.AssemblyLinearVelocity
		-- standing in it: on its floor, inside it, and not in the air
		if Vector3.new(off.X, 0, off.Z).Magnitude > info.Radius or math.abs(off.Y) > 1.3 or math.abs(velocity.Y) > 3 then
			continue
		end
		local character = target.character
		seen[character] = true
		if target.player then
			-- slowed once, however many quakes they stand in, and their screen shakes
			local ends = (root:GetAttribute("SlowUntil") or 0) :: number
			local scale = if ends > now() then math.min((root:GetAttribute("SlowScale") or 1) :: number, info.Slow) else info.Slow
			root:SetAttribute("SlowScale", scale)
			root:SetAttribute("SlowUntil", math.max(ends, now() + 0.15))
			root:SetAttribute("QuakeUntil", now() + 0.2)
		end
		local state = puddle.inside[character]
		if not state then
			-- a fresh step in: a loud crunch and a burst of dust
			puddle.inside[character] = { at = feet }
			squelched[character] = clock
			sound(root, "RockHit", 0.8, 1.1, info.Hearing)
			dustPuff(feet + Vector3.yAxis * 0.2, 10, 4)
			continue
		end
		if clock - (squelched[character] or 0) >= info.Squelch then
			-- the ground crunches under them, standing still or not; running is louder
			squelched[character] = clock
			local running = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > 8
			sound(root, if running then "Stone" else "RockHit", if running then 1 else 0.35, if running then 0.7 else 1.3, info.Hearing)
			if running then
				dustPuff(feet + Vector3.yAxis * 0.2, 5, 3)
			end
		end
	end
	-- out of it: stepping back in is a fresh crunch
	for character in puddle.inside do
		if not seen[character] then
			puddle.inside[character] = nil
		end
	end
end

handlers.Mud = function(phase: string, cast: Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local origin, direction = aimed(cast)
	if not origin or not direction then
		return
	end
	local _, floor = Aim.mudPath(origin, direction)
	if not floor then
		return -- nowhere to land: the client keeps it in hand
	end
	cast.spend(Config.Mud.Cooldown)
	task.spawn(quake, cast.player, origin, direction)
end

---------------------------------------------------------------------
-- 09 Scan
---------------------------------------------------------------------
-- Whether they are moving as the wave reaches them: across their floor (whatever that floor is doing),
-- or in the air.
local function moving(target: Target): boolean
	local root = target.root
	local velocity = root.AssemblyLinearVelocity
	local floor = workspace:Raycast(root.Position, Vector3.yAxis * -(Aim.rootHeight(root, target.humanoid) + 0.8), Aim.params())
	if not floor or math.abs(velocity.Y) > 2 then
		return true
	end
	local relative = velocity - floor.Instance.AssemblyLinearVelocity
	return Vector3.new(relative.X, 0, relative.Z).Magnitude > Config.Scan.Moving
end

local function reveal(caster: Player, target: Target)
	local info = Config.Scan
	-- the caster's team sees a live outline through walls; whoever was caught is told
	for _, other in Players:GetPlayers() do
		if other == caster or TeamService:areTeammates(caster, other) then
			kit.networker:fire(other, "scanned", target.character, info.Reveal)
		end
	end
	if target.player then
		kit.networker:fire(target.player, "scannedMe", info.Reveal)
		kit.reveal(target.player, info.Reveal)
	end
end

local function scan(player: Player, root: BasePart, humanoid: Humanoid?, forward: Vector3, range: number)
	local info = Config.Scan
	local this = round
	local right = forward:Cross(Vector3.yAxis).Unit
	local floorY = Aim.feet(root, humanoid).Y
	local start = Vector3.new(root.Position.X, root.Position.Y + 0.5, root.Position.Z) -- chest height
	-- the warning, for everyone: a fault line splits down the middle of the lane between two dusty edges,
	-- and the ground grumbles. Time to stop moving.
	local marks = {}
	local side = 1
	for along = 1.5, range, 3 do
		side = -side
		local from = Vector3.new(start.X, floorY + 0.06, start.Z) + forward * (along - 1.5) + right * side * 0.5
		local to = Vector3.new(start.X, floorY + 0.06, start.Z) + forward * (along + 1.5) - right * side * 0.5
		local way = to - from
		table.insert(marks, part({ Size = Vector3.new(0.35, 0.05, way.Magnitude + 0.1), CFrame = CFrame.lookAlong((from + to) / 2, way), Color = C.quakeCrack, Material = Enum.Material.Slate }))
	end
	for _, edge in { -1, 1 } do
		local at = Vector3.new(start.X, floorY + 0.07, start.Z) + forward * (range / 2) + right * edge * info.Width / 2
		table.insert(marks, part({ Size = Vector3.new(0.3, 0.05, range), CFrame = CFrame.lookAlong(at, forward), Color = C.scanGuide, Material = Enum.Material.Slate, Transparency = 0.3 }))
	end
	sound(root, "RockHit", 0.9, 0.4, 120) -- the grumble
	task.wait(info.Warn)
	local function clean()
		for _, piece in marks do
			tween(piece, 0.4, { Transparency = 1 })
			Debris:AddItem(piece, 0.45)
		end
	end
	if round ~= this then
		clean()
		return
	end
	-- the seismic wave: a ridge of heaving ground rolls down the lane, through walls, throwing up dust as
	-- high as it reaches
	local low = Vector3.new(start.X, floorY, start.Z)
	local ridge = part({ Size = Vector3.new(info.Width, 1.4, 2.4), CFrame = CFrame.lookAlong(low, forward), Color = C.quakeGround, Material = Enum.Material.Slate })
	local curtain = part({ Size = Vector3.new(info.Width, info.Height, 0.8), CFrame = CFrame.lookAlong(start, forward), Color = C.quakeDust, Material = Enum.Material.SmoothPlastic, Transparency = 0.8 })
	local dust = emitter(curtain, C.quakeDust, 160, {
		LightEmission = 0,
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(40, 40),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.yAxis * -2,
		Drag = 2,
		Lifetime = NumberRange.new(0.6, 1.1),
		Size = NumberSequence.new(1.4, 3),
		Transparency = NumberSequence.new(0.45, 1),
	})
	dust.Shape = Enum.ParticleEmitterShape.Box
	sound(start, "RockBreak", 1, 0.45, 160) -- the crack of it starting
	sound(start, "Explosion", 0.4, 0.35, 160) -- and the deep thump
	local checked: { [Model]: boolean } = {}
	local began = os.clock()
	local last = 0
	local nextRubble = 0
	local nextRumble = 0
	while round == this do
		local reach = math.min((os.clock() - began) * info.Speed, range)
		local clock = os.clock()
		-- it heaves up and down as it goes
		local heave = math.sin(clock * 30) * 0.25
		ridge.CFrame = CFrame.lookAlong(low + forward * reach + Vector3.yAxis * (0.3 + heave), forward) * CFrame.Angles(math.sin(clock * 23) * 0.08, 0, 0)
		curtain.CFrame = CFrame.lookAlong(start + forward * reach, forward)
		-- rocks jump out of the ground behind it
		if reach >= nextRubble then
			nextRubble = reach + 5
			for _ = 1, 3 do
				local at = low + forward * (reach - 1) + right * rng:NextNumber(-info.Width / 2, info.Width / 2)
				local rock = part({ Size = Vector3.new(rng:NextNumber(0.4, 0.9), rng:NextNumber(0.3, 0.6), rng:NextNumber(0.4, 0.9)), CFrame = CFrame.new(at), Color = C.quakeRock, Material = Enum.Material.Slate })
				TweenService:Create(rock, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), {
					CFrame = CFrame.new(at + Vector3.yAxis * rng:NextNumber(1, 2.2)) * CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0),
				}):Play()
				tween(rock, 0.9, { Transparency = 1 })
				Debris:AddItem(rock, 0.95)
			end
		end
		if clock >= nextRumble then
			nextRumble = clock + 0.4
			sound(start + forward * reach, "RockHit", 0.6, 0.45, 100)
		end
		-- each enemy is checked once, as the leading edge passes them; it shakes them either way
		for _, target in bodies() do
			if checked[target.character] or not isFoe(player, target) then
				continue
			end
			local off = target.root.Position - start
			local along = off:Dot(forward)
			if along < last - 2 or along > reach or math.abs(off:Dot(right)) > info.Width / 2 or math.abs(off.Y) > info.Height / 2 then
				continue
			end
			checked[target.character] = true
			if target.player then
				target.root:SetAttribute("QuakeUntil", now() + 0.35)
			end
			if moving(target) then
				reveal(player, target)
			end
		end
		last = reach
		if reach >= range then
			break
		end
		task.wait()
	end
	dust.Enabled = false
	tween(ridge, 0.3, { Transparency = 1, Size = Vector3.new(info.Width, 0.1, 2.4) })
	tween(curtain, 0.6, { Transparency = 1 })
	Debris:AddItem(ridge, 0.35)
	Debris:AddItem(curtain, 1.2)
	clean()
end

handlers.Scan = function(phase: string, cast: Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local _, direction = aimed(cast)
	local level = direction and Aim.flat(direction)
	local _, humanoid, root = living(cast.player)
	if not level or not root then
		return
	end
	-- held for as long as they say, but never longer than the orb was out
	local held = if type(cast.c) == "number" and cast.c == cast.c then cast.c else 0
	held = math.clamp(held, 0, os.clock() - (holdSince[cast.player] or os.clock()) + 0.2)
	cast.spend(Config.Scan.Cooldown)
	task.spawn(scan, cast.player, root, humanoid, level, Aim.scanRange(held))
end

---------------------------------------------------------------------
-- 10 Flame Wall
---------------------------------------------------------------------
-- The left button sends a flame running out along the floor, through walls too. While the button is held it
-- turns toward where its caster looks (Tower.drive); let go and it runs on straight, to Length along its
-- path. Then the wall rises from the near end to the far end and burns: it hurts enemies in it, heals its
-- caster once a cast, and blocks sight (kit.walls) from both sides. Anyone can still walk and shoot through.
type Section = { from: Vector3, to: Vector3, frame: CFrame, length: number, core: Part, glow: Part, starts: number, lit: boolean }

-- Floors and ramps only, so the flame runs through walls and cover.
local function floorParams(): RaycastParams
	local map = CurrentMap.get()
	local list = {}
	for _, name in { "Floor", "Ramps" } do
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

-- The nearest point of the burning sections to `at`, across the floor: how far, the floor height there and
-- the point itself. A body at a bend is only counted once.
local function nearestFlame(sections: { Section }, at: Vector3): (number, number?, Vector3?)
	local best, height, point = math.huge, nil, nil
	local p = Vector3.new(at.X, 0, at.Z)
	for _, section in sections do
		if not section.lit then
			continue
		end
		local a = Vector3.new(section.from.X, 0, section.from.Z)
		local ab = Vector3.new(section.to.X, 0, section.to.Z) - a
		local t = if ab:Dot(ab) > 1e-6 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
		local distance = (p - (a + ab * t)).Magnitude
		if distance < best then
			best = distance
			height = section.from.Y + (section.to.Y - section.from.Y) * t
			point = section.from:Lerp(section.to, t)
		end
	end
	return best, height, point
end

local function healOverTime(player: Player, amount: number, seconds: number)
	local _, _, root = living(player)
	if root then
		healNumber(root, amount)
	end
	local steps = math.max(math.round(seconds / 0.25), 1)
	for _ = 1, steps do
		local _, humanoid = living(player)
		if not humanoid then
			return
		end
		humanoid.Health = math.min(humanoid.Health + amount / steps, humanoid.MaxHealth)
		task.wait(0.25)
	end
end

-- Sheets of fire rise over one section, from the floor up.
local function rise(section: Section)
	local info = Config.FlameWall
	section.lit = true
	local up = section.frame + Vector3.yAxis * (info.Height / 2)
	tween(section.core, 0.25, { Size = Vector3.new(info.Thickness * 0.45, info.Height, section.length + 0.3), CFrame = up })
	tween(section.glow, 0.25, { Size = Vector3.new(info.Thickness, info.Height + 0.6, section.length + 0.6), CFrame = up + Vector3.yAxis * 0.3 })
	for _, effect in section.glow:GetChildren() do
		if effect:IsA("ParticleEmitter") then
			effect.Enabled = true
		end
	end
	table.insert(kit.walls, section.glow) -- it hides what is behind it from now on
end

local function flameWall(player: Player, start: Vector3, heading: Vector3)
	local info = Config.FlameWall
	local this = round
	local draw: Drawing = { steer = heading, steering = true }
	drawing[player] = draw
	local params = floorParams()

	-- a bright ember races out along the floor, leaving a burning line
	local ember = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = CFrame.new(start + Vector3.yAxis * 0.6), Color = C.wallCore })
	light(ember, C.wallFlame, 14, 3)
	emitter(ember, C.wallFlame, 60, {
		Speed = NumberRange.new(1, 3),
		Lifetime = NumberRange.new(0.2, 0.5),
		Acceleration = Vector3.yAxis * 10,
		Size = NumberSequence.new(0.8, 0),
	})
	sound(ember, "GrenadeThrow", 0.9, 0.7)
	local points = { start }
	local lines = {}
	local position = start
	local travelled = 0
	local function saveTo(to: Vector3)
		local from = points[#points]
		local way = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		if way.Magnitude > 0.05 then
			table.insert(lines, part({
				Size = Vector3.new(0.6, 0.06, way.Magnitude + 0.1),
				CFrame = CFrame.lookAlong((from + to) / 2 + Vector3.yAxis * 0.06, way),
				Color = C.wallFlame,
				Transparency = 0.15,
			}))
		end
		table.insert(points, to)
	end
	while travelled < info.Length and round == this do
		local dt = task.wait()
		if draw.steering then
			local want = draw.steer
			local angle = math.atan2(heading:Cross(want).Y, heading:Dot(want))
			heading = CFrame.Angles(0, math.clamp(angle, -info.Turn * dt, info.Turn * dt), 0):VectorToWorldSpace(heading)
		end
		local step = math.min(info.Speed * dt, info.Length - travelled)
		local ahead = position + heading * step
		local floor = workspace:Raycast(Vector3.new(ahead.X, position.Y + 5, ahead.Z), Vector3.yAxis * -12, params)
		position = Vector3.new(ahead.X, if floor then floor.Position.Y else position.Y, ahead.Z)
		travelled += step
		ember.CFrame = CFrame.new(position + Vector3.yAxis * 0.6)
		if (position - points[#points]).Magnitude >= info.Piece then
			saveTo(position)
		end
	end
	if (position - points[#points]).Magnitude > 0.3 then
		saveTo(position)
	end
	drawing[player] = nil
	tween(ember, 0.2, { Size = Vector3.one * 2, Transparency = 1 })
	Debris:AddItem(ember, 0.25)
	if round ~= this then
		for _, line in lines do
			line:Destroy()
		end
		return
	end

	-- it ignites: fire rises from the near end to the far end
	local lit = os.clock()
	local sections: { Section } = {}
	local along = 0
	for i = 1, #points - 1 do
		local from, to = points[i], points[i + 1]
		local way = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		if way.Magnitude < 0.05 then
			continue
		end
		local mid = (from + to) / 2
		local frame = CFrame.lookAlong(Vector3.new(mid.X, math.min(from.Y, to.Y), mid.Z), way)
		local core = part({ Size = Vector3.new(info.Thickness * 0.45, 0.1, way.Magnitude + 0.3), CFrame = frame, Color = C.wallCore, Transparency = 0.05 })
		local glow = part({ Size = Vector3.new(info.Thickness, 0.1, way.Magnitude + 0.6), CFrame = frame, Color = C.wallFlame, Transparency = 0.45 })
		local flames = emitter(glow, C.wallFlame, 10 * way.Magnitude, {
			Speed = NumberRange.new(2, 5),
			Lifetime = NumberRange.new(0.4, 0.8),
			SpreadAngle = Vector2.new(15, 15),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.yAxis * 8,
			Size = NumberSequence.new(1.6, 0),
			Transparency = NumberSequence.new(0.2, 1),
		})
		flames.Color = ColorSequence.new(C.wallCore, C.wallEmber)
		flames.Enabled = false
		local crest = emitter(glow, C.wallCore, 2 * way.Magnitude, { -- sparks breaking off the top
			Speed = NumberRange.new(6, 12),
			Lifetime = NumberRange.new(0.5, 1),
			SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.yAxis * -6,
			Size = NumberSequence.new(0.15, 0),
		})
		crest.Enabled = false
		if i % 3 == 1 then
			light(glow, C.wallFlame, 16, 2)
		end
		table.insert(sections, { from = from, to = to, frame = frame, length = way.Magnitude, core = core, glow = glow, starts = lit + along / info.Rise, lit = false })
		along += way.Magnitude
	end
	local middle = points[math.max(math.ceil(#points / 2), 1)]
	sound(middle, "Explostion 2", 0.6, 0.5, 140) -- the roar
	local healed = false
	local nextTick = 0
	local nextRoar = os.clock() + 2
	while round == this and os.clock() < lit + info.Time do
		local clock = os.clock()
		for _, section in sections do
			if not section.lit and clock >= section.starts then
				rise(section)
			end
		end
		if clock >= nextRoar then
			nextRoar = clock + 2
			sound(middle, "GrenadeThrow", 0.5, 0.45, 100) -- it keeps roaring
		end
		if clock >= nextTick then
			nextTick = clock + info.Every
			for _, target in bodies() do
				local distance, floorY, point = nearestFlame(sections, target.root.Position)
				local y = target.root.Position.Y
				if not floorY or not point or distance > info.Thickness / 2 + 1 or y < floorY - 1 or y > floorY + info.Height + 2 then
					continue
				end
				if target.player == player then
					if not healed then
						healed = true -- once a cast, and it goes on after they step out
						task.spawn(healOverTime, player, info.Heal, info.HealTime)
					end
				elseif isFoe(player, target) then
					hurt(target, info.Damage * info.Every, point, player, "FLAME WALL")
				end
			end
		end
		task.wait()
	end

	-- it drops: damage and the hiding end together, and the roar fades to a hiss
	for _, section in sections do
		local index = table.find(kit.walls, section.glow)
		if index then
			table.remove(kit.walls, index)
		end
		section.lit = false
		for _, effect in section.glow:GetChildren() do
			if effect:IsA("ParticleEmitter") then
				effect.Enabled = false
			end
		end
		for _, piece in { section.core, section.glow } do
			tween(piece, 0.6, { Size = Vector3.new(piece.Size.X, 0.1, piece.Size.Z), CFrame = section.frame, Transparency = 1 })
			Debris:AddItem(piece, 0.65)
		end
	end
	for _, line in lines do
		tween(line, 0.6, { Transparency = 1, Color = C.wallEmber })
		Debris:AddItem(line, 0.65)
	end
	if round == this then
		sound(middle, "Sand", 0.8, 0.45, 100)
	end
end

handlers.FlameWall = function(phase: string, cast: Cast)
	local player = cast.player
	if phase == "release" then
		local draw = drawing[player]
		if draw then
			draw.steering = false -- on straight from here
		end
		return
	end
	if phase ~= "use" or drawing[player] or not cast.ready() then
		return
	end
	local _, direction = aimed(cast)
	local level = direction and Aim.flat(direction)
	local _, humanoid, root = living(player)
	if not level or not root then
		return
	end
	cast.spend(Config.FlameWall.Cooldown) -- from the click
	task.spawn(flameWall, player, Aim.feet(root, humanoid) + level * 1.5, level)
end

---------------------------------------------------------------------
-- Every frame, and a new round
---------------------------------------------------------------------
function Tower.update(dt: number)
	for _, portal in table.clone(portals) do
		updatePortal(portal, dt)
		follow(portal)
	end
	for player, water in waters do
		updateWater(player, water, dt)
	end
	for player, cam in cams do
		updateCam(player, cam, dt)
	end
	for _, puddle in table.clone(puddles) do
		updatePuddle(puddle)
	end
	for player, record in shocked do
		if now() >= record.ends or not record.fx.Parent then
			record.fx:Destroy()
			shocked[player] = nil
		end
	end
end

function Tower.reset()
	round += 1
	table.clear(portals)
	for player in aiming do
		stopAim(player)
	end
	for player in waters do
		player:SetAttribute("WaterLeft", nil)
	end
	table.clear(waters)
	for player in cams do
		player:SetAttribute("Dropcam", nil)
		kit.networker:fire(player, "dropcam", nil, nil, nil)
	end
	table.clear(cams)
	for _, record in shocked do
		record.fx:Destroy()
	end
	table.clear(shocked)
	table.clear(soothing)
	table.clear(lit)
	table.clear(squelched)
	table.clear(drawing)
	for player in table.clone(holding) do
		Tower.hold(player, nil)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			character:SetAttribute("FlameArmor", nil)
			character:SetAttribute("FlameArmorUntil", nil)
			local old = character:FindFirstChild("FlameArmorPlates")
			if old then
				old:Destroy()
			end
		end
	end
end

function Tower.forget(player: Player)
	stopAim(player)
	Tower.hold(player, nil)
	waters[player] = nil
	cams[player] = nil
	shocked[player] = nil
	soothing[player] = nil
	lit[player] = nil
	tokens[player] = nil
	traveling[player] = nil
	drawing[player] = nil
end

function Tower.init(given: Kit)
	kit = given
	DamageService.absorbed = absorbed
end

return Tower
