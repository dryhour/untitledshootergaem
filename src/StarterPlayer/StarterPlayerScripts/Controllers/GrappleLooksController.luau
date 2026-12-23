-- What the Grapple looks and sounds like, on every screen, made of nothing but Beams: the hook (a shaft with three claws
-- that fold back in flight and snap open as it bites), the rope to it, a flash as it leaves the hand and splinters where
-- it takes hold. GrappleController says when: `launch` with where it goes, `release` when it ends; the hook then flies
-- back to the hand and everything is gone. Nothing here changes the game.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Grapple
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local Rules = require(Shared:WaitForChild("GrappleRules"))

local GrappleArmController = require(script.Parent:WaitForChild("GrappleArmController"))

local CORD = Color3.fromRGB(38, 40, 46)
local STRAND = Color3.fromRGB(214, 170, 96)
local STEEL = Color3.fromRGB(150, 156, 166)
local EDGE = Color3.fromRGB(226, 231, 238)
local SPARK = Color3.fromRGB(255, 205, 130)
local DUST = Color3.fromRGB(190, 180, 165)

local CLAWS = 3
local SHAFT = 1 -- studs long
local CLAW = 0.75
local SPIN = 9 -- radians a second in flight
local BACK_SPEED, BACK_MOST = 300, 0.35 -- the hook coming back: studs a second, and seconds at most
-- the air rushing past us as it pulls: streaks around our way, hanging where they are while we go by
local STREAKS, STREAKS_FIRST = 45, 130 -- a second at full speed, and in the first moment
local STREAK_FROM = 14 -- studs a second below which there are none
local EXTRA = 1.5 -- seconds past the longest pull before one is taken away whatever we heard

type Claw = { root: Attachment, tip: Attachment, beam: Beam, edge: Beam, angle: number }
type Rope = {
	id: number,
	shot: Rules.Shot,
	holder: Part,
	born: number,
	lands: number, -- seconds after `born`
	distance: number,
	from: Vector3?, -- the hand as the hook left it
	hand: Attachment,
	knot: Attachment, -- the end of the shaft the rope is tied to
	nose: Attachment,
	claws: { Claw },
	cords: { Beam },
	shaft: { Beam },
	at: CFrame, -- the hook, nose along -Z
	landed: number?, -- when it bit, or met something it couldn't hold
	thrown: boolean,
	back: number?, -- when it started back
	backFrom: CFrame,
	backTime: number,
	reel: AudioPlayer?,
}
-- a short beam that flies off and fades
type Splinter = { a: Attachment, b: Attachment, beam: Beam, at: Vector3, velocity: Vector3, fall: number, length: number, born: number, life: number, faint: number }

local player = Players.LocalPlayer

local GrappleLooksController = {}

local ropes: { [number]: Rope } = {}
local splinters: { Splinter } = {}
local folder: Folder
local bits: Part? = nil -- holds the splinters' attachments, while there are any
local rng = Random.new()

local function holderPart(name: string): Part
	local new = Instance.new("Part")
	new.Name = name
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Transparency = 1
	new.Size = Vector3.one * 0.1
	new.CFrame = CFrame.identity
	new.Parent = folder
	return new
end

local function point(parent: Instance): Attachment
	local new = Instance.new("Attachment")
	new.Parent = parent
	return new
end

local function beam(a: Attachment, b: Attachment, color: Color3, wide: number, narrow: number, glow: number): Beam
	local new = Instance.new("Beam")
	new.Attachment0, new.Attachment1 = a, b
	new.Color = ColorSequence.new(color)
	new.Width0, new.Width1 = wide, narrow
	new.LightEmission = glow
	new.LightInfluence = 1 - glow
	new.Transparency = NumberSequence.new(0)
	new.FaceCamera = true
	new.Segments = 1
	new.Parent = a.Parent
	return new
end

-- An attachment's X axis is the way a curved beam leaves it.
local function aimed(at: Vector3, way: Vector3): CFrame
	local side = way:Cross(if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis).Unit
	return CFrame.fromMatrix(at, way, side)
