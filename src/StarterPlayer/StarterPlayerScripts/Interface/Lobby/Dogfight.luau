-- The menu's sky: jets come in over the city two by two, one after the other's tail, shooting. Mostly the one in front is
-- hit: it burns, goes down trailing smoke, and blows up where it comes down. Sometimes it gets away. Then more come.
-- Only on our own screen, and seen from the MenuCamera part, which looks along its own LookVector: every place here is in
-- studs to its right, above it and ahead of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))

local DUELS = 2 -- pairs in the sky at once (one on a phone)
local FIRST_WAIT = 2 -- seconds before the first come
local GAP = { 2, 5 } -- seconds between a pair that is done and the next
local FIGHT = { 7, 12 } -- seconds before it is settled
local ESCAPES = 0.2 -- how often the one in front gets away

local SCALE = 1.4 -- times the jet's size in Assets.Models
local SKY = { low = Vector3.new(-190, 60, 270), high = Vector3.new(190, 118, 410) } -- where they fight: under the top bar, over the roofs
local CRASH = { low = Vector3.new(-120, 0, 260), high = Vector3.new(130, 0, 430) } -- and come down: between the buttons and the character
local SPEED = 185 -- studs/second
local TURN = 1.75 -- radians/second
local BEHIND = 42 -- studs the chaser wants to be behind
local FALL = { 1.7, 2.3 } -- seconds from being hit to the ground
local GROUND = -18 -- studs from the camera's height: among the roofs

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local BLAST = "BombExplosionVFXV2" -- in Assets.Effects
local TRACER_SPEED, TRACER_LIFE = 720, 0.5
local MISSILE_SPEED = 400

local rng = Random.new()

local Dogfight = {}

type Jet = {
	model: Model,
	at: Vector3,
	way: Vector3, -- unit
	up: Vector3,
	speed: number,
	burner: ParticleEmitter?,
}
type Tracer = { part: BasePart, way: Vector3, dies: number }
type Duel = {
	prey: Jet?,
	chaser: Jet?,
	goal: Vector3,
	nextGoal: number,
	ends: number, -- when it is settled
	escapes: boolean,
	leaving: boolean,
	gone: Vector3, -- where they leave to
	burst: number, -- shoots until then
	nextBurst: number,
	nextShot: number,
	missile: { part: BasePart, way: Vector3, smoke: ParticleEmitter, dies: number }?,
	fall: { from: Vector3, over: Vector3, to: Vector3, began: number, takes: number, spin: number, part: BasePart }?,
	done: boolean,
}

local folder: Folder
local template: Model
local view: CFrame -- the camera's place, level
local duels: { Duel } = {}
local tracers: { Tracer } = {}
local spare: { BasePart } = {}

-- a place `right`, `up` and `ahead` of the camera, in the world
local function place(at: Vector3): Vector3
	return view:PointToWorldSpace(Vector3.new(at.X, at.Y, -at.Z))
end

local function skyPoint(): Vector3
	return place(Vector3.new(
		rng:NextNumber(SKY.low.X, SKY.high.X),
		rng:NextNumber(SKY.low.Y, SKY.high.Y),
		rng:NextNumber(SKY.low.Z, SKY.high.Z)
	))
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local new = Instance.new("ParticleEmitter") :: any
	for key, value in props do
		new[key] = value
	end
	new.Parent = parent
	return new
end

local function smoke(parent: Instance, color: Color3, size: number, rate: number, life: number): ParticleEmitter
	return emitter(parent, {
		Texture = SMOKE,
		Color = ColorSequence.new(color),
		Size = NumberSequence.new(size, size * 3.5),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(life * 0.7, life),
		Rate = rate,
		Speed = NumberRange.new(1, 4),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
	})
end

