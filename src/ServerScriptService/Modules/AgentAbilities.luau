-- The agent abilities: Voltage Rift, Shock, Flame Armor, Water Wall, Soothe, Fire Crackers, Dropcam, Mud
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
local Bodies = require(Shared.Bodies)
local Aim = require(Shared.AbilityAim)
local Lightning = require(Shared.Lightning)
local CurrentMap = require(Shared.CurrentMap)
local AbilityLooks = require(Shared.AbilityLooks)

local Services = script.Parent.Parent:WaitForChild("Services")
local DamageService = require(Services.DamageService)
local DeathService = require(Services.DeathService)
local GrenadeService = require(Services.GrenadeService)
local TeamService = require(Services.TeamService)
local SelfService = require(Services.SelfService)
local Roster = require(script.Parent.Roster)
local BotMover = require(script.Parent.BotMover)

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

local AgentAbilities = { handlers = {} :: { [string]: (string, Cast) -> () } }
local handlers = AgentAbilities.handlers

local kit: Kit
local round = 0
local rng = Random.new()
type Drawing = { steer: Vector3, steering: boolean }
local drawing: { [Player]: Drawing } = {} -- each one's Flame Wall flame, while it is still running out
-- What the minimap shows of abilities that last a while and are not kept anywhere else (see mapMarks):
-- `alive` says whether it is still there and `where` (if any) where it is now.
type MapMark = { id: string, kind: string, owner: Player, position: Vector3, radius: number?, points: { Vector3 }?, alive: () -> boolean, where: (() -> Vector3)? }
local mapMarks: { [string]: MapMark } = {}