end

---------------------------------------------------------------------
-- Splinters
---------------------------------------------------------------------
local function splinter(at: Vector3, velocity: Vector3, color: Color3, length: number, width: number, life: number, fall: number, glow: number, faint: number?)
	local home = bits
	if not home or not home.Parent then
		home = holderPart("Splinters")
		bits = home
	end
	local a, b = point(home :: Part), point(home :: Part)
	local new = beam(a, b, color, width, width * 0.3, glow)
	table.insert(splinters, { a = a, b = b, beam = new, at = at, velocity = velocity, fall = fall, length = length, born = os.clock(), life = life, faint = faint or 0 })
end

-- Out from a surface, or forward out of a hand: `spread` 0 to 1 says how wide.
local function burst(at: Vector3, way: Vector3, count: number, spread: number, speed: number, color: Color3, length: number, width: number, life: number, fall: number, glow: number)
	for _ = 1, count do
		local out = (way * (1.05 - spread) + rng:NextUnitVector() * spread)
		if out:Dot(way) < 0 then
			out -= way * 2 * out:Dot(way) -- never into it
		end
		splinter(at, out.Unit * speed * rng:NextNumber(0.5, 1.2), color, length * rng:NextNumber(0.6, 1.2), width, life * rng:NextNumber(0.7, 1.1), fall, glow)
	end
end

local function updateSplinters(dt: number)
	local now = os.clock()
	for index = #splinters, 1, -1 do
		local s = splinters[index]
		local u = (now - s.born) / s.life
		if u >= 1 or not s.beam.Parent then
			s.a:Destroy()
			s.b:Destroy()
			s.beam:Destroy()
			table.remove(splinters, index)
			continue
		end
		s.velocity = s.velocity * math.exp(-3 * dt) - Vector3.yAxis * s.fall * dt
		s.at += s.velocity * dt
		local way = if s.velocity.Magnitude > 0.1 then s.velocity.Unit else Vector3.yAxis
		s.a.WorldPosition = s.at
		s.b.WorldPosition = s.at - way * s.length * (1 - u)
		s.beam.Transparency = NumberSequence.new(s.faint + (1 - s.faint) * u * u)
	end
	if #splinters == 0 and bits then
		bits:Destroy()
		bits = nil
	end
end

---------------------------------------------------------------------
-- The hook and its rope
---------------------------------------------------------------------
local function handOf(id: number): Vector3?
	if id == player.UserId then
		local seen = GrappleArmController:hand()
		if seen then
			return seen
		end
	end
	local body = Bodies.of(id)
	local hand = body and (body:FindFirstChild("LeftHand") or body:FindFirstChild("HumanoidRootPart"))
	return if hand and hand:IsA("BasePart") then hand.Position else nil
end

-- `folded` 1: claws laid back along the shaft; 0: open. `size` 0 to 1: it leaves the hand, and comes back to it, small.
local function poseHook(rope: Rope, folded: number, size: number)
	local at = rope.at
	local nose = at.Position
	local tail = nose - at.LookVector * SHAFT * size
	rope.nose.WorldCFrame = aimed(nose, at.LookVector)
	rope.knot.WorldCFrame = aimed(tail, at.LookVector)
	for _, b in rope.shaft do
		b.Enabled = size > 0.05
	end
	rope.shaft[1].Width0, rope.shaft[1].Width1 = 0.2 * size, 0.13 * size
	rope.shaft[2].Width0, rope.shaft[2].Width1 = 0.07 * size, 0.05 * size
	local open = 1 - folded
	for _, claw in rope.claws do
		local out = (at * CFrame.Angles(0, 0, claw.angle)).UpVector
		-- from just behind the nose, out and back like an anchor's flukes
		local root = nose - at.LookVector * 0.12 * size
		local tip = root + (out * (0.18 + 0.5 * open) - at.LookVector * (0.62 - 0.32 * open)) * CLAW * size
		claw.root.WorldCFrame = aimed(root, (out + at.LookVector * 0.35).Unit)
		claw.tip.WorldCFrame = aimed(tip, -at.LookVector)
		for _, b in { claw.beam, claw.edge } do
			b.CurveSize0, b.CurveSize1 = 0.3 * size, 0.22 * size
			b.Enabled = size > 0.05
		end
		claw.beam.Width0, claw.beam.Width1 = 0.17 * size, 0.04 * size
		claw.edge.Width0, claw.edge.Width1 = 0.05 * size, 0.02 * size
	end