local function dot(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one * 0.5
	part.Transparency = 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = folder
	return part
end

-- The jet all others are copies of: turned so its pivot looks out of its nose, with its burner and the vapour off its wings.
local function buildTemplate(source: Model): Model
	local jet = source:Clone()
	local function find(name: string): BasePart?
		local found = jet:FindFirstChild(name, true)
		return if found and found:IsA("BasePart") then found else found and found:FindFirstChildWhichIsA("BasePart", true)
	end
	local glass, nozzle, wings = find("Canopy_Glass"), find("Nozzle"), find("Wings")
	local middle = jet:GetBoundingBox()
	local nose = if glass and nozzle then (glass.Position - nozzle.Position) * Vector3.new(1, 0, 1) else middle.LookVector
	nose = nose.Unit
	jet.PrimaryPart = nil
	jet.WorldPivot = CFrame.lookAlong(middle.Position, nose)
	jet:ScaleTo(jet:GetScale() * SCALE)
	if nozzle then
		local back = Instance.new("Attachment")
		back.Parent = nozzle
		back.WorldCFrame = CFrame.lookAlong(nozzle.Position - nose * nozzle.Size.Z * 0.45, -nose)
		emitter(back, {
			Name = "Burner",
			Texture = FIRE,
			Color = ColorSequence.new(Color3.fromRGB(170, 200, 255), Color3.fromRGB(255, 130, 50)),
			LightEmission = 1,
			LightInfluence = 0,
			Size = NumberSequence.new(nozzle.Size.X * 1.1, nozzle.Size.X * 0.2),
			Transparency = NumberSequence.new(0.1, 1),
			Lifetime = NumberRange.new(0.1, 0.16),
			Rate = 60,
			Speed = NumberRange.new(45, 60),
			SpreadAngle = Vector2.new(3, 3),
			EmissionDirection = Enum.NormalId.Front,
			LockedToPart = true,
		})
	end
	if wings then
		for _, side in { -1, 1 } do
			local ends = {}
			for n = 0, 1 do
				local at = Instance.new("Attachment")
				at.Position = Vector3.new(side * wings.Size.X / 2, n * 0.7, 0)
				at.Parent = wings
				ends[n] = at
			end
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = ends[0], ends[1]
			trail.FaceCamera = true
			trail.Transparency = NumberSequence.new(0.6, 1)
			trail.Lifetime = 1.1
			trail.Parent = wings
		end
	end
	for _, item in jet:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = false, false, false, false
		end
	end
	local cockpit = find("Cockpit") -- too small to see from here
	if cockpit then
		cockpit:Destroy()
	end
	return jet
end

local function newJet(at: Vector3, way: Vector3): Jet
	local model = template:Clone()
	model:PivotTo(CFrame.lookAlong(at, way))
	model.Parent = folder
	return {
		model = model,
		at = at,
		way = way.Unit,
		up = Vector3.yAxis,
		speed = SPEED,
		burner = model:FindFirstChild("Burner", true) :: ParticleEmitter?,
	}
end

-- Turns toward `goal` as fast as a jet can, leaning into the turn, and flies on.
local function fly(jet: Jet, goal: Vector3, dt: number)
	local to = goal - jet.at
	local old = jet.way
	if to.Magnitude > 1 then
		local angle = old:Angle(to.Unit)
		if angle > 1e-3 then
			local axis = old:Cross(to)
			axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.yAxis
			-- the last bit is eased, so it doesn't snap straight
			jet.way = (CFrame.fromAxisAngle(axis, math.min(angle * 2.2 * dt, TURN * dt)) * old).Unit
		end
	end
	local pull = (jet.way - old) / math.max(dt, 1e-3)
	jet.up = jet.up:Lerp((Vector3.yAxis * 0.55 + pull * 1.5).Unit, 1 - math.exp(-3.5 * dt))
	jet.at += jet.way * jet.speed * dt
	jet.model:PivotTo(CFrame.lookAlong(jet.at, jet.way, jet.up))
end

local function shoot(from: Jet, at: Vector3)
	local part = table.remove(spare)
	if not part then
		part = Instance.new("Part")
		part.Name = "Tracer"
		part.Size = Vector3.new(0.35, 0.35, 10)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 196, 110)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	end
	local start = from.at + from.way * 18
	local way = ((at - start).Unit + rng:NextUnitVector() * 0.035).Unit
	part.CFrame = CFrame.lookAlong(start, way)
	part.Parent = folder
	table.insert(tracers, { part = part, way = way, dies = os.clock() + TRACER_LIFE })
end

