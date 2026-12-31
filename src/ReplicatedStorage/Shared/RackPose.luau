-- Drawing a gun: the left hand pulls its slide, bolt or charging handle back and lets it go, and only then can it
-- fire. Used for our own first-person arms (ViewmodelController) and for how everyone else sees it (CharacterPose).
-- Where the hand goes is the Rack attachment GunBuilder puts on the gun (GunModels says where); one without has
-- nothing to pull: it is only turned over for a look, and takes as long. Only rifles are worked like this (RackByHand in GunConfig); the
-- others are raised: they come straight up from below, muzzle first, and bounce, held as they always are. How long is RackTime in GunConfig. On a lever gun the right hand swings the
-- lever down and back up instead, and the attachment is what the lever turns about. A bolt on the right side (Right) is the
-- right hand's too: the gun comes up with that on it, and the left one holds the gun.
local HandPose = require(script.Parent:WaitForChild("HandPose"))

local RackPose = {}

export type Poses = { [string]: CFrame }

-- In fractions of the time it takes:
local GRAB, BACK, LET_GO, SHUT = 0.4, 0.58, 0.64, 0.68
-- One that is raised comes up past where it is held, by then drops back a little under that, and by then is still:
local RAISED, DROPPED, STILL = 0.3, 0.6, 1
local BOUNCE = 0.25 -- how far under, of how far past
RackPose.Pull = GRAB -- when it starts going back
local TILT_IN, TILT_FROM, TILT_OUT = 0.28, 0.62, 0.82 -- in between, the gun is turned toward the hand
local LEVER_DOWN, LEVER_HELD, LEVER_UP = 0.58, 0.62, 0.8 -- a lever: all the way down, and shut again
local LEVER_TURN = math.rad(52) -- how far it swings
-- A bolt on the right: when it starts back, is there, starts forward and is shut again; and then the gun is level again
local BOLT_FROM, BOLT_BACK, BOLT_HELD, BOLT_SHUT, BOLT_LEVEL = 0.36, 0.54, 0.6, 0.76, 0.97
local KEYS = {
	{ 0, "start" },
	{ 0.32, "grab" },
	{ GRAB, "grab" },
	{ BACK, "back" },
	{ LET_GO, "back" },
	{ 0.73, "off" },
	{ 1, "grip" },
}

-- The left hand on each kind of handle, in the space of the gun's body: the ways its wrist and thumb point, and
-- where its palm is from the handle (studs).
RackPose.Hands = {
	Slide = { Wrist = Vector3.new(-0.85, 0.05, 0.5), Thumb = Vector3.zAxis, At = Vector3.new(0, 0.05, 0) }, -- over the top
	Top = { Wrist = Vector3.new(-0.85, 0.05, 0.5), Thumb = Vector3.zAxis, At = Vector3.new(0, 0.04, 0) },
	Rear = { Wrist = Vector3.new(-0.7, -0.15, 0.7), Thumb = Vector3.new(0.7, 0, 0.7), At = Vector3.new(-0.04, 0.05, 0.02) }, -- from behind, palm down
	Left = { Wrist = Vector3.new(-0.5, -0.4, 0.8), Thumb = Vector3.yAxis, At = Vector3.new(-0.02, 0, 0) },
	Right = { Wrist = Vector3.new(0.06, -0.29, 1), Thumb = Vector3.new(0.59, 1, -0.3), At = Vector3.new(0.14, -0.12, 0.1) }, -- the right hand, as it is on the grip
} :: { [string]: { Wrist: Vector3, Thumb: Vector3, At: Vector3 } }

-- And how its fingers take hold (HandPose.Poses): over a slide, or hooked behind a handle.
local HOLDS = { Slide = "Slide", Top = "Slide" }
local FINGERS: HandPose.Keys = {
	{ 0, "Relaxed" },
	{ 0.24, "Open" },
	{ GRAB - 0.03, "hold" },
	{ LET_GO, "hold" },
	{ 0.69, "Splayed" }, -- it springs out of them
	{ 0.8, "Open" },
	{ 1, "grip", true },
}