end

-- `slack` studs of sag, and `wave` studs of the rope whipping from side to side.
local function poseRope(rope: Rope, hand: Vector3, slack: number, wave: number)
	local knot = rope.knot.WorldPosition
	local span = knot - hand
	local length = span.Magnitude
	if length < 0.05 then
		span, length = Vector3.zAxis * 0.05, 0.05
	end
	local way = span.Unit
	local third = length / 3
	local side = way:Cross(if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis).Unit
	local t = os.clock() * 26
	local first = side * math.sin(t) + side:Cross(way) * math.cos(t * 0.8) * 0.6
	local down = -Vector3.yAxis * slack * 1.33
	-- where the curve's two middle points are pulled to
	local out0 = way * third + down + first * wave
	local out1 = -way * third + down - first * wave
	rope.hand.WorldCFrame = aimed(hand, out0.Unit)
	rope.knot.WorldCFrame = aimed(knot, -out1.Unit)
	for _, cord in rope.cords do
		cord.CurveSize0, cord.CurveSize1 = out0.Magnitude, out1.Magnitude
	end
end

local function remove(rope: Rope)
	if ropes[rope.id] == rope then
		ropes[rope.id] = nil
	end
	if rope.reel then
		Audio.fade(rope.reel, 0.1)
		rope.reel = nil
	end
	rope.holder:Destroy()
end

-- Shows `id`'s (a Bodies id) throw. What they had out before goes at once.
function GrappleLooksController.launch(_self, id: number, shot: Rules.Shot)
	if ropes[id] then
		remove(ropes[id])
	end
	local hand = handOf(id)
	if ReplayLog.active or not hand then
		return
	end
	local holder = holderPart("Grapple")
	local handAt, knot, nose = point(holder), point(holder), point(holder)
	local claws: { Claw } = {}
	for n = 1, CLAWS do
		local root, tip = point(holder), point(holder)
		local thick, edge = beam(root, tip, STEEL, 0.17, 0.04, 0), beam(root, tip, EDGE, 0.05, 0.02, 0.4)
		thick.Segments, edge.Segments = 8, 8
		edge.ZOffset = 0.03
		table.insert(claws, { root = root, tip = tip, beam = thick, edge = edge, angle = n * math.pi * 2 / CLAWS })
	end
	local cord, strand = beam(handAt, knot, CORD, 0.11, 0.11, 0), beam(handAt, knot, STRAND, 0.045, 0.045, 0.35)
	cord.Segments, strand.Segments = 24, 24
	strand.ZOffset = 0.02
	local shaft, shine = beam(knot, nose, STEEL, 0.2, 0.13, 0), beam(knot, nose, EDGE, 0.07, 0.05, 0.4)
	shine.ZOffset = 0.03
	local distance = (shot.at - shot.from).Magnitude
	local facing = if distance > 0.1 then (shot.at - shot.from).Unit else -Vector3.zAxis
	local rope: Rope = {
		id = id,
		shot = shot,
		holder = holder,
		born = os.clock(),
		lands = Rules.flight(distance),
		distance = distance,
		from = nil,
		hand = handAt,
		knot = knot,
		nose = nose,
		claws = claws,
		cords = { cord, strand },
		shaft = { shaft, shine },
		at = CFrame.lookAlong(hand, facing),
		landed = nil,
		thrown = false,
		back = nil,
		backFrom = CFrame.identity,
		backTime = 0,
		reel = nil,
	}
	ropes[id] = rope
	poseHook(rope, 1, 0)
	poseRope(rope, hand, 0, 0)