-- At most `most` of `points`, spread evenly from the first to the last (a line for the minimap).
local function thin(points: { Vector3 }, most: number): { Vector3 }
	if #points <= most then
		return points
	end
	local out = {}
	for n = 0, most - 1 do
		table.insert(out, points[1 + math.round(n * (#points - 1) / (most - 1))])
	end
	return out
end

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

-- The throwaway looks and sounds are made on each player's screen (Shared/AbilityFx): one message says what and where.
local function fx(name: string, ...)
	kit.networker:fireAll("fx", name, ...)
end

local function sparks(at: Vector3, color: Color3, count: number, speed: number?)
	fx("sparks", at, color, count, speed)
end

local function sound(at: Vector3 | BasePart, name: string, volume: number?, pitch: number?, range: number?)
	fx("sound", at, name, volume, pitch, range)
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

local function shockwave(at: Vector3, color: Color3, radius: number, seconds: number)
	fx("shockwave", at, color, radius, seconds)
end

-- Everyone (and every dummy) who is alive.
local function bodies(): { Target }
	local list = {}
	for _, player in Roster.all() do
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
	DamageService:damage(target.humanoid, amount, killer)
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
	id: string, -- what every screen knows it by
	frame: CFrame,
	width: number,
	height: number,
	-- the entrance only: where it goes and who may not use it
	exit: Vector3?,
	travel: number?,
	caster: Player?,
	closes: number?,
	owner: Player?, -- whose it is (both ends), for the minimap
}

local portals: { Portal } = {}
local aiming: { [Player]: Model } = {}
local traveling: { [Player]: boolean } = {}
local portalCount = 0

local function stopAim(player: Player)
	local character = aiming[player]
	aiming[player] = nil
	if character then
		CollectionService:RemoveTag(character, "RiftAiming")
	end
end

-- Electricity crawling up the arms while they hold Q: their character is tagged RiftAiming and each screen makes
-- the sparks (AbilityLooksController).
local function startAim(player: Player, character: Model?)
	stopAim(player)
	if character then
		CollectionService:AddTag(character, "RiftAiming")
		aiming[player] = character
	end
end

-- A portal in the air at `frame` (facing the way through), opening over `opening` seconds. Here it is only where
-- it is, for walking into; each screen shows it (AbilityLooksController: the Portal made in Studio).
local function openPortal(frame: CFrame, opening: number): Portal
	portalCount += 1
	local portal: Portal = { id = tostring(portalCount), frame = frame, width = 4.2, height = 7 }
	fx("riftPortal", portal.id, frame, opening)
	table.insert(portals, portal)
	return portal
end

local function collapse(portal: Portal)
	local index = table.find(portals, portal)
	if index then
		table.remove(portals, index)
	end
	fx("riftClose", portal.id)
	sound(portal.frame.Position, "RockHit", 0.7, 2.2) -- the snap shut
end

-- Moves a player from where they are to `to` (their root) in `seconds`: unseen, untouchable, unsteerable,
-- and nothing pushes them. Then they reform there.
local function warp(player: Player, to: Vector3, seconds: number, look: Vector3, _opensExit: boolean)
	local character, humanoid, root = living(player)
	if not character or not humanoid or not root or traveling[player] then
		return
	end
	traveling[player] = true
	-- a player moves themselves along the way (AbilityAim.warp, on their screen, smooth and with no lag); a bot
	-- has nobody to do that, so it is moved here
	local own = not Roster.isBot(player)
	character:SetAttribute("Phased", true)
	root:SetAttribute("Busy", true)
	if not own then
		BotMover.hold(character, true) -- moved along the route below instead
	end
	local start = root.Position
	setVisible(character, false)
	sound(start, "RockBreak", 0.8, 1.8) -- the crack of going in
	kit.networker:fire(player, "warp", seconds, start, to, look)
	-- the lightning that traces the route (each screen: AbilityLooksController, the LightningTrail made in Studio)
	fx("riftTravel", start, to, seconds)
	if own then
		task.wait(seconds)
	else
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
	end
	local feet = to - Vector3.yAxis * Aim.rootHeight(root, humanoid)
	task.wait(0.1)
	-- reform
	setVisible(character, true)
	sound(feet, "Explostion 2", 0.6, 1.4) -- thunder
	task.wait(Config.Rift.Recover)
	-- a player who never got there (we see them a moment late, hence only now) is put there
	if own and root.Parent and (root.Position - to).Magnitude > 8 then
		root.CFrame = CFrame.lookAlong(to, look)
	end
	-- land still, as if it had not fallen at all
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		if own then
			SelfService:push(player, Vector3.zero) -- they move themselves (SelfController)
		end
		root:SetAttribute("Velocity", Vector3.zero)
		root:SetAttribute("Airborne", false)
		if not own then
			BotMover.hold(character, false)
		end
		root:SetAttribute("Busy", nil)
	end
	character:SetAttribute("Phased", nil)
	traveling[player] = nil
end

local function riftRun(player: Player, root: BasePart, feet: Vector3, landing: Vector3)
	local info = Config.Rift
	local this = round
	local _, humanoid = living(player)
	local height = Aim.rootHeight(root, humanoid)
	local look = Aim.flat(landing - feet) or Aim.flat(root.CFrame.LookVector) or Vector3.zAxis
	local travel = Aim.riftTravel((landing - feet).Magnitude)
	local entrance = CFrame.lookAlong(root.Position + look * 2.2 + Vector3.yAxis * 0.4, look)
	local exit = CFrame.lookAlong(landing + Vector3.yAxis * 3.4, look)
	local toRoot = landing + Vector3.yAxis * height
	-- the same 0.2 before the entrance opens as before
	task.wait(0.2)
	-- 0.20 the air cracks open, and 0.35 the entrance is open
	if round ~= this then
		root:SetAttribute("Busy", nil)
		kit.networker:fire(player, "riftDenied")
		return
	end
	local door = openPortal(entrance, 0.15)
	door.exit, door.travel, door.caster, door.owner = toRoot, travel, player, player
	door.closes = os.clock() + 0.15 + info.Open
	task.wait(0.2)
	-- 0.40 into it
	local door2: Portal? = nil
	task.delay(travel, function()
		if round == this then
			local made = openPortal(exit, 0.1) -- opens as the lightning strikes it
			made.owner = player
			door2 = made
		end
	end)
	warp(player, toRoot, travel, look, true)
	-- out the other side: weapons and abilities are theirs again now, not once the portals have closed
	local body = player.Character
	if body then
		body:SetAttribute("Rifting", nil)
	end
	-- both close 5 seconds after the entrance opened
	task.wait(math.max((door.closes :: number) - os.clock(), 0))
	if round == this then
		collapse(door)
		if door2 then
			collapse(door2)
		end
	end
end

-- No guns or abilities are taken out from the first spark until they come out of the exit (character attribute
-- Rifting), or they would cut the animation short.
local function rift(player: Player, root: BasePart, feet: Vector3, landing: Vector3)
	local character = player.Character
	if character then
		character:SetAttribute("Rifting", true)
	end
	local ok = pcall(riftRun, player, root, feet, landing)
	if not ok and not traveling[player] then
		-- it broke before the trip: free again at once
		if root.Parent then
			root:SetAttribute("Busy", nil)
		end
		kit.networker:fire(player, "riftDenied")
	end
	if character then
		character:SetAttribute("Rifting", nil)
	end
end

handlers.Rift = function(phase: string, cast: Cast)
	local player = cast.player
	if phase == "equip" then
		if not traveling[player] then
			startAim(player, player.Character)
		end
	elseif phase == "cancel" then
		stopAim(player)
	elseif phase == "use" then
		stopAim(player)
		-- turned down: their screen stopped them on the click, so it is told to let them go at once
		local function deny()
			kit.networker:fire(player, "riftDenied")
		end
		if traveling[player] or not cast.ready() or typeof(cast.a) ~= "Vector3" then
			deny()
			return
		end
		local _, humanoid, root = living(player)
		if not root then
			deny()
			return
		end
		local feet = Aim.feet(root, humanoid)
		local ok, _, landing = Aim.riftCheck(feet, cast.a, 8) -- room for where we see them lagging behind
		-- it has to be somewhere they could see
		local looked = landing and (clear(cast.head.Position, landing + Vector3.yAxis * 2.5) or clear(cast.head.Position, landing + Vector3.yAxis * 4.5))
		if not ok or not landing or not looked then
			deny()
			return
		end
		cast.spend(Config.Rift.Cooldown)
		-- they stand still from the cast until they come out the other side (warp lets go)
		root:SetAttribute("Busy", true)
		root.AssemblyLinearVelocity = Vector3.yAxis * root.AssemblyLinearVelocity.Y
		if not Roster.isBot(player) then
			SelfService:push(player, Vector3.yAxis * root.AssemblyLinearVelocity.Y) -- (SelfController)
		end
		task.spawn(rift, player, root, feet, landing)
	end
end

-- Anyone else who walks into an open entrance follows it to the exit.
local function follow(portal: Portal)
	if not portal.exit or not portal.closes or os.clock() >= portal.closes then
		return
	end
	for _, other in Roster.all() do -- bots go through rifts too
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

-- `points`: the throw (Aim.shockPath); `hit`: what it sticks to at the end of it. Every screen shows it
-- (AbilityLooksController: the Shock's electricity made in Studio, small on the ball, full size where it sticks);
-- here are only where it is, when it pulses and who it slows.
local shockCount = 0
local function shock(player: Player, points: { Vector3 }, hit: RaycastResult)
	local info = Config.Shock
	local this = round
	shockCount += 1
	local id = tostring(shockCount)
	local wall = hit.Instance
	fx("shockThrow", id, points, Aim.SHOCK_STEP, hit.Position, hit.Normal, wall)
	-- the flight
	local lands = os.clock() + (#points - 1) * Aim.SHOCK_STEP
	while os.clock() < lands and round == this do
		task.wait()
	end
	if round ~= this then
		return
	end
	-- it sticks to what it touched (wall, floor or ceiling), and stays with it if that moves
	local stuck = CFrame.lookAlong(hit.Position + hit.Normal * 0.1, hit.Normal)
	local offset = wall.CFrame:ToObjectSpace(stuck)
	local function place(): (Vector3, Vector3)
		if wall.Parent then
			stuck = wall.CFrame * offset
		end
		return stuck.Position, stuck.LookVector
	end
	sound(stuck.Position, "RockHit", 0.8, 2.4) -- the electric pop
	local function wait(seconds: number)
		local stop = os.clock() + seconds
		while os.clock() < stop and round == this do
			task.wait()
		end
	end
	wait(info.Charge)
	for pulse = 1, info.Pulses do
		if round ~= this then
			return
		end
		local position, normal = place()
		local from = position + normal * 0.6
		sound(from, "RockHit", 1, 3)
		-- it reaches everyone in range at once, the thrower too; walls and floors stop it
		local reached = {}
		for _, target in bodies() do
			if (target.root.Position - position).Magnitude <= info.Radius and clear(from, target.root.Position) then
				table.insert(reached, target.root.Position)
				if target.player then
					slow(target.player)
				end
			end
		end
		fx("shockPulse", id, from, reached)
		if pulse < info.Pulses then
			wait(info.Every)
		end
	end
	fx("shockEnd", id)
end

handlers.Shock = function(phase: string, cast: Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local origin, direction = aimed(cast)
	if not origin or not direction then
		return
	end
	local points, hit = Aim.shockPath(origin, direction, cast.c == true) -- c: lobbed (right click)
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

-- The armor going: a sharp pop (the flames at the feet go out and burst on each screen: AbilityLooksController).
local function shatter(character: Model)
	sound(character:GetPivot().Position, "RockBreak", 0.8, 1.5)
end

local function armorUp(player: Player, character: Model)
	token += 1
	local mine = token
	tokens[player] = mine
	character:SetAttribute("FlameArmor", true)
	character:SetAttribute("FlameArmorUntil", now() + Config.FlameArmor.Time)
	CollectionService:AddTag(character, "FireArmored") -- each screen shows its flames (AbilityLooksController)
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
			CollectionService:RemoveTag(character, "FireArmored")
			shatter(character)
		end
	end)
end

-- DamageService: their armor just took a hit in their place.
local function absorbed(character: Model)
	character:SetAttribute("FlameArmorUntil", nil)
	CollectionService:RemoveTag(character, "FireArmored")
	shatter(character)
end

handlers.FlameArmor = function(phase: string, cast: Cast)
	local player = cast.player
	local character = player.Character
	if phase ~= "use" or not character or not cast.ready() then
		return
	end
	-- once a life, and not while it is already on; the ability test (Studio) may light it again once it is gone
	if character:GetAttribute("FlameArmor") or (lit[player] == character and not player:GetAttribute("AbilityTest")) then
		return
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

-- A kill by someone whose armor is still on: an orb somewhere around the victim's head, for them to shoot to
-- refresh it.
local FIREBALL_SIZE = 0.9 -- the FireBall's particles, this times as big as made
local FIREBALL_NEAR, FIREBALL_FAR = 2.5, 5 -- how far from the head, across
local FIREBALL_LOW, FIREBALL_HIGH = -1, 2.5 -- and up or down
local function orb(killer: Player, at: Vector3)
	local info = Config.FlameArmor
	local this = round
	local claimed = false
	-- a random spot around the head, like a target in an aim trainer, short of any wall between
	local angle = rng:NextNumber(0, math.pi * 2)
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(FIREBALL_NEAR, FIREBALL_FAR)
		+ Vector3.yAxis * rng:NextNumber(FIREBALL_LOW, FIREBALL_HIGH)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { CurrentMap.get() or workspace.Terrain, workspace.Terrain }
	local blocked = workspace:Raycast(at, offset, params)
	local spot = if blocked then blocked.Position - offset.Unit * (info.OrbSize / 2 + 0.3) else at + offset
	local ball: BasePart
	ball = kit.device(killer, CFrame.new(spot), Vector3.one * info.OrbSize, C.orbCore, 1, function()
		claimed = true
		local character = killer.Character
		local _, _, root = living(killer)
		if round ~= this or not character or not root or lit[killer] ~= character or not character:GetAttribute("FlameArmor") then
			return -- it only refreshes armor still on, never gives it back
		end
		armorUp(killer, character) -- the armor's time starts again
	end)
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	local found = kit.devices[ball]
	if found then
		found.mine = true -- only the killer may shoot it
		found.sees = false
	end
	-- the FireBall made in Studio, only its particles, smaller: the ball itself unseen
	ball.Transparency = 1
	local look = AbilityLooks.get("FireArmor", "FireBall")
	for _, item in if look then look:GetChildren() else {} do
		if not item:IsA("BasePart") then
			local copy = item:Clone()
			for _, emitter in copy:GetDescendants() do
				if emitter:IsA("ParticleEmitter") then
					local points = {}
					for i, point in emitter.Size.Keypoints do
						points[i] = NumberSequenceKeypoint.new(point.Time, point.Value * FIREBALL_SIZE, point.Envelope * FIREBALL_SIZE)
					end
					emitter.Size = NumberSequence.new(points)
				end
			end
			copy.Parent = ball
		end
	end
	sound(ball, "BombTick", 0.6, 1.8) -- a short chime
	task.delay(info.OrbTime, function()
		if not claimed and ball.Parent then
			sound(ball.Position, "Sand", 0.5, 0.7)
			ball:Destroy()
		end
	end)
end

-- AbilityService: every death. Each kill while the armor is on makes its own orb.
function AgentAbilities.killed(_victim: Player?, killer: Player?, character: Model?)
	if not killer or not character or lit[killer] ~= killer.Character then
		return
	end
	local own = killer.Character
	if not own or not own:GetAttribute("FlameArmor") then
		return -- only while their armor is still on: an orb refreshes it, it never gives it back
	end
	local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
	if head and head:IsA("BasePart") then
		orb(killer, head.Position)
	end
end

---------------------------------------------------------------------
-- 04 Water Wall
---------------------------------------------------------------------
-- Built after the Flame Wall, whose pieces it shares: see "04 Water Wall, the build", further down.
type WaterPiece = { body: Part } -- invisible: each screen draws the water (AbilityLooksController)
type Water = {
	id: string, -- what every screen knows it by
	key: string,
	pieces: { WaterPiece },
	up: boolean,
	built: boolean,
	supply: number,
	ends: number,
	toggled: number,
	sides: { [Player]: number },
	nextCheck: number,
}
local waters: { [Player]: Water } = {}
local updateWater: (Player, Water, number) -> () -- below, with the rest of it

---------------------------------------------------------------------
-- 05 Soothe
---------------------------------------------------------------------
local soothing: { [Player]: boolean } = {}

local function healNumber(root: BasePart, amount: number)
	fx("healNumber", root, amount, C.sootheRing)
end

local sootheCount = 0
local function soothe(player: Player)
	local info = Config.Soothe
	local this = round
	local _, humanoid, root = living(player)
	if not root then
		soothing[player] = nil
		return
	end
	local height = Aim.rootHeight(root, humanoid)
	sootheCount += 1
	local id = tostring(sootheCount)
	-- each screen shows it on them (AbilityLooksController: the Heal made in Studio), pulsing with each heal
	fx("sootheOn", id, root)
	sound(root, "Grass", 0.8, 0.8)
	for _ = 1, info.Pulses do
		task.wait(info.Every)
		local _, _, body = living(player)
		if round ~= this or not body then
			break
		end
		fx("soothePulse", id)
		sound(body, "BombTick", 0.35, 2)
		-- everyone in the ring but the caster, enemies too: health only, up to full
		local center = body.Position - Vector3.yAxis * (height - 0.08)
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
		end
	end
	fx("sootheOff", id)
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
-- One marked spot: the warning ring goes down on the floor at once (for everyone, the size of the targeting
-- circle), and the cluster drops in from above it, below any ceiling. Every screen shows it landing and going
-- off (AbilityLooksController: the Firecrackers made in Studio); here are the ring, the sounds and the hits.
local crackCount = 0
local function crackers(player: Player, floor: RaycastResult)
	local info = Config.Crackers
	local this = round
	local landing = floor.Position + Vector3.yAxis * 0.35
	local ringAnchor, ring = groundRing(floor.Position + Vector3.yAxis * 0.06, info.Radius, C.crackRing)
	ring.Visible = false -- no circle on the ground: only the Firecrackers' particles show where it lands
	local above = workspace:Raycast(landing, Vector3.yAxis * info.Drop, Aim.params())
	local height = if above then math.max(above.Distance - 1, 1) else info.Drop
	local seconds = 0.25 + height / 70
	local began = os.clock()
	while os.clock() - began < seconds and round == this do
		ring.Transparency = 0.1 + math.abs(math.sin(os.clock() * 10)) * 0.3
		task.wait()
	end
	if round ~= this then
		ringAnchor:Destroy()
		return
	end
	-- it lands, and moves with the platform
	local platform = floor.Instance
	local offset = platform.CFrame:ToObjectSpace(CFrame.new(landing))
	local center = landing
	crackCount += 1
	local id = tostring(crackCount)
	fx("crackersOn", id, floor.Position, platform)
	mapMarks["crackers" .. id] = {
		id = "crackers" .. id,
		kind = "Crackers",
		owner = player,
		position = center,
		radius = info.Radius,
		alive = function()
			return round == this and ringAnchor.Parent ~= nil
		end,
		where = function()
			return center
		end,
	}
	sound(landing, "GrenadeBounce", 0.8, 1.3) -- a soft clack
	local function place(): Vector3
		if platform.Parent then
			center = (platform.CFrame * offset).Position
			ringAnchor.CFrame = CFrame.new(center - Vector3.yAxis * 0.29)
		end
		return center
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
				fx("crackersOff", id)
				ringAnchor:Destroy()
				return
			end
			local spot = place()
			local last = burst == info.Bursts - 1 and pop == pops
			local amount = info.Pops[pop]
			if pop == 1 and (not broke or (spot - broke).Magnitude > 2) then
				broke = spot
				GrenadeService:breakAt(spot, player) -- like a grenade: the cover round it bursts
			end
			-- the pops: the last of a burst hits harder, a few at once
			local big = pop == pops
			fx("crackersPop", id, big)
			for n = 1, if big then 3 else 1 do
				sound(spot, "Pistol Fire", if n == 1 and big then 0.9 else 0.55, rng:NextNumber(1.3, 1.7) - (if n == 1 and big then 0.3 else 0))
			end
			-- each enemy in the ring right now takes one hit; walls and floors keep them safe
			for _, target in bodies() do
				if not isFoe(player, target) then
					continue
				end
				local off = target.root.Position - spot
				if Vector3.new(off.X, 0, off.Z).Magnitude <= info.Radius and math.abs(off.Y) < 6 and clear(spot + Vector3.yAxis * 0.6, target.root.Position) then
					hurt(target, amount, spot, player, "FIRE CRACKERS")
				end
			end
			if last then
				fx("crackersOff", id)
				ringAnchor:Destroy()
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
	fell: number?, -- os.clock() it started falling
	beeped: boolean,
}
local cams: { [Player]: Cam } = {}

local function setMode(player: Player, cam: Cam)
	player:SetAttribute("Dropcam", cam.mode)
	kit.networker:fire(player, "dropcam", cam.body, cam.mode, if cam.ends then now() + (cam.ends - os.clock()) else nil)
end

-- For BotService: where someone's Dropcam is and what it is doing ("mounted", "falling"...), if they have one.
function AgentAbilities.camOf(player: Player): (Vector3?, string?)
	local cam = cams[player]
	if not cam or not cam.body.Parent then
		return nil, nil
	end
	return cam.body.Position, cam.mode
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
	body:SetAttribute("MapMark", "Dropcam") -- the minimap shows it (MinimapService)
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
		-- falling too long (off the map, or caught on a slope too steep to land on): it goes off
		cam.fell = cam.fell or os.clock()
		if os.clock() - (cam.fell :: number) > 3 or position.Y < workspace.FallenPartsDestroyHeight + 20 then
			blow(player, cam)
			return
		end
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
			cam.fell = os.clock()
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
	if (phase == "drop" or phase == "blow") and GrenadeService:isLocked() then
		return -- in the buy phase it can be put up and watched through, not dropped or set off
	end
	if phase == "drop" then
		if cam and cam.mode == "mounted" then
			-- off the wall: gravity takes it straight down
			cam.mode = "falling"
			cam.fell = os.clock()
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
function AgentAbilities.drive(player: Player, yaw: number)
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
local holding: { [Player]: string } = {} -- the ability each one has out
local holdSince: { [Player]: number } = {}

-- Puts what ability `name` looks like in their right hand, or with nil takes it away. Only HeldAbility is put on
-- their character (and it is tagged HoldingAbility): every screen makes the ball, the drone or an orb in that
-- hand itself (AbilityLooksController), so the server holds none of it.
function AgentAbilities.hold(player: Player, name: string?)
	local had = holding[player]
	holding[player] = nil
	holdSince[player] = nil
	local character = player.Character
	if had and character then
		character:SetAttribute("HeldAbility", nil)
		CollectionService:RemoveTag(character, "HoldingAbility")
	end
	if not name or not character then
		return
	end
	character:SetAttribute("HeldAbility", name)
	CollectionService:AddTag(character, "HoldingAbility")
	holding[player] = name
	holdSince[player] = os.clock()
end

-- Where what they hold is: just under their right hand (or their middle, without one).
local function heldAt(character: Model, root: BasePart): Vector3
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		return (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.35, 0)).Position
	end
	return root.Position
end

---------------------------------------------------------------------
-- 08 Mud Puddle: an earthquake
---------------------------------------------------------------------
-- A thrown stone lands and the ground in Radius shakes for Time. Every screen shows it (AbilityLooksController:
-- the EarthquakeGround made in Studio, its HandBall flying, its Ground Particles where it lands); here are only
-- where it is, the sounds and who it slows. Enemies standing in it are slowed, their steps crunch, and their
-- screens shake (the client reads QuakeUntil on their root).
type Puddle = {
	id: string, -- what every screen knows it by
	owner: Player,
	floor: BasePart,
	offset: CFrame,
	center: Vector3,
	ends: number,
	inside: { [Model]: { at: Vector3 } },
	nextCheck: number,
	nextTremor: number,
	nextRumble: number,
	round: number,
}
local puddles: { Puddle } = {}
local squelched: { [Model]: number } = {} -- last crunch under each enemy, across every quake, so overlaps don't double up
local mudCount = 0

-- A puff of dust, with grit flying out of it.
local function dustPuff(at: Vector3, count: number, speed: number)
	fx("dustPuff", at, count, speed, C.quakeDust, C.quakeRock)
end

local function quake(player: Player, origin: Vector3, direction: Vector3)
	local info = Config.Mud
	local this = round
	local points, floor = Aim.mudPath(origin, direction)
	if not floor then
		return
	end
	mudCount += 1
	local id = tostring(mudCount)
	fx("mudThrow", id, points, Aim.MUD_STEP)
	sound(points[1], "GrenadeThrow", 0.6, 0.7)
	local lands = os.clock() + math.max(#points - 1, 0) * Aim.MUD_STEP
	while os.clock() < lands and round == this do
		task.wait()
	end
	if round ~= this then
		fx("mudEnd", id)
		return
	end
	-- a heavy thud as the ground starts to shake
	local center = floor.Position
	local surface = floor.Instance :: BasePart
	fx("mudLand", id, center, surface)
	sound(center, "RockBreak", 1, 0.55, 90)
	sound(center, "Explosion", 0.35, 0.45, 90)
	table.insert(puddles, {
		id = id,
		owner = player,
		floor = surface,
		offset = surface.CFrame:ToObjectSpace(CFrame.new(center)),
		center = center,
		ends = os.clock() + info.Time,
		inside = {},
		nextCheck = 0,
		nextTremor = os.clock() + info.Tremor,
		nextRumble = 0,
		round = this,
	})
end

-- A tremor: the ground rumbles.
local function tremor(puddle: Puddle)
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
	fx("mudEnd", puddle.id)
end

local function updatePuddle(puddle: Puddle)
	local info = Config.Mud
	local clock = os.clock()
	if clock >= puddle.ends or round ~= puddle.round then
		dryMud(puddle)
		return
	end
	-- it moves with what it landed on (each screen moves its look the same way)
	if puddle.floor.Parent then
		puddle.center = (puddle.floor.CFrame * puddle.offset).Position
	end
	if clock >= puddle.nextTremor then
		puddle.nextTremor = clock + info.Tremor
		tremor(puddle)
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
			kit.networker:fire(other, "scanned", Bodies.idOfBody(target.character), info.Reveal)
		end
	end
	if target.player then
		kit.networker:fire(target.player, "scannedMe", info.Reveal)
		kit.reveal(target.player, info.Reveal)
	end
end

local SCAN_TOSS = 4 -- studs ahead the Scan's rock lands

local function scan(player: Player, root: BasePart, humanoid: Humanoid?, forward: Vector3, range: number)
	local info = Config.Scan
	local this = round
	local right = forward:Cross(Vector3.yAxis).Unit
	local floorY = Aim.feet(root, humanoid).Y
	local start = Vector3.new(root.Position.X, root.Position.Y + 0.5, root.Position.Z) -- chest height
	-- the rock in the hand is tossed onto the ground just ahead and breaks (each screen: AbilityLooksController)
	local hand = root.Parent and (root.Parent:FindFirstChild("RightHand") or root.Parent:FindFirstChild("Right Arm"))
	local toss = SCAN_TOSS
	local blocked = workspace:Raycast(start, forward * (toss + 1), Aim.params())
	if blocked then
		toss = math.max(blocked.Distance - 1, 0.5)
	end
	fx("scanThrow", if hand and hand:IsA("BasePart") then hand.Position else start, Vector3.new(start.X, floorY, start.Z) + forward * toss)
	-- the warning, for everyone: the ground grumbles. Time to stop moving.
	sound(root, "RockHit", 0.9, 0.4, 120)
	task.wait(info.Warn)
	if round ~= this then
		return
	end
	-- the seismic wave rolls down the lane, through walls (each screen: AbilityLooksController, the
	-- EarthquakeGround made in Studio)
	local low = Vector3.new(start.X, floorY, start.Z)
	fx("scanWave", low, forward, range, info.Speed)
	sound(start, "RockBreak", 1, 0.45, 160) -- the crack of it starting
	sound(start, "Explosion", 0.4, 0.35, 160) -- and the deep thump
	local checked: { [Model]: boolean } = {}
	local began = os.clock()
	local last = 0
	local nextRumble = 0
	while round == this do
		local reach = math.min((os.clock() - began) * info.Speed, range)
		local clock = os.clock()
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
-- The left button tosses the ball underhand out of the hand; it bounces off walls, and where it lands it runs
-- on along the floor, stopping at the first wall. While the button is held it turns toward where its caster
-- looks (AgentAbilities.drive); let go and it runs on straight, to Length along its path. A short Delay later
-- the wall rises from the near end to the far end and burns: it hurts enemies in it, heals its caster once a
-- cast, and blocks sight (kit.walls) from both sides. Anyone can still walk and shoot through.
-- The look is the one made in Studio when there is one (Shared/AbilityLooks, FlameWall): the Ball, and a
-- FireWallSegment for each piece, its beams running from its A0 up to its EndPart's A1. While the ball runs,
-- each piece shows only its Bottom beam, stretching out after the ball; as the wall rises the other beams come
-- on and fade in from the floor up to the transparency they were made with.
type Section = { from: Vector3, to: Vector3, frame: CFrame, length: number, glow: Part, starts: number, lit: boolean }

local TOSS_GRAVITY = 70 -- studs a second, a second: a slower fall than Roblox's, so the toss reads
local SMOOTH = 2 -- the wall's height along the floor is smoothed over this many pieces either side
local WATER_REACH = 300 -- how far down the Water Wall's water can fall
local WATER_STEP = 1 -- studs the floor must rise or fall between two of its points to count as a step

-- Rays that only hit these folders of the map (all of it with nil).
local function mapParams(names: { string }?): RaycastParams
	local map = CurrentMap.get()
	local list = {}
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

-- Floors and ramps, for the flame to run along.
local function floorParams(): RaycastParams
	return mapParams({ "Floor", "Ramps" })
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

-- Each wall has a name that every screen knows it by (AbilityLooksController, through fx).
local wallCount = 0
local function wallId(): string
	wallCount += 1
	return tostring(wallCount)
end

-- Fire rises over one section, from the floor up: each screen shows it (AbilityLooksController), and here it
-- starts hiding what is behind it.
local function rise(section: Section)
	local info = Config.FlameWall
	section.lit = true
	section.glow.Size = Vector3.new(info.Thickness, info.Height + 0.6, section.length + 0.6)
	section.glow.CFrame = section.frame + Vector3.yAxis * (info.Height / 2 + 0.3)
	table.insert(kit.walls, section.glow) -- it hides what is behind it from now on
	CollectionService:AddTag(section.glow, "SightWall")
	CollectionService:AddTag(section.glow, "FlameWallFire") -- clients flash and go blind going through it (FlameWallController)
end

-- The ball as the server knows it: an invisible part, as big as the one made in Studio, that each screen draws
-- the ball on (AbilityLooksController).
local function newBall(at: Vector3): BasePart
	local template = AbilityLooks.get("FlameWall", "Ball")
	local size = if template and template:IsA("BasePart") then template.Size else Vector3.one * 0.9
	return part({ Name = "FlameBall", Shape = Enum.PartType.Ball, Size = size, CFrame = CFrame.new(at), Transparency = 1 })
end

-- Rolls the ball underhand from `hand` along `heading`: it drops out low, bouncing off walls, and lands on the
-- floor. Returns where it landed and which way it was going.
local function toss(ball: BasePart, hand: Vector3, heading: Vector3, this: number): (Vector3, Vector3)
	local info = Config.FlameWall
	local params = mapParams()
	local radius = ball.Size.Y / 2
	local position = hand
	local velocity = heading * info.TossSpeed + Vector3.yAxis * info.TossUp
	local flying = 0
	local landed = false
	while not landed and flying < info.Toss and round == this do
		local dt = task.wait()
		flying += dt
		velocity -= Vector3.yAxis * TOSS_GRAVITY * dt
		local move = velocity * dt
		local hit = if move.Magnitude > 1e-4 then workspace:Raycast(position, move + move.Unit * radius, params) else nil
		if hit and hit.Normal.Y > 0.6 then
			position = hit.Position
			landed = true
		elseif hit then
			-- off a wall (or a ceiling): it bounces back with half the speed
			position = hit.Position + hit.Normal * radius
			velocity = (velocity - 2 * velocity:Dot(hit.Normal) * hit.Normal) * 0.5
		else
			position += move
		end
		ball.CFrame = CFrame.new(position)
	end
	if not landed then
		local floor = workspace:Raycast(position, Vector3.yAxis * -30, floorParams())
		if floor then
			position = floor.Position
		end
	end
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	return position, if flat.Magnitude > 0.5 then flat.Unit else heading
end

local function flameWall(player: Player, hand: Vector3, heading: Vector3)
	local info = Config.FlameWall
	local this = round
	local id = wallId()
	local draw: Drawing = { steer = heading, steering = true }
	drawing[player] = draw
	if typeof(player) == "Instance" then
		player:SetAttribute("FlameWallOut", true) -- their gun stays down until it has run out (AbilityAim)
	end
	local params = floorParams()
	local walls = mapParams({ "Walls", "Cover" })

	-- tossed underhand: it lands a few studs ahead and runs on from there, leaving a burning line (each screen
	-- draws the ball on this part and the line from the pieces it is sent)
	local ball = newBall(hand)
	local lift = ball.Size.Y / 2
	fx("flameWallStart", id, ball)
	sound(ball, "GrenadeThrow", 0.9, 0.7)
	local start
	start, heading = toss(ball, hand, heading, this)
	local points = { start }
	local position = start
	local travelled = 0
	local into: Vector3? = nil -- where it ran into a wall: the flame goes on into it, so none of it is left open
	-- where it has been; each point is laid two behind, once the floor's height either side of it is known, at
	-- that height smoothed over its neighbours (never higher than the floor there, so it never floats): it goes
	-- up and down steps and ramps in a curve rather than in corners
	local trail = { start }
	local function lay(to: Vector3)
		local from = points[#points]
		local way = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		if way.Magnitude > 0.05 then
			fx("flamePiece", id, from, to, way.Magnitude / info.Speed)
		end
		table.insert(points, to)
	end
	local function smoothed(i: number): Vector3
		local here = trail[i]
		local sum, weights = 0, 0
		for j = math.max(1, i - SMOOTH), math.min(#trail, i + SMOOTH) do
			local weight = SMOOTH + 1 - math.abs(j - i)
			sum += trail[j].Y * weight
			weights += weight
		end
		return Vector3.new(here.X, math.min(here.Y, sum / weights), here.Z)
	end
	local function saveTo(to: Vector3)
		table.insert(trail, to)
		local i = #trail - SMOOTH
		if i > 1 then
			lay(smoothed(i))
		end
	end
	local function flush()
		for i = math.max(2, #trail - SMOOTH + 1), #trail do
			lay(if i == #trail then trail[i] else smoothed(i))
		end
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
		-- it stops at the first wall in its way
		local blocked = workspace:Raycast(position + Vector3.yAxis * lift, heading * (step + lift), walls)
		if blocked then
			ahead = Vector3.new(blocked.Position.X, position.Y, blocked.Position.Z) - heading * lift
			into = Vector3.new(blocked.Position.X, position.Y, blocked.Position.Z) + heading
			travelled = info.Length
		else
			travelled += step
		end
		local floor = workspace:Raycast(Vector3.new(ahead.X, position.Y + 5, ahead.Z), Vector3.yAxis * -12, params)
		position = Vector3.new(ahead.X, if floor then floor.Position.Y else position.Y, ahead.Z)
		ball.CFrame = CFrame.new(position + Vector3.yAxis * lift)
		if (position - trail[#trail]).Magnitude >= info.Piece then
			saveTo(position)
		end
	end
	if (position - trail[#trail]).Magnitude > 0.3 then
		saveTo(position)
	end
	if into and round == this then
		saveTo(into)
	end
	flush()
	drawing[player] = nil
	if typeof(player) == "Instance" then
		player:SetAttribute("FlameWallOut", nil)
	end
	ball:Destroy() -- each screen's ball flares and goes
	if round ~= this then
		fx("flameDrop", id)
		return
	end

	-- a moment later it ignites: fire rises from the near end to the far end. Here each section is only an
	-- invisible part, there to hide what is behind it once it is burning.
	local lit = os.clock() + info.Delay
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
		local glow = part({ Size = Vector3.new(info.Thickness, 0.1, way.Magnitude + 0.6), CFrame = frame, Transparency = 1 })
		table.insert(sections, { from = from, to = to, frame = frame, length = way.Magnitude, glow = glow, starts = lit + along / info.Rise, lit = false })
		along += way.Magnitude
	end
	fx("flameIgnite", id, info.Delay, info.Rise)
	local middle = points[math.max(math.ceil(#points / 2), 1)]
	local burning = lit + info.Time
	mapMarks["flame" .. id] = {
		id = "flame" .. id,
		kind = "FlameWall",
		owner = player,
		position = middle,
		points = thin(points, 12),
		alive = function()
			return round == this and os.clock() < burning
		end,
	}
	task.delay(info.Delay, function()
		if round == this then
			sound(middle, "Explostion 2", 0.6, 0.5, 140) -- the roar
		end
	end)
	local healed = false
	local nextTick = 0
	local nextRoar = lit + 2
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
		CollectionService:RemoveTag(section.glow, "SightWall")
		CollectionService:RemoveTag(section.glow, "FlameWallFire")
		section.lit = false
		section.glow:Destroy()
	end
	fx("flameDrop", id)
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
	local character, humanoid, root = living(player)
	if not level or not root or not humanoid or not character then
		return
	end
	cast.spend(Config.FlameWall.Cooldown) -- from the click
	-- out of the hand it is held in, unless that is through a wall
	local from = heldAt(character, root)
	if workspace:Raycast(root.Position, from - root.Position, mapParams()) then
		from = root.Position
	end
	task.spawn(flameWall, player, from, level)
end

---------------------------------------------------------------------
-- 04 Water Wall, the build (its state is up with the other abilities, at 04)
---------------------------------------------------------------------
-- The left button sends the drone up out of the hand to the top of the wall, and it flies straight on where it
-- was aimed, over everything, to Length: walls don't stop it. Under it the wall pours straight down to the floor,
-- piece by piece. The pieces are the WaterWallSegment made in Studio (Shared/AbilityLooks, WaterWall), laid edge
-- to edge like the Flame Wall's, tilted with the floor and smoothed over it. It blocks sight (kit.walls) from both
-- sides; the key lowers it and raises it again while there is Supply; it dries up when that runs out or after Life.
-- A piece starts or stops hiding what is behind it.
local function block(piece: WaterPiece, on: boolean)
	local index = table.find(kit.walls, piece.body)
	if on and not index then
		table.insert(kit.walls, piece.body)
		CollectionService:AddTag(piece.body, "SightWall") -- clients draw no outlines through it (Shared/SightWalls)
		CollectionService:AddTag(piece.body, "WaterWallFire") -- clients' screens go blue through it (FlameWallController)
	elseif not on and index then
		table.remove(kit.walls, index)
		CollectionService:RemoveTag(piece.body, "SightWall")
		CollectionService:RemoveTag(piece.body, "WaterWallFire")
	end
end

local function lowerOrRaise(water: Water, up: boolean)
	water.up = up
	for _, piece in water.pieces do
		block(piece, up)
	end
	fx("waterWallState", water.id, if up then "up" else "down")
	local middle = water.pieces[math.ceil(#water.pieces / 2)]
	if middle then
		sound(middle.body.Position, "WaterSplash", if up then 0.9 else 0.5, if up then 1 else 0.8, 90)
	end
end

local function dryUp(player: Player, water: Water)
	if waters[player] ~= water then
		return
	end
	waters[player] = nil
	player:SetAttribute("WaterLeft", nil)
	for _, piece in water.pieces do
		block(piece, false)
		piece.body:Destroy()
	end
	fx("waterWallState", water.id, "dry")
	kit.cooldown(player, water.key, Config.WaterWall.Cooldown)
end

local function waterWall(player: Player, key: string, hand: Vector3, heading: Vector3)
	local info = Config.WaterWall
	local this = round
	local height = info.Height
	local water: Water = {
		id = wallId(),
		key = key,
		pieces = {},
		up = true,
		built = false,
		supply = info.Supply,
		ends = os.clock() + info.Life,
		toggled = os.clock(),
		sides = {},
		nextCheck = 0,
	}
	waters[player] = water
	player:SetAttribute("WaterLeft", info.Supply)
	local params = floorParams()

	-- the line, all at once: straight from just in front of the hand to Length, a point every Piece (through walls:
	-- it comes from above). The top is level, Height over the floor where it starts; at each point the water falls
	-- from there to the first thing under it (floor, crate, the top of a wall), however far down that is, and never
	-- through anything. Where something stands taller than the top, there is no water.
	local first = hand + heading * 2
	local ground = workspace:Raycast(first + Vector3.yAxis * 2, Vector3.yAxis * -30, params)
	local level = (if ground then ground.Position.Y else hand.Y - 3) + height
	local solid = mapParams()
	local inside = OverlapParams.new()
	inside.FilterType = Enum.RaycastFilterType.Include
	inside.FilterDescendantsInstances = solid.FilterDescendantsInstances
	local function under(x: number, z: number, last: number): number
		if #workspace:GetPartBoundsInBox(CFrame.new(x, level - 0.3, z), Vector3.new(0.3, 0.4, 0.3), inside) > 0 then
			return level -- something taller than the wall stands here
		end
		local hit = workspace:Raycast(Vector3.new(x, level, z), Vector3.yAxis * -WATER_REACH, solid)
		return if hit then hit.Position.Y else last
	end
	-- where the floor steps up or down between two points (onto a crate, off a ledge), the edge is found and the
	-- water goes straight up or down there, hugging it, instead of cutting the corner
	local points = {}
	local previous: Vector3? = nil
	local bottom = level - height
	for i = 0, math.ceil(info.Length / info.Piece) do
		local at = first + heading * math.min(i * info.Piece, info.Length)
		local here = under(at.X, at.Z, bottom)
		if previous and math.abs(here - previous.Y) > WATER_STEP then
			local low, high = 0, 1 -- how far from `previous` to `at`: still its height, already changed
			for _ = 1, 7 do
				local middle = (low + high) / 2
				local probe = previous:Lerp(at, middle)
				if math.abs(under(probe.X, probe.Z, previous.Y) - previous.Y) <= WATER_STEP then
					low = middle
				else
					high = middle
				end
			end
			local edge = previous:Lerp(at, high)
			table.insert(points, Vector3.new(edge.X, previous.Y, edge.Z))
			table.insert(points, Vector3.new(edge.X, under(edge.X, edge.Z, here), edge.Z))
		end
		bottom = here
		previous = Vector3.new(at.X, here, at.Z)
		table.insert(points, previous)
	end

	-- every screen is sent the whole line and flies the drone and pours the water itself (AbilityLooksController);
	-- here only invisible pieces are laid, on the same beat, to hide what is behind once the water is down
	local function pour(a: Vector3, b: Vector3)
		local way = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		if way.Magnitude < 0.05 then
			return
		end
		local mid = (a + b) / 2
		local foot = math.min(a.Y, b.Y)
		local tall = level - foot
		if tall < 0.3 then
			return -- under something taller than the wall
		end
		local frame = CFrame.lookAlong(Vector3.new(mid.X, foot + tall / 2, mid.Z), way)
		local body = part({ Size = Vector3.new(info.Thickness, tall, way.Magnitude + 0.05), CFrame = frame, Transparency = 1 })
		local piece: WaterPiece = { body = body }
		table.insert(water.pieces, piece)
		task.delay(info.Fall, function()
			if waters[player] == water and water.up then
				block(piece, true)
			end
		end)
	end
	fx("waterWall", water.id, hand, points, level, info.Climb, info.Speed, info.Fall)
	sound(hand, "GrenadeThrow", 0.7, 1.3)
	-- when the drone is over each point (the same sums as every screen's)
	local due = os.clock() + info.Climb
	while os.clock() < due and round == this and waters[player] == water do
		task.wait()
	end
	if round == this and waters[player] == water then
		sound(points[1], "WaterSplash", 0.8, 1, 90)
		for i = 2, #points do
			pour(points[i - 1], points[i])
			due += Vector3.new(points[i].X - points[i - 1].X, 0, points[i].Z - points[i - 1].Z).Magnitude / info.Speed
			while os.clock() < due and round == this and waters[player] == water do
				task.wait()
			end
			if round ~= this or waters[player] ~= water then
				break
			end
		end
	end
	if waters[player] == water then
		water.built = true
	end
end

handlers.WaterWall = function(phase: string, cast: Cast)
	local player = cast.player
	local water = waters[player]
	if phase == "toggle" then
		-- a tap lowers it or raises it again, once it is all poured
		if water and water.built and os.clock() - water.toggled >= Config.WaterWall.Toggle then
			water.toggled = os.clock()
			lowerOrRaise(water, not water.up)
		end
		return
	end
	if phase ~= "use" or water or not cast.ready() then
		return
	end
	local _, direction = aimed(cast)
	local level = direction and Aim.flat(direction)
	local character, _, root = living(player)
	if not level or not root or not character then
		return
	end
	cast.spend(nil) -- its cooldown starts when it is gone
	-- out of the hand the drone is held in, unless that is through a wall
	local from = heldAt(character, root)
	if workspace:Raycast(root.Position, from - root.Position, mapParams()) then
		from = root.Position
	end
	task.spawn(waterWall, player, cast.key, from, level)
end

updateWater = function(player: Player, water: Water, dt: number)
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
	for _, other in Roster.all() do
		local _, _, root = living(other)
		local side, point = nil, nil
		if root and water.up then
			for _, piece in water.pieces do
				local body = piece.body
				local at = body.CFrame:PointToObjectSpace(root.Position)
				if math.abs(at.X) < 4 and math.abs(at.Z) <= body.Size.Z / 2 and math.abs(at.Y) <= body.Size.Y / 2 + 2 then
					side = if at.X >= 0 then 1 else -1
					point = body.CFrame * Vector3.new(0, at.Y, at.Z)
					break
				end
			end
		end
		if side and point and water.sides[other] and water.sides[other] ~= side then
			sparks(point, C.foam, 30, 7)
			sound(point, "WaterSplash", 0.6, 1.1, 60)
		end
		water.sides[other] = side
	end
end

---------------------------------------------------------------------
-- Every frame, and a new round
---------------------------------------------------------------------
function AgentAbilities.update(dt: number)
	for _, portal in table.clone(portals) do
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

-- For the minimap (AbilityService:markers): the abilities out on the map that last a while, as
-- { id, kind, owner, position, radius?, points? }: zones have a radius, walls are a line of points.
function AgentAbilities.mapMarks(): { any }
	local list = {}
	for key, found in mapMarks do
		if found.alive() then
			if found.where then
				found.position = found.where()
			end
			table.insert(list, found)
		else
			mapMarks[key] = nil
		end
	end
	for _, puddle in puddles do
		if puddle.round == round and os.clock() < puddle.ends then
			table.insert(list, { id = "mud" .. puddle.id, kind = "Mud", owner = puddle.owner, position = puddle.center, radius = Config.Mud.Radius })
		end
	end
	for owner, water in waters do
		local points = {}
		for _, piece in water.pieces do
			if piece.body.Parent then
				table.insert(points, piece.body.Position)
			end
		end
		if #points > 0 then
			local kind = if water.up then "WaterWall" else "WaterWallDown"
			table.insert(list, { id = "water" .. water.id, kind = kind, owner = owner, position = points[math.ceil(#points / 2)], points = thin(points, 12) })
		end
	end
	for _, portal in portals do
		if portal.owner then
			table.insert(list, { id = "rift" .. portal.id, kind = "Rift", owner = portal.owner, position = portal.frame.Position })
		end
	end
	return list
end

function AgentAbilities.reset()
	round += 1
	fx("wallsClear") -- every screen's walls go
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
		AgentAbilities.hold(player, nil)
	end
	for _, player in Roster.all() do
		local character = player.Character
		if character then
			character:SetAttribute("FlameArmor", nil)
			character:SetAttribute("FlameArmorUntil", nil)
			CollectionService:RemoveTag(character, "FireArmored")
		end
	end
end

function AgentAbilities.forget(player: Player)
	stopAim(player)
	AgentAbilities.hold(player, nil)
	waters[player] = nil
	cams[player] = nil
	shocked[player] = nil
	soothing[player] = nil
	lit[player] = nil
	tokens[player] = nil
	traveling[player] = nil
	drawing[player] = nil
end

function AgentAbilities.init(given: Kit)
	kit = given
	AbilityLooks.store() -- the looks made in Studio, out of the world
	DamageService.absorbed = absorbed
end

return AgentAbilities