local function turn(x: number, y: number, z: number, pitch: number, yaw: number, roll: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end
-- How the gun is turned meanwhile, so that its handle can be seen and reached.
RackPose.Turns = {
	Slide = turn(-0.12, 0.08, 0.05, 12, 14, -8),
	Top = turn(-0.1, 0.02, 0.05, 6, 12, -8),
	Rear = turn(-0.12, 0.02, 0, 8, 12, -14),
	Left = turn(-0.12, 0.04, 0, 8, 10, -22),
	Right = CFrame.new(0.05, -0.05, 0.1) * CFrame.fromEulerAnglesYXZ(math.rad(20), math.rad(16), math.rad(-5)), -- its muzzle up, the bolt close to us
	Lever = turn(-0.1, 0.14, 0, 16, 10, -24),
	None = turn(-0.14, 0.12, 0.05, 24, 26, -38), -- nothing to pull
	Raised = turn(0, 0.07, 0, 15, 0, 0), -- only up: to the side it would look like loading it
} :: { [string]: CFrame }

-- Where our shoulders go while the right hand is on the bolt, in camera space (ViewmodelController): that
-- elbow is out to the side, clear of the stock.
RackPose.BoltArms = { Right = Vector3.new(1.91, -0.55, 0.35), Left = Vector3.new(-1.3, -1.15, -0.05) }

local BOLT_FINGERS: HandPose.Keys = { { 0, "Handle" }, { BOLT_SHUT, "Handle" }, { 0.86, "Open" }, { 1, "grip", true } }

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- How far through being drawn a gun in someone's hands is (0 to 1), or nil when it is ready. GunService sets DrawnAt.
function RackPose.progress(tool: Instance?): number?
	local takes = tool and tool:GetAttribute("RackTime") :: number?
	local since = tool and tool:GetAttribute("DrawnAt") :: number?
	if not takes or not since then
		return nil
	end
	local progress = (workspace:GetServerTimeNow() - since) / takes
	return if progress < 1 then math.max(progress, 0) else nil
end

-- Whether a gun (the tool, or the copy of it in a hand) is worked by hand as it is drawn. GunBuilder sets RackByHand.
function RackPose.byHand(tool: Instance?): boolean
	return tool ~= nil and tool:GetAttribute("RackByHand") ~= false
end

-- The hand's poses, from its grip on the gun, the gun's Rack attachment (if it has one) and the right hand's grip. `raised`: it
-- isn't worked by hand, whatever it has.
function RackPose.poses(leftGrip: CFrame, rack: Attachment?, rightGrip: CFrame, raised: boolean?): Poses
	if raised then
		return { start = leftGrip, grab = leftGrip, back = leftGrip, off = leftGrip, grip = leftGrip, raised = leftGrip }
	end
	local side = rack and rack:GetAttribute("Side")
	if not rack or side == "Lever" or side == "Right" then -- the left hand holds the gun meanwhile
		local poses: Poses = { start = leftGrip, grab = leftGrip, back = leftGrip, off = leftGrip, grip = leftGrip, right = rightGrip }
		if rack and side == "Right" then
			poses.bolt = rack.CFrame
			poses.boltBack = rack.CFrame + Vector3.new(0, 0, (rack:GetAttribute("Travel") or 0) :: number)
		elseif rack then
			poses.lever = rack.CFrame
		end
		return poses
	end
	local grab = rack.CFrame
	local back = grab + Vector3.new(0, 0, (rack:GetAttribute("Travel") or 0) :: number)
	return {
		start = grab + Vector3.new(-0.45, -0.9, 0.35),
		grab = grab,
		back = back,
		off = back + grab.YVector * 0.12 + Vector3.new(0, 0, 0.08), -- a little further, out of its way
		grip = leftGrip,
	}
end

-- How the gun is turned meanwhile (Turns).
function RackPose.turned(rack: Attachment?, raised: boolean?): CFrame
	return RackPose.Turns[if raised then "Raised" else if rack then rack:GetAttribute("Side") :: string else "None"]
end

-- Where the hand is by then.
function RackPose.hand(poses: Poses, progress: number): CFrame
	for i = 2, #KEYS do
		local key = KEYS[i]
		if progress <= key[1] then
			local previous = KEYS[i - 1]
			return poses[previous[2]]:Lerp(poses[key[2]], smooth((progress - previous[1]) / (key[1] - previous[1])))
		end
	end
	return poses.grip
end

-- How its fingers are by then, for one that holds the gun as `grip`.
function RackPose.fingers(rack: Attachment?, grip: HandPose.Pose, progress: number, raised: boolean?): HandPose.Pose
	local side = rack and rack:GetAttribute("Side") :: string?
	if raised or not side or side == "Lever" or side == "Right" then
		return grip -- it stays on the gun
	end
	return HandPose.along(FINGERS, { grip = grip, hold = HandPose.Poses[HOLDS[side] or "Handle"] }, progress)
end

-- Something on the gun turned about its lever's hinge, `pulled` (0 to 1) of the way down.
function RackPose.swing(hinge: CFrame, pulled: number, thing: CFrame): CFrame
	return hinge * CFrame.Angles(LEVER_TURN * pulled, 0, 0) * hinge:Inverse() * thing
end

-- Where the right hand is by then, on a lever gun: it goes with the lever, or with a bolt on that side. Nil on the others,
-- where it stays put.
function RackPose.right(poses: Poses, progress: number): CFrame?
	if poses.bolt then
		return poses.bolt:Lerp(poses.boltBack, RackPose.boltPull(progress)):Lerp(poses.right, smooth((progress - BOLT_SHUT) / (1 - BOLT_SHUT)))
	end
	return if poses.lever then RackPose.swing(poses.lever, RackPose.pull(progress, true), poses.right) else nil
end

-- How its fingers are by then, for one that holds the gun as `grip`; nil where they stay on that.
function RackPose.rightFingers(poses: Poses, grip: HandPose.Pose, progress: number): HandPose.Pose?
	return if poses.bolt then HandPose.along(BOLT_FINGERS, { grip = grip }, progress) else nil
end

-- How far back the right hand has a bolt on its side, 0 to 1: there, and forward again. How far the gun is turned
-- meanwhile (Turns), and how far our arms go along with it (BoltArms).
function RackPose.boltPull(progress: number): number
	return smooth((progress - BOLT_FROM) / (BOLT_BACK - BOLT_FROM)) * (1 - smooth((progress - BOLT_HELD) / (BOLT_SHUT - BOLT_HELD)))
end
function RackPose.boltTilt(progress: number): number
	return 1 - smooth((progress - BOLT_HELD) / (BOLT_LEVEL - BOLT_HELD))
end
function RackPose.boltLoose(progress: number): number
	return 1 - smooth((progress - BOLT_SHUT) / (1 - BOLT_SHUT))
end

-- How far back the slide or bolt is, 0 to 1: the hand takes it there, and then it snaps shut. Or how far down a lever
-- is, which the hand brings back up.
function RackPose.pull(progress: number, lever: boolean?): number
	if lever then
		return if progress < LEVER_HELD
			then smooth((progress - GRAB) / (LEVER_DOWN - GRAB))
			else 1 - smooth((progress - LEVER_HELD) / (LEVER_UP - LEVER_HELD))
	end
	if progress < LET_GO then
		return smooth((progress - GRAB) / (BACK - GRAB))
	end
	return 1 - math.clamp((progress - LET_GO) / (SHUT - LET_GO), 0, 1)
end

-- How far the gun is turned (Turns), 0 to 1; a little less than none as one that is raised bounces.
function RackPose.tilt(progress: number, raised: boolean?): number
	if raised then
		return if progress < DROPPED
			then 1 - (1 + BOUNCE) * smooth((progress - RAISED) / (DROPPED - RAISED))
			else BOUNCE * (smooth((progress - DROPPED) / (STILL - DROPPED)) - 1)
	end
	return math.min(smooth(progress / TILT_IN), 1 - smooth((progress - TILT_FROM) / (TILT_OUT - TILT_FROM)))
end

return RackPose
