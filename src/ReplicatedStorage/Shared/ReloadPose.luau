-- Where the left hand goes during a reload, in the space of the gun's body. Used for our own
-- first-person arms (ViewmodelController) and for how everyone else sees it (CharacterPose).
local HandPose = require(script.Parent:WaitForChild("HandPose"))

local ReloadPose = {}

-- Swapping a magazine, in fractions of the reload time.
ReloadPose.Grab = 0.16 -- the hand has the magazine
ReloadPose.LetGo = 0.27 -- the old magazine drops
ReloadPose.NewMag = 0.45 -- a fresh one is in the hand, out of sight
ReloadPose.Seated = 0.72 -- and in the gun
-- How far the gun is turned with its magazine well toward the hand at each moment, 0 to 1. It gives a little as the old
-- magazine comes out, and turns back in to take the new one.
local TILT = { { 0, 0 }, { 0.2, 1 }, { 0.42, 0.82 }, { 0.68, 1 }, { 1, 0 } }
-- Where the left hand is at each moment (the poses come from magazine()). It flows through them in one curve and comes
-- to rest only at those marked true, where it takes hold of something.
type Key = { any }
local KEYS: { Key } = {
	{ 0, "grip", true },
	{ 0.13, "grab", true },
	{ ReloadPose.Grab, "grab", true },
	{ ReloadPose.LetGo, "pull" },
	{ 0.43, "pouch" },
	{ 0.61, "below" },
	{ ReloadPose.Seated, "grab", true },
	{ 0.765, "slap" },
	{ 0.81, "grab", true },
	{ 1, "grip", true },
}
-- And loading one shell, over and over.
local SHELL_KEYS: { Key } = {
	{ 0, "pouch", true },
	{ 0.42, "below" },
	{ 0.63, "push", true },
	{ 0.67, "push", true },
	{ 1, "pouch", true },
}

-- What the left hand's fingers do meanwhile (HandPose; "grip" is how they hold the gun). It comes off the gun open, closes
-- on the magazine, lets it fall, brings the next one, drives it home with its heel and takes hold of the gun again.
local FINGERS: HandPose.Keys = {
	{ 0, "grip" },
	{ 0.07, "Open", true },
	{ 0.11, "Open" },
	{ ReloadPose.Grab, "Magazine" },
	{ ReloadPose.LetGo - 0.015, "Magazine" },
	{ ReloadPose.LetGo + 0.03, "Splayed" },
	{ 0.37, "Relaxed" },
	{ ReloadPose.NewMag, "Magazine" },
	{ ReloadPose.Seated, "Magazine" },
	{ 0.75, "Heel" },
	{ 0.82, "Heel" },
	{ 0.89, "Open" },
	{ 1, "grip", true },
}
local SHELL_FINGERS: HandPose.Keys = {
	{ 0, "Relaxed" },
	{ 0.13, "Shell" },
	{ 0.56, "Shell" },
	{ 0.65, "ShellPushed" }, -- the thumb sends it in
	{ 0.7, "ShellPushed" },
	{ 0.82, "Open" },
	{ 1, "Relaxed" },
}
-- On a pistol the right thumb presses the magazine's catch just before that drops.
local CATCH_FROM, CATCH_DOWN, CATCH_TO = ReloadPose.Grab, ReloadPose.LetGo - 0.05, ReloadPose.LetGo + 0.06

export type Poses = { [string]: CFrame }

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Turns `cframe` where it stands, by angles (degrees) about the gun body's axes.
local function turned(cframe: CFrame, x: number, y: number, z: number): CFrame
	return CFrame.new(cframe.Position) * CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)) * cframe.Rotation
end

-- How far `cframe` is from `origin`, as a move and a turn (its axis times its angle), which can be added up.
local function apart(origin: CFrame, cframe: CFrame): (Vector3, Vector3)
	local axis, angle = (origin.Rotation:Inverse() * cframe.Rotation):ToAxisAngle()
	return cframe.Position - origin.Position, axis * angle
end

-- Goes through `keys` in one curve, keeping its speed past each one that isn't marked as a stop.
local function along(keys: { Key }, poses: { [string]: CFrame }, progress: number): CFrame
	progress = math.clamp(progress, 0, 1)
	local index = 2
	while index < #keys and progress > keys[index][1] do
		index += 1
	end
	local origin = poses[keys[index - 1][2]]
	local t1, t2 = keys[index - 1][1], keys[index][1]
	-- how fast it goes through a key: from the one before it to the one after
	local function speed(at: number): (Vector3, Vector3)
		if keys[at][3] then
			return Vector3.zero, Vector3.zero
		end
		local moveA, turnA = apart(origin, poses[keys[at - 1][2]])
		local moveB, turnB = apart(origin, poses[keys[at + 1][2]])
		local time = keys[at + 1][1] - keys[at - 1][1]
		return (moveB - moveA) / time, (turnB - turnA) / time
	end
	local span = t2 - t1
	local x = (progress - t1) / span
	local x2, x3 = x * x, x * x * x
	local a, b, c = (x3 - 2 * x2 + x) * span, 3 * x2 - 2 * x3, (x3 - x2) * span
	local move, turn = apart(origin, poses[keys[index][2]])
	local move1, turn1 = speed(index - 1)
	local move2, turn2 = speed(index)
	move = move1 * a + move * b + move2 * c
	turn = turn1 * a + turn * b + turn2 * c
	local angle = turn.Magnitude
	local turned = if angle > 1e-4 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
	return CFrame.new(origin.Position + move) * origin.Rotation * turned