end

-- It ends, whatever it was doing: the hook lets go and comes back.
function GrappleLooksController.release(_self, id: number)
	local rope = ropes[id]
	if not rope or rope.back then
		return
	end
	rope.back, rope.backFrom = os.clock(), rope.at
	local hand = handOf(id)
	local length = if hand then (rope.at.Position - hand).Magnitude else 0
	rope.backTime = math.clamp(length / BACK_SPEED, 0.12, BACK_MOST)
	if rope.reel then
		Audio.fade(rope.reel, 0.12)
		rope.reel = nil
	end
	if rope.landed and hand then
		Audio.play("GrappleOff", rope.at.Position)
	end
end

local function throw(rope: Rope, hand: Vector3)
	rope.thrown, rope.from = true, hand
	local way = (rope.shot.at - hand).Unit
	burst(hand + way * 0.4, way, 7, 0.45, 16, EDGE, 0.7, 0.05, 0.16, 0, 0.8)
	Audio.play("GrappleFire", hand)
end

local function land(rope: Rope)
	rope.landed = os.clock()
	local shot = rope.shot
	local normal = shot.normal
	if not normal then
		return -- at the end of its reach, in the air
	end
	if not shot.holds then
		burst(shot.at, normal, 6, 0.8, 14, SPARK, 0.5, 0.05, 0.22, 60, 1)
		Audio.play("GrappleHit", shot.at, { Volume = 0.5, Speed = 1.4 })
		return
	end
	burst(shot.at, normal, 12, 0.85, 22, SPARK, 0.8, 0.06, 0.28, 60, 1)
	burst(shot.at, normal, 9, 0.7, 9, DUST, 0.45, 0.16, 0.5, 45, 0)
	-- a star flat on the surface
	local side = aimed(Vector3.zero, normal).UpVector
	for n = 1, 8 do
		local out = CFrame.fromAxisAngle(normal, n * math.pi / 4) * side
		splinter(shot.at + normal * 0.08, out * 13, EDGE, 0.9, 0.08, 0.2, 0, 0.7)
	end
	Audio.play("GrappleHit", shot.at)
	if rope.id ~= player.UserId then
		CharacterPose.whip(Bodies.of(rope.id), shot.at)
	end
end

local owed = 0 -- streaks still to be made
local function rush(rope: Rope, since: number, dt: number)
	local body = player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local speed = velocity.Magnitude
	if speed < STREAK_FROM then
		return
	end
	local way = velocity.Unit
	local first = math.exp(-since * 4)
	owed = math.min(owed + dt * (STREAKS + (STREAKS_FIRST - STREAKS) * first) * math.min(speed / Config.Pull, 1), 6)
	local across = aimed(Vector3.zero, way)
	local eye = workspace.CurrentCamera.CFrame.Position
	while owed >= 1 do
		owed -= 1
		local angle = rng:NextNumber(0, math.pi * 2)
		local out = across.UpVector * math.cos(angle) + across.ZVector * math.sin(angle)
		local at = eye + way * rng:NextNumber(7, 20) + out * rng:NextNumber(2.6, 6)
		splinter(at, way * -2, EDGE, rng:NextNumber(3, 6) * (0.6 + first), 0.035, 0.24, 0, 0.8, 0.45)
	end
end

