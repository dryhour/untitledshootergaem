-- How our own hands use the gadgets: the pin pulled out of a grenade, its throw, a drone set down on the floor, the C4
-- tossed and its detonator pressed. Only numbers, at every moment: GrenadeController and AbilityController draw them.
local HandPose = require(script.Parent:WaitForChild("HandPose"))

local GadgetPose = {}

-- What is held is at `at`, in camera space; the hands are on it, in its space (nil: that hand isn't there). `gone`: it
-- has left the hand, which goes on without it.
export type Frame = {
	at: CFrame,
	right: CFrame,
	left: CFrame?,
	rightFingers: HandPose.Pose,
	leftFingers: HandPose.Pose?,
	pin: CFrame?, -- a grenade's pin once it is out, from where it was
	gone: boolean?,
	middle: number?, -- how far it is brought to the middle, 0 to 1, from where the player likes things held (ViewmodelSettings)
}
type Path = { { any } } -- { seconds, CFrame }, in order

local V = Vector3.new
local function at(x: number, y: number, z: number, pitch: number?, yaw: number?, roll: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(pitch or 0), math.rad(yaw or 0), math.rad(roll or 0))
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Where a path is at that moment, easing into and out of each place.
local function along(path: Path, time: number): CFrame
	if time <= path[1][1] then
		return path[1][2]
	end
	for index = 2, #path do
		local from, to = path[index - 1], path[index]
		if time < to[1] then
			return from[2]:Lerp(to[2], smooth((time - from[1]) / (to[1] - from[1])))
		end
	end
	return path[#path][2]
end

-- A hand on what it holds (as ViewmodelController.gripPose): `wrist` and `thumb` are the ways those point.
local function grip(position: Vector3, wrist: Vector3, thumb: Vector3): CFrame
	local up = wrist.Unit
	local back = -(thumb - up * thumb:Dot(up)).Unit
	return CFrame.fromMatrix(position, up:Cross(back), up, back)
end

local OPEN = HandPose.Poses.Open

---------------------------------------------------------------------
-- Grenades, flashbangs and smokes: all three have the same pin and lever on top
---------------------------------------------------------------------
GadgetPose.PinOut = 0.12 -- seconds from pressing the button to the pin coming out (GrenadeController plays its sound)
GadgetPose.Ready = 0.28 -- and to when it can be thrown: let go of any sooner, it waits for this
GadgetPose.Release = 0.07 -- seconds into the throw it leaves the hand
GadgetPose.ThrowTime = 0.36 -- and until the arm is out of sight again
GadgetPose.GrenadeScale = 0.6 -- how big one is drawn

local GRENADE_AT = at(0.36, -0.64, -1.8, 10, -20, 6)
local GRENADE_RIGHT = grip(V(0.2, -0.08, 0.03), V(0.55, -0.55, 0.65), V(-0.3, 1, 0.3)) -- about where the right hand is on one
-- How it holds each: worked out on their real shapes, as the guns' are (Shared/HandGrips), for one drawn GrenadeScale and arms
-- as ViewmodelController's ITEM_ARMS. The fingers go round the far side with their tips on the near one, the thumb lies
-- across the front and the lever is under the palm.
local HOLDS = {
	Grenade = {
		at = GRENADE_RIGHT * HandPose.place({ 0.013, -0.058, 0.175, -17.5, -12.6, -3.6 }),
		fingers = HandPose.pose({ 23, 27, 29, 4 }, { 37, 34, 33, 8 }, { 56, 12, 18, 9 }, { 75, 36, 36, -9 }, { -19, 6, 29, 21 }),
	},
	Flash = {
		at = GRENADE_RIGHT * HandPose.place({ -0.019, -0.027, 0.191, -22.3, -17.9, -0.2 }),
		fingers = HandPose.pose({ 51, 20, 29, 1 }, { 54, 34, 34, -1 }, { 61, 14, 24, 7 }, { 80, 50, 36, -4 }, { 1, 17, 35, 42 }),
	},
	Smoke = {
		at = GRENADE_RIGHT * HandPose.place({ -0.004, -0.022, 0.212, -14.2, -21.3, 0 }),
		fingers = HandPose.pose({ 26, 20, 28, -1 }, { 40, 31, 33, 1 }, { 51, 12, 22, 9 }, { 80, 38, 28, 1 }, { 1, 7, 25, 42 }),
	},
} :: { [string]: { at: CFrame, fingers: HandPose.Pose } }

-- The left index finger through the ring of the pin: the ring faces (1, -1, 0), and the finger goes through it bent as
-- in HOOK, that far from where the hand holds things.
local HOOK = HandPose.pose({ 30, 60, 40 }, { 50, 70, 45, -1 }, { 58, 76, 48, -2 }, { 62, 80, 50, -4 }, { 6, 24, 24 })
local NEAR = HandPose.pose({ 20, 38, 24 }, { 36, 50, 32, -1 }, { 44, 58, 36, -2 }, { 50, 62, 38, -4 }, { 0, 14, 16 })
local FINGER, FINGER_SLANT = V(0.155, -0.21, -0.129), math.atan2(0.47, 0.88)
local RINGS = { Grenade = V(-0.2205, 0.405, 0), Flash = V(-0.185, 0.4, 0), Smoke = V(-0.2115, 0.4, 0) } -- the middle of it, on the model
local hooks: { [string]: CFrame } = {}
for kind, ring in RINGS do
	local through = V(1, -1, 0).Unit
	local thumb = V(1, 1, 0).Unit * math.cos(math.rad(60)) + V(0, 0, math.sin(math.rad(60)))
	local over = -thumb:Cross(through)
	local c, s = math.cos(FINGER_SLANT), math.sin(FINGER_SLANT)
	local turn = CFrame.fromMatrix(Vector3.zero, through * c - over * s, through * s + over * c, -thumb)
	hooks[kind] = turn + (ring * GadgetPose.GrenadeScale - turn * FINGER)
end

local LEFT_NEAR = at(-0.16, -0.1, 0.12) -- the left hand waiting beside it, from having the ring
local LEFT_PULL: Path = {
	{ 0.09, CFrame.identity },
	{ GadgetPose.PinOut, at(-0.05, -0.02, 0.02) },
	{ 0.24, at(-0.62, -0.16, 0.28, 0, 25, 20) },
	{ 0.42, at(-1.1, -1.3, 0.5, 0, 35, 30) }, -- and away with it
}

local WOUND, LOB_WOUND = at(0.46, -0.24, -1.45, 38, -10, -16), at(0.4, -0.76, -1.45, -30, -8, 4)
local function windPath(wound: CFrame): Path
	return {
		{ 0, GRENADE_AT },
		{ 0.09, at(0.3, -0.52, -1.68, 14, -26, 8) }, -- brought up to the other hand
		{ GadgetPose.PinOut, at(0.29, -0.53, -1.68, 14, -26, 9) },
		{ 0.18, at(0.4, -0.54, -1.7, 14, -20, 2) }, -- it gives as the pin comes out
		{ 0.4, wound },
	}
end
local WIND, LOB_WIND = windPath(WOUND), windPath(LOB_WOUND)
local THROW: Path = {
	{ GadgetPose.Release, at(0.2, 0, -2.05, -30, 4, 6) },
	{ 0.17, at(-0.12, -0.5, -2, -70, 14, 16) },
	{ GadgetPose.ThrowTime, at(-0.3, -1.9, -1.3, -95, 20, 20) },
}
local LOB: Path = {
	{ GadgetPose.Release, at(0.34, -0.42, -2, 30, -4, 4) },
	{ 0.17, at(0.32, -0.12, -1.95, 62, -4, 4) },
	{ GadgetPose.ThrowTime, at(0.6, -1.9, -1.3, 40, -4, 4) },
}

-- `kind`: "Grenade", "Flash" or "Smoke". `ready`: seconds since the button went down, nil before that; `lob`: it was the
-- right one. `thrown`: seconds into the throw, nil until then.
function GadgetPose.grenade(kind: string, ready: number?, lob: boolean?, thrown: number?): Frame
	local hook = hooks[kind] or hooks.Grenade
	local hold = HOLDS[kind] or HOLDS.Grenade
	if not ready then
		return { at = GRENADE_AT, right = hold.at, left = LEFT_NEAR * hook, rightFingers = hold.fingers, leftFingers = NEAR }
	end
	local held = along(if lob then LOB_WIND else WIND, ready)
	-- the left hand goes by where the grenade was, not back with it
	local place = along(if ready < 0.18 then WIND else { { 0, WIND[4][2] } }, ready)
	local left = if ready < 0.09
		then LEFT_NEAR:Lerp(CFrame.identity, smooth(ready / 0.09)) * hook
		else along(LEFT_PULL, ready) * hook
	local frame: Frame = {
		at = held,
		right = hold.at,
		left = held:ToObjectSpace(place * left),
		rightFingers = hold.fingers,
		leftFingers = HandPose.lerp(NEAR, HOOK, smooth(ready / 0.09)),
	}
	if ready >= 0.09 then
		frame.pin = (frame.left :: CFrame) * hook:Inverse() -- it goes with the finger
	end
	if thrown then
		local path = if lob then LOB else THROW
		if thrown < GadgetPose.Release then
			local x = thrown / GadgetPose.Release
			frame.at = held:Lerp(path[1][2], x * x) -- faster and faster
		else
			frame.at = along(path, thrown)
			frame.gone = true
			frame.rightFingers = HandPose.lerp(hold.fingers, OPEN, (thrown - GadgetPose.Release) / 0.07)
		end
		frame.left = frame.at:ToObjectSpace(place * left)
		frame.pin = if ready >= 0.09 then (frame.left :: CFrame) * hook:Inverse() else nil
	end
	return frame
end

-- The lever springing off as it leaves the hand: how it has moved since (seconds), from where it was, in camera space.
function GadgetPose.lever(since: number): CFrame
	return CFrame.new(1.3 * since, 2.4 * since - 7 * since * since, 0.6 * since) * CFrame.Angles(0, 0, -16 * since)
end

---------------------------------------------------------------------
-- The drone, set down on the floor
---------------------------------------------------------------------
GadgetPose.SetDown = 0.46 -- seconds until it is on the floor
GadgetPose.DroneScale = 0.6
GadgetPose.DipBack = 0.25 -- seconds for the view to come back up, if it still has to

local DRONE_AT = at(0.2, -0.82, -1.95, 14, 3, -3)
local DRONE_RIGHT = grip(V(0.4, -0.1, 0.12), V(0.45, -0.5, 0.75), V(-0.15, 1, 0.35))
local DRONE_LEFT = grip(V(-0.4, -0.1, 0.12), V(-0.45, -0.5, 0.75), V(0.15, 1, 0.35))
local DRONE_GRIP = HandPose.pose({ 38, 50, 30, 2 }, { 42, 54, 32 }, { 46, 56, 34 }, { 48, 58, 34, -2 }, { 4, 14, 14 })
local SET_DOWN: Path = {
	{ 0, DRONE_AT },
	{ 0.12, at(0.12, -0.7, -1.85, 4, 1, -1) }, -- held out
	{ GadgetPose.SetDown - 0.06, at(0, -0.78, -2.1, 21, 0, 0) }, -- (the view is tipped down by now: level with the floor)
	{ GadgetPose.SetDown, at(0, -0.83, -2.1, 24, 0, 0) },
}
local LET_GO: Path = { { 0, CFrame.identity }, { 0.12, at(0.2, 0.06, 0.04) }, { 0.3, at(0.35, -0.7, 0.9) } } -- the right hand's; the left mirrors it

-- `placing`: seconds since it was sent on its way down, nil before that.
function GadgetPose.drone(placing: number?): Frame
	local frame: Frame = { at = DRONE_AT, right = DRONE_RIGHT, left = DRONE_LEFT, rightFingers = DRONE_GRIP, leftFingers = DRONE_GRIP }
	if placing then
		frame.at = along(SET_DOWN, placing)
		frame.middle = smooth(placing / 0.25)
		local since = placing - GadgetPose.SetDown
		if since > 0 then
			local off = along(LET_GO, since)
			frame.right = off * DRONE_RIGHT
			frame.left = CFrame.new(off.Position * V(-1, 1, 1)) * DRONE_LEFT
			frame.rightFingers = HandPose.lerp(DRONE_GRIP, OPEN, since / 0.1)
			frame.leftFingers = frame.rightFingers
		end
	end
	return frame
end

-- We bend down with it: how far, 0 to 1. All the way is DipDown studs lower and DipAhead
-- further forward (over our own chest and knees), looking at least DipPitch degrees down.
GadgetPose.DipDown = 1.5
GadgetPose.DipAhead = 0.9
GadgetPose.DipPitch = 24
function GadgetPose.dip(placing: number): number
	return smooth((placing - 0.04) / (GadgetPose.SetDown - 0.08))
end

---------------------------------------------------------------------
-- The bear trap, put on the floor and its springs pressed down until it is open; and pulled off a leg
---------------------------------------------------------------------
GadgetPose.TrapDown = 0.9 -- seconds until it is on the floor, with the button held
GadgetPose.TrapHinge = 0.173 -- studs over the floor its jaws turn at (its pivot)
GadgetPose.TrapScale, GadgetPose.PryScale = 0.38, 0.45

local TRAP_AT = at(0.12, -0.72, -2.05, 18, 0, 0)
local TRAP_RIGHT = grip(V(0.68, -0.1, 0.06), V(0.45, -0.35, 0.8), V(-0.3, 1, 0.25)) -- by its ends, held up
local TRAP_LEFT = grip(V(-0.68, -0.1, 0.06), V(-0.45, -0.35, 0.8), V(0.3, 1, 0.25))
local PUSH_RIGHT = grip(V(0.62, -0.08, 0.04), V(0.45, 0.75, 0.5), V(-1, 0.25, -0.2)) -- the palms on its springs, from above
local PUSH_LEFT = grip(V(-0.62, -0.08, 0.04), V(-0.45, 0.75, 0.5), V(1, 0.25, -0.2))
local TRAP_GRIP = HandPose.pose({ 36, 48, 30, 2 }, { 40, 52, 32 }, { 44, 54, 34 }, { 46, 56, 34, -2 }, { 4, 14, 14 })
local PUSH_GRIP = HandPose.pose({ 14, 22, 14, 3 }, { 16, 24, 14 }, { 18, 26, 16 }, { 22, 28, 18, -3 }, { 0, 10, 8 })

-- Something on the floor at `seen` (in camera space), as near as things in our hands are drawn: `scale` times its size, and
-- just where it is on screen, though the world and the hands are drawn with different fields of view.
function GadgetPose.near(seen: CFrame, scale: number, world: number, hands: number): CFrame
	local deeper = math.tan(math.rad(world) / 2) / math.tan(math.rad(hands) / 2)
	return seen.Rotation + seen.Position * V(scale, scale, scale * deeper)
end

-- `placing`: seconds since the button went down, nil before that. `floor`: where it goes, in camera space (near).
-- `opening`: seconds it has been there in the world, from when ours isn't seen any more; `open`: how long that takes.
function GadgetPose.trap(placing: number?, floor: CFrame?, opening: number?, open: number?): Frame
	local frame: Frame = { at = TRAP_AT, right = TRAP_RIGHT, left = TRAP_LEFT, rightFingers = TRAP_GRIP, leftFingers = TRAP_GRIP }
	if not placing then
		return frame
	end
	local down = smooth(placing / GadgetPose.TrapDown)
	frame.at = TRAP_AT:Lerp(floor or at(0, -0.9, -2, 40, 0, 0), down)
	frame.middle = down
	local over = smooth((placing - GadgetPose.TrapDown * 0.6) / 0.25)
	local press, away = 0, 0
	if opening and open then
		frame.gone = true
		press = smooth(opening / 0.2) * (0.05 + 0.012 * math.sin(opening * 38))
		away = smooth((opening - (open - 0.28)) / 0.28)
	end
	local move = CFrame.new(0, 0.55 * away - press, 0.9 * away)
	frame.right = CFrame.new(0.25 * away, 0, 0) * move * TRAP_RIGHT:Lerp(PUSH_RIGHT, over)
	frame.left = CFrame.new(-0.25 * away, 0, 0) * move * TRAP_LEFT:Lerp(PUSH_LEFT, over)
	frame.rightFingers = HandPose.lerp(TRAP_GRIP, if away > 0 then OPEN else PUSH_GRIP, if away > 0 then away else over)
	frame.leftFingers = frame.rightFingers
	return frame
end

-- The hands on the tops of its jaws, each lying `angle` over, one to each side: `at` is the trap, whose jaws open along its Z.
local JAW_TOP = 0.95 * 0.45 -- studs from the hinge, as big as it is drawn (PryScale)
function GadgetPose.pry(angle: number): Frame
	local side, height = math.sin(angle) * JAW_TOP + 0.05, math.cos(angle) * JAW_TOP
	return {
		at = at(0, -0.9, -1.6, 50, 0, 0),
		right = grip(V(0.02, height, -side), V(0.5, 0.75, -0.45), V(0, 0.4, 0.9)),
		left = grip(V(0.02, height, side), V(0.5, 0.75, 0.45), V(0, 0.4, -0.9)),
		rightFingers = TRAP_GRIP,
		leftFingers = TRAP_GRIP,
		middle = 1,
	}
end

---------------------------------------------------------------------
-- The C4, tossed off both palms, and its detonator
---------------------------------------------------------------------
GadgetPose.TossRelease = 0.24 -- seconds until it leaves the hands
GadgetPose.TossTime = 0.5 -- and until they are out of sight: the detonator comes up after
GadgetPose.PressTime = 0.3 -- pressing the detonator, and lowering it
GadgetPose.C4Scale, GadgetPose.DetonatorScale = 0.65, 0.9

local ACROSS = CFrame.Angles(0, math.pi / 2, 0) -- turned so its receiver reads the right way up
local C4_RIGHT = grip(V(0.4, -0.16, 0.12), V(0.55, -0.4, 0.75), V(-0.35, 0.9, 0.35))
local C4_LEFT = grip(V(-0.4, -0.16, 0.12), V(-0.55, -0.4, 0.75), V(0.35, 0.9, 0.35))
local C4_GRIP = HandPose.pose({ 24, 34, 22, 3 }, { 28, 38, 24 }, { 32, 42, 26, -1 }, { 36, 44, 28, -3 }, { 0, 12, 12 })
local TOSS: Path = {
	{ 0, at(0.35, -0.72, -1.9, 26, 3, -3) },
	{ 0.13, at(0.32, -1.02, -1.6, 2, 3, -3) }, -- down and back
	{ GadgetPose.TossRelease, at(0.26, -0.42, -2.1, 48, 2, -2) },
	{ 0.31, at(0.25, -0.26, -2.12, 60, 2, -2) },
	{ GadgetPose.TossTime, at(0.3, -2, -1.6, 30, 2, -2) },
}

-- `tossing`: seconds since the button went down, nil before that.
function GadgetPose.c4(tossing: number?): Frame
	local frame: Frame = {
		at = along(TOSS, tossing or 0) * ACROSS,
		right = ACROSS:Inverse() * C4_RIGHT,
		left = ACROSS:Inverse() * C4_LEFT,
		rightFingers = C4_GRIP,
		leftFingers = C4_GRIP,
	}
	if tossing and tossing >= GadgetPose.TossRelease then
		frame.gone = true
		frame.rightFingers = HandPose.lerp(C4_GRIP, OPEN, (tossing - GadgetPose.TossRelease) / 0.08)
		frame.leftFingers = frame.rightFingers
	end
	return frame
end

local FACING = CFrame.Angles(0, math.pi, 0) -- its lights face us, the button on top
-- its side in the palm, the fingers round the grooves on its far side and the thumb up over the button (measured on it)
local DETONATOR_RIGHT = grip(V(-0.165, -0.06, -0.03), V(0, -0.139, -0.99), V(0, 0.99, -0.139))
local DETONATOR_GRIP = HandPose.pose({ 30, 52, 30 }, { 42, 49, 31 }, { 37, 51, 31 }, { 22, 56, 36 }, { -30, 27, 12, 1 })
local PRESSED = HandPose.thumb(DETONATOR_GRIP, { 9, 10, 10, -1 }, 1)
local PRESS: Path = {
	{ 0, at(0.42, -0.5, -1.55, 16, 14, 6) },
	{ 0.06, at(0.41, -0.53, -1.5, 9, 14, 6) }, -- the thumb pushes it back
	{ 0.14, at(0.42, -0.5, -1.55, 16, 14, 6) },
	{ GadgetPose.PressTime, at(0.5, -1.9, -1.3, -10, 14, 6) },
}

-- `pressing`: seconds since the button went down, nil before that. `lowered`: it goes away after.
function GadgetPose.detonator(pressing: number?, lowered: boolean?): Frame
	local time = pressing or 0
	local down = if pressing then math.min(smooth(time / 0.05), smooth((0.16 - time) / 0.06)) else 0
	return {
		at = along(PRESS, if lowered then time else math.min(time, 0.14)) * FACING,
		right = DETONATOR_RIGHT,
		left = nil,
		rightFingers = HandPose.lerp(DETONATOR_GRIP, PRESSED, down),
		leftFingers = nil,
	}
end

return GadgetPose