end

-- How the left hand is turned to hold a magazine, in the gun's space (+Y toward the wrist, -Z toward the thumb): its palm on
-- the left of it, the thumb up and the fingers going round its front, with the wrist down where the arm comes from.
local MAG_HAND = CFrame.Angles(math.rad(35), 0, 0)
	* CFrame.new(0, 0, 0, 0.939692616, -0.340718627, 0.029809026, 0, -0.0871557668, -0.996194661, 0.342020124, 0.936116815, -0.081899628)
local MAG_AT = Vector3.new(-0.1, -0.24, 0) -- and where, from the middle of the magazine

-- The poses for swapping a magazine that sits at `magRest`. At "grab" the hand holds the magazine
-- where it sits in the gun, and it carries a magazine that way afterwards: `held` is where the
-- magazine is, seen from the hand.
function ReloadPose.magazine(leftGrip: CFrame, magRest: CFrame): Poses
	local grab = CFrame.new(magRest.Position + MAG_AT) * MAG_HAND
	return {
		grip = leftGrip,
		grab = grab,
		pull = turned(grab + Vector3.new(0, -0.75, 0.1), -15, 0, 0),
		pouch = turned(grab + Vector3.new(-0.6, -2.4, 0.8), -40, 0, 0),
		below = turned(grab + Vector3.new(0, -0.55, -0.05), 12, 0, 0),
		slap = grab + Vector3.new(0, -0.14, 0),
		held = grab:Inverse() * magRest,
	}
end

-- The hand `progress` (0 to 1) of the way through swapping a magazine.
function ReloadPose.magazineHand(poses: Poses, progress: number): CFrame
	return along(KEYS, poses, progress)
end

-- How far the gun turns toward the hand by then, 0 to 1.
function ReloadPose.magazineTilt(progress: number): number
	for i = 2, #TILT do
		local from, to = TILT[i - 1], TILT[i]
		if progress <= to[1] then
			return from[2] + (to[2] - from[2]) * smooth((progress - from[1]) / (to[1] - from[1]))
		end
	end
	return 0
end

-- How its fingers are by then, for one that holds the gun as `grip`.
function ReloadPose.magazineFingers(grip: HandPose.Pose, progress: number): HandPose.Pose
	return HandPose.along(FINGERS, { grip = grip }, progress)
end

-- How far the right thumb is on the magazine's catch, 0 to 1.
function ReloadPose.catch(progress: number): number
	return smooth((progress - CATCH_FROM) / (CATCH_DOWN - CATCH_FROM)) * (1 - smooth((progress - CATCH_DOWN) / (CATCH_TO - CATCH_DOWN)))
end

-- The same as magazineFingers, for shells (shellHand).
function ReloadPose.shellFingers(grip: HandPose.Pose, alpha: number, cycle: number): HandPose.Pose
	return HandPose.roll(grip, HandPose.along(SHELL_FINGERS, {}, cycle), smooth(alpha), true)
end

-- The poses for loading shell by shell.
function ReloadPose.shells(leftGrip: CFrame, rightGrip: CFrame): Poses
	-- the loading port is under the receiver, just ahead of the trigger
	local port = rightGrip.Position:Lerp(leftGrip.Position, 0.4)
	local push = CFrame.new(0, math.max(port.Y, leftGrip.Position.Y) - 0.06, port.Z) * leftGrip.Rotation
	return {
		grip = leftGrip,
		push = push,
		below = turned(push + Vector3.new(-0.05, -0.28, 0.12), 14, 0, 0),
		pouch = turned(push + Vector3.new(-0.5, -1.05, 0.6), -35, 0, 0),
	}
end

-- `alpha` is how far the hand has left the grip (0 to 1) and `cycle` how far through the current
-- shell it is (0 to 1): up from the pouch, push it in, back down.
function ReloadPose.shellHand(poses: Poses, alpha: number, cycle: number): CFrame
	local hand = along(SHELL_KEYS, poses, cycle)
	return poses.grip:Lerp(hand, smooth(alpha))
end

-- Whether there is a shell in the hand at that point.
function ReloadPose.hasShell(cycle: number): boolean
	return cycle > 0.12 and cycle < 0.65 -- it is out of sight when it takes one
end

-- Where that shell is, given the hand: along the barrel on top of the fingers.
function ReloadPose.shellAt(hand: CFrame): CFrame
	return CFrame.new(hand.Position + Vector3.new(0, 0.12, -0.12)) * CFrame.Angles(0, math.pi / 2, 0)
end

function ReloadPose.newShell(color: Color3): Part
	local shell = Instance.new("Part")
	shell.Name = "LoadingShell"
	shell.Shape = Enum.PartType.Cylinder
	shell.Size = Vector3.new(0.26, 0.11, 0.11)
	shell.Color = color
	shell.Material = Enum.Material.SmoothPlastic
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Massless = true
	return shell
end

return ReloadPose