local function updateRope(rope: Rope, dt: number)
	local now = os.clock()
	local age = now - rope.born
	local hand = handOf(rope.id)
	if not hand or age > rope.lands + Rules.longest(rope.distance) + EXTRA then
		remove(rope) -- they are gone, or we never heard it end
		return
	end
	local shot = rope.shot
	local back = rope.back
	if back then
		local u = (now - back) / rope.backTime
		if u >= 1 then
			remove(rope)
			return
		end
		-- a tug, then in, faster and faster
		local pulled = u * u * (3 - 2 * u)
		local at = rope.backFrom.Position:Lerp(hand, pulled)
		rope.at = rope.backFrom.Rotation + at
		poseHook(rope, math.min(u * 3, 1), math.clamp((1 - u) * 4, 0, 1))
		poseRope(rope, hand, 0, math.min((at - hand).Magnitude * 0.05, 1.1) * math.sin(u * math.pi))
		return
	end
	if age < Config.Windup then
		rope.at = rope.at.Rotation + hand -- still in the hand
		poseHook(rope, 1, 0)
		poseRope(rope, hand, 0, 0)
		return
	end
	if not rope.thrown then
		throw(rope, hand)
	end
	if age < rope.lands then
		local from = rope.from :: Vector3
		local at = Rules.hookAt(from, shot.at, rope.distance, age)
		local ahead = Rules.hookAt(from, shot.at, rope.distance, age + 0.02)
		local way = if (ahead - at).Magnitude > 0.01 then (ahead - at).Unit else rope.at.LookVector
		rope.at = CFrame.lookAlong(at, way) * CFrame.Angles(0, 0, age * SPIN)
		local u = (age - Config.Windup) / math.max(rope.lands - Config.Windup, 0.01)
		poseHook(rope, 1 - 0.35 * u, math.min((age - Config.Windup) / 0.05, 1))
		-- loose behind it, less so as it is paid out
		local length = (at - hand).Magnitude
		poseRope(rope, hand, length * 0.05, math.min(length * 0.06, 1.6) * (1 - u * 0.6))
		return
	end
	if not rope.landed then
		land(rope)
	end
	local since = now - (rope.landed :: number)
	if not shot.holds then
		-- a miss: it hangs there for a moment and comes back, whether or not we are told
		rope.at = rope.at.Rotation + (shot.at - Vector3.yAxis * since * 6)
		poseHook(rope, 0.65, 1)
		poseRope(rope, hand, rope.distance * 0.03, 0.4)
		if since > 0.06 then
			GrappleLooksController:release(rope.id)
		end
		return
	end
	if since > 0.05 and not rope.reel then
		rope.reel = Audio.play("GrappleLoop", rope.hand, { Loop = true })
	end
	-- it has bitten: claws snapped open, shaft turning to the pull
	local normal = shot.normal :: Vector3
	local toHand = hand - shot.at
	local pull = if toHand.Magnitude > 0.5 then toHand.Unit else normal
	local lean = (normal * 0.6 + pull).Unit
	local kick = math.exp(-since * 16) * math.cos(since * 70) * 0.12
	rope.at = CFrame.lookAlong(shot.at + lean * (0.05 + math.abs(kick)), -lean) * CFrame.Angles(0, 0, rope.lands * SPIN)
	poseHook(rope, 0.65 * math.exp(-since * 30), 1)
	if rope.id == player.UserId then
		rush(rope, since, dt)
	end
	-- slack cracks out of it like a whip, and it hums tight
	local length = toHand.Magnitude
	poseRope(rope, hand, length * 0.05 * math.exp(-since * 14), math.min(length * 0.06, 2) * math.exp(-since * 9) * math.cos(since * 30) + 0.02)
end

local function update(dt: number)
	for _, rope in table.clone(ropes) do
		if ReplayLog.active then
			remove(rope) -- a kill cam: the world is put back as it was
		else
			updateRope(rope, dt)
		end
	end
	updateSplinters(dt)
end

function GrappleLooksController.init(_self)
	folder = Instance.new("Folder")
	folder.Name = "Grapples"
	folder.Parent = workspace
end

function GrappleLooksController.start(_self)
	-- after the cameras and our own arm (GrappleArmController), which the rope starts from
	RunService:BindToRenderStep("GrappleLooks", Enum.RenderPriority.Camera.Value + 47, update)
end

return GrappleLooksController