local function stepTracers(dt: number)
	local now = os.clock()
	for i = #tracers, 1, -1 do
		local tracer = tracers[i]
		if now > tracer.dies then
			tracer.part.Parent = nil
			table.insert(spare, tracer.part)
			tracers[i] = tracers[#tracers]
			tracers[#tracers] = nil
		else
			tracer.part.CFrame += tracer.way * TRACER_SPEED * dt
		end
	end
end

local function grown(size: NumberSequence, times: number): NumberSequence
	local points = {}
	for i, point in size.Keypoints do
		points[i] = NumberSequenceKeypoint.new(point.Time, point.Value * times, point.Envelope * times)
	end
	return NumberSequence.new(points)
end

-- One of the game's explosions, `times` as big, for being so far away.
local function blast(at: Vector3, times: number)
	local part = dot("Blast")
	part.Position = at
	Debris:AddItem(part, 9)
	local effects = ReplicatedStorage.Assets:FindFirstChild("Effects")
	local source = effects and effects:FindFirstChild(BLAST)
	if source then
		local made = source:Clone()
		made.Parent = part
		for _, item in made:GetDescendants() do
			if not item:IsA("ParticleEmitter") then
				continue
			end
			item.Enabled = false
			item.Size = grown(item.Size, times)
			item.Speed = NumberRange.new(item.Speed.Min * times, item.Speed.Max * times)
			item.Acceleration *= times
			task.delay((item:GetAttribute("EmitDelay") or 0) :: number, function()
				item:Emit((item:GetAttribute("EmitCount") or 10) :: number)
			end)
		end
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 170, 90), 60, 12
	glow.Parent = part
	task.delay(0.35, glow.Destroy, glow)
	return part
end

-- Hit: it burns, and comes down over a place in the city ahead of it that we can see.
local function hit(duel: Duel)
	local prey = duel.prey :: Jet
	local flash = dot("Hit")
	flash.Position = prey.at
	Debris:AddItem(flash, 1)
	emitter(flash, {
		Texture = FIRE,
		LightEmission = 1,
		LightInfluence = 0,
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 110, 30)),
		Size = NumberSequence.new(7, 14),
		Transparency = NumberSequence.new(0, 1),
		Lifetime = NumberRange.new(0.2, 0.35),
		Speed = NumberRange.new(8, 22),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 0,
	}):Emit(14)

	local takes = rng:NextNumber(FALL[1], FALL[2])
	local ahead = view:PointToObjectSpace(prey.at + prey.way * Vector3.new(1, 0, 1) * prey.speed * takes * 0.5)
	local to = place(Vector3.new(math.clamp(ahead.X, CRASH.low.X, CRASH.high.X), GROUND, math.clamp(-ahead.Z, CRASH.low.Z, CRASH.high.Z)))
	local part = dot("Burning")
	part.Position = prey.at
	emitter(part, {
		Name = "Fire",
		Texture = FIRE,
		LightEmission = 0.9,
		LightInfluence = 0,
		Color = ColorSequence.new(Color3.fromRGB(255, 205, 120), Color3.fromRGB(255, 80, 20)),
		Size = NumberSequence.new(5.5, 1.5),
		Transparency = NumberSequence.new(0.1, 1),
		Lifetime = NumberRange.new(0.3, 0.55),
		Rate = 70,
		Speed = NumberRange.new(2, 8),
		SpreadAngle = Vector2.new(180, 180),
	})
	smoke(part, Color3.fromRGB(38, 35, 33), 3.6, 70, 4)
	if prey.burner then
		prey.burner.Enabled = false
	end
	for _, item in prey.model:GetDescendants() do
		if item:IsA("Trail") then
			item.Enabled = false
		end
	end
	duel.fall = {
		from = prey.at,
		over = prey.at + prey.way * prey.speed * takes * 0.35, -- (so it starts out the way it was going, slower)
		to = to,
		began = os.clock(),
		takes = takes,
		spin = (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(4, 7),
		part = part,
	}
end

local function stepFall(duel: Duel, dt: number)
	local fall, prey = duel.fall :: any, duel.prey :: Jet
	local t = math.min((os.clock() - fall.began) / fall.takes, 1)
	local at = fall.from * (1 - t) ^ 2 + fall.over * 2 * t * (1 - t) + fall.to * t ^ 2
	local moved = at - prey.at
	if t < 1 then
		if moved.Magnitude > 0.01 then
			prey.way = prey.way:Lerp(moved.Unit, 1 - math.exp(-5 * dt)).Unit
		end
		prey.at = at
		-- it rolls over and over, faster as it goes
		local turned = fall.spin * (os.clock() - fall.began) * (0.4 + t)
		prey.model:PivotTo(CFrame.lookAlong(at, prey.way, Vector3.yAxis) * CFrame.Angles(0, 0, turned))
		fall.part.Position = at
		return
	end
	prey.model:Destroy()
	duel.prey, duel.fall = nil, nil
	for _, item in fall.part:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = false
		end
	end
	Debris:AddItem(fall.part, 5)
	local crater = blast(at + Vector3.yAxis * 6, 2.4)
	Audio.play("MenuCrash", crater)
	local plume = smoke(crater, Color3.fromRGB(45, 42, 40), 12, 9, 5) -- and it smokes there for a while
	plume.Acceleration = Vector3.new(2, 9, 0)
	task.delay(3.5, function()
		plume.Enabled = false
	end)
end

local function fireMissile(duel: Duel)
	local chaser = duel.chaser :: Jet
	local part = dot("Missile")
	part.Size = Vector3.new(0.6, 0.6, 4.6)
	part.Transparency = 0
	part.Color = Color3.fromRGB(225, 225, 225)
	part.CFrame = CFrame.lookAlong(chaser.at + chaser.way * 12 - chaser.up * 4, chaser.way)
	local back = Instance.new("Attachment")
	back.Position = Vector3.new(0, 0, 2.3)
	back.Parent = part
	duel.missile = {
		part = part,
		way = chaser.way,
		smoke = smoke(back, Color3.fromRGB(232, 232, 232), 1.1, 110, 1.4),
		dies = os.clock() + 4,
	}
end

local function stepMissile(duel: Duel, dt: number)
	local missile, prey = duel.missile :: any, duel.prey
	local to = if prey then prey.at - missile.part.Position else Vector3.zero
	local reach = MISSILE_SPEED * dt
	if prey and to.Magnitude > reach + 6 and os.clock() < missile.dies then
		missile.way = missile.way:Lerp(to.Unit, 1 - math.exp(-6 * dt)).Unit
		missile.part.CFrame = CFrame.lookAlong(missile.part.Position + missile.way * reach, missile.way)
		return
	end
	missile.smoke.Enabled = false
	missile.part.Transparency = 1
	Debris:AddItem(missile.part, 2)
	duel.missile = nil
	if prey then
		hit(duel)
	end
end

local function newDuel(): Duel
	local at, way
	if rng:NextNumber() < 0.35 then -- from behind us, over our heads
		at = place(Vector3.new(rng:NextNumber(-70, 70), rng:NextNumber(60, 85), -160))
		way = (skyPoint() - at).Unit
	else -- from the side
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		at = place(Vector3.new(side * 560, rng:NextNumber(80, 150), rng:NextNumber(280, 400)))
		way = (place(Vector3.new(0, 100, 320)) - at).Unit
	end
	local now = os.clock()
	local prey = newJet(at, way)
	Audio.play("MenuJet", prey.model:FindFirstChild("Fuselage", true) :: any)
	return {
		prey = prey,
		chaser = newJet(at - way * (BEHIND + 25) + Vector3.yAxis * 8, way),
		goal = skyPoint(),
		nextGoal = now + 2.5,
		ends = now + rng:NextNumber(FIGHT[1], FIGHT[2]),
		escapes = rng:NextNumber() < ESCAPES,
		leaving = false,
		gone = place(Vector3.new((if rng:NextNumber() < 0.5 then -1 else 1) * 900, 260, 420)),
		burst = 0,
		nextBurst = now + 2.5,
		nextShot = 0,
		done = false,
	}
end

local function inSky(at: Vector3): boolean
	local seen = view:PointToObjectSpace(at)
	return math.abs(seen.X) < SKY.high.X and seen.Y > SKY.low.Y - 15 and -seen.Z > SKY.low.Z - 40 and -seen.Z < SKY.high.Z + 40
end

local function away(at: Vector3): boolean
	return math.abs(view:PointToObjectSpace(at).X) > 700
end

local function step(duel: Duel, dt: number)
	local now = os.clock()
	local prey, chaser = duel.prey, duel.chaser
	if duel.missile then
		stepMissile(duel, dt)
	end
	if duel.fall then
		stepFall(duel, dt)
	elseif prey then
		if now > duel.nextGoal or (duel.goal - prey.at).Magnitude < 80 then
			duel.goal, duel.nextGoal = skyPoint(), now + rng:NextNumber(1.1, 2.1)
		end
		if now > duel.ends and not duel.missile then
			if duel.escapes then
				duel.leaving = true
			elseif chaser and inSky(prey.at) and (prey.at - chaser.at).Unit:Dot(chaser.way) > 0.8 then
				fireMissile(duel)
				duel.ends = now + 5
			end
		end
		-- it weaves on its way
		local weave = prey.way:Cross(Vector3.yAxis) * math.sin(now * 3.2) * 35
		fly(prey, if duel.leaving then duel.gone else duel.goal + weave, dt)
		if duel.leaving and away(prey.at) then
			prey.model:Destroy()
			duel.prey = nil
		end
	end
	if chaser then
		local target = duel.prey
		local after = target ~= nil and duel.fall == nil
		if after and target then
			local gap = (target.at - chaser.at).Magnitude
			chaser.speed = target.speed + math.clamp((gap - BEHIND) * 0.7, -30, 55)
			fly(chaser, target.at - target.way * BEHIND * 0.5, dt)
			local to = target.at - chaser.at
			if now > duel.nextBurst then
				duel.burst, duel.nextBurst = now + rng:NextNumber(0.35, 0.8), now + rng:NextNumber(1.2, 2.6)
			end
			if now < duel.burst and now > duel.nextShot and to.Unit:Dot(chaser.way) > 0.93 then
				duel.nextShot = now + 0.05
				shoot(chaser, target.at + target.way * target.speed * gap / TRACER_SPEED)
			end
		else -- its work is done
			chaser.speed += (SPEED * 1.25 - chaser.speed) * math.min(dt, 1)
			fly(chaser, duel.gone, dt)
			if away(chaser.at) then
				chaser.model:Destroy()
				duel.chaser = nil
			end
		end
	end
	duel.done = duel.prey == nil and duel.chaser == nil and duel.missile == nil
end

-- For a camera (MenuCamera): a duel that is worth watching now, or nil. Calling what this gives says where to look, and
-- whether it still goes on: until the one in front has come down, or got away.
function Dogfight.watch(): (() -> (Vector3, boolean))?
	for _, duel in duels do
		local prey = duel.prey
		if not prey or not duel.chaser or duel.fall or duel.leaving or not inSky(prey.at) then
			continue
		end
		local last = prey.at
		return function()
			local now, chaser = duel.prey, duel.chaser
			if now then
				last = if chaser and not duel.fall then now.at:Lerp(chaser.at, 0.4) else now.at
			end
			return last, now ~= nil and not duel.leaving
		end
	end
	return nil
end

function Dogfight.start(_self)
	local assets = ReplicatedStorage:WaitForChild("Assets", 30)
	local models = assets and assets:WaitForChild("Models", 30)
	local source = models and models:WaitForChild("FighterJet", 30)
	if not source or not source:IsA("Model") then
		warn("No FighterJet in Assets.Models: nothing flies over the menu")
		return
	end
	local camera = workspace:WaitForChild("MenuCamera", 30)
	if not camera or not camera:IsA("BasePart") then
		return
	end
	view = CFrame.lookAlong(camera.Position, camera.CFrame.LookVector * Vector3.new(1, 0, 1))
	template = buildTemplate(source)
	folder = Instance.new("Folder")
	folder.Name = "Dogfight"
	folder.Parent = workspace

	local most = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then 1 else DUELS
	local due: { number } = {}
	for i = 1, most do
		due[i] = os.clock() + FIRST_WAIT + (i - 1) * 6
	end
	RunService.PreRender:Connect(function(dt)
		dt = math.min(dt, 1 / 15)
		for i = 1, most do
			local duel = duels[i]
			if duel then
				step(duel, dt)
				if duel.done then
					duels[i] = nil :: any
					due[i] = os.clock() + rng:NextNumber(GAP[1], GAP[2])
				end
			elseif os.clock() > due[i] then
				duels[i] = newDuel()
			end
		end
		stepTracers(dt)
	end)
end

return Dogfight
