-- Where the left hand goes during a reload, in the space of the gun's body. Used for our own
-- first-person arms (ViewmodelController) and for how everyone else sees it (CharacterPose).
-- How each gun's magazine is held, and the way it comes out, was measured on the gun itself (ReloadHolds). There are three
-- ways, so that neither the hand nor the magazine goes through anything:
--   Box: the hand closes round the magazine below the gun, pulls it straight out of its well and brings the next one the same way.
--   Under: the same with the palm under it, for one that hardly sticks out, a drum or a box of belt.
--   Grip: the magazine is in the pistol grip. The right thumb lets it fall out by itself, and the left hand pushes the next
--     one home with its palm.
-- With nothing left in the gun, its slide or bolt is let go at the end (`finish`); by the left hand only on a rifle (RackByHand).
local HandPose = require(script.Parent:WaitForChild("HandPose"))
local ReloadHolds = require(script.Parent:WaitForChild("ReloadHolds"))

local ReloadPose = {}

-- Swapping a magazine, in fractions of the reload time.
ReloadPose.Grab = 0.16 -- the hand has the magazine
ReloadPose.LetGo = 0.27 -- the old magazine drops
ReloadPose.NewMag = 0.45 -- a fresh one is in the hand, out of sight
ReloadPose.Seated = 0.72 -- and in the gun
local OUT, READY, OFF_IT = 0.25, 0.6, 0.745 -- it is clear of the gun; the new one is lined up under it; the hand leaves it
-- How far the gun is turned with its magazine well toward the hand at each moment, 0 to 1. It gives a little as the old
-- magazine comes out, and turns back in to take the new one.
local TILT = { { 0, 0 }, { 0.14, 1 }, { 0.42, 0.86 }, { 0.6, 1 }, { 0.78, 1 }, { 1, 0 } }
-- Where the left hand is at each moment (the poses come from magazine()). It flows through them in one curve and comes
-- to rest only at those marked true, where it takes hold of something. "after" and "before": it goes through there the way it
-- goes after it or came before it, straight along the magazine's well. "hit": it gets there at full speed, and stops dead.
type Key = { any }
local START: { Key } = {
	{ 0, "grip", true },
	{ 0.012, "grip", true },
	{ 0.06, "off" },
	{ 0.12, "come" },
	{ ReloadPose.Grab, "grab", true },
	{ 0.175, "grab", true },
	{ OUT, "out", "before" },
	{ 0.35, "pouch" },
	{ ReloadPose.NewMag, "pouch", true },
	{ READY, "below", "after" },
	{ ReloadPose.Seated, "grab", "hit" },
	{ OFF_IT, "grab", true },
}
local FALLS: { Key } = { -- the magazine falls: the hand goes straight for the next one, out of its way
	{ 0, "grip", true },
	{ 0.015, "grip", true },
	{ 0.08, "off" },
	{ 0.33, "pouch" },
	{ ReloadPose.NewMag, "pouch", true },
	{ READY, "below", "after" },
	{ ReloadPose.Seated, "grab", "hit" },
	{ OFF_IT, "grab", true },
}
local FALLS_FROM = 0.14 -- when it starts to
-- and what it does then, by what is to be done yet
local ENDS: { [string]: { Key } } = {
	none = { { 0.81, "come" }, { 0.91, "off" }, { 0.98, "grip", true }, { 1, "grip", true } },
	Catch = { { 0.78, "come" }, { 0.812, "near" }, { 0.84, "catch", "hit" }, { 0.86, "catch", true }, { 0.89, "near" }, { 0.94, "off" }, { 0.983, "grip", true }, { 1, "grip", true } },
	Rack = { { 0.775, "come" }, { 0.808, "near" }, { 0.835, "handle", true }, { 0.845, "handle", true }, { 0.88, "back", true }, { 0.89, "back", true }, { 0.912, "clear" }, { 0.95, "off" }, { 0.985, "grip", true }, { 1, "grip", true } },
	Lid = { { 0.765, "come" }, { 0.795, "aside" }, { 0.822, "lidOver" }, { 0.84, "lidOpen", true }, { 0.875, "lidShut", "hit" }, { 0.885, "lidShut", true }, { 0.902, "lidOff" }, { 0.927, "round" }, { 0.96, "off" }, { 0.985, "grip", true }, { 1, "grip", true } },
}
local LID_START: { Key } = { -- a belt: the lid over it goes up first
	{ 0, "grip", true },
	{ 0.01, "grip", true },
	{ 0.025, "off" },
	{ 0.043, "round" },
	{ 0.056, "lidOff" },
	{ 0.065, "lidShut", true },
	{ 0.075, "lidShut", true },
	{ 0.11, "lidOpen", true },
	{ 0.126, "lidOver" },
	{ 0.148, "aside" },
	{ 0.168, "come" },
	{ 0.185, "grab", true },
	{ 0.195, "grab", true },
}
local LID_UP, LID_OPEN, LID_DOWN, LID_SHUT = 0.075, 0.11, 0.84, 0.875
-- When the slide or bolt springs forward, on a gun that had run dry
local SHUT: { [string]: number } = { none = 0.85, Slide = 0.86, Catch = 0.84, Rack = 0.89 }

-- And loading one shell, over and over.
local SHELL_KEYS: { Key } = {
	{ 0, "pouch", true },
	{ 0.4, "below" },
	{ 0.56, "push", true },
	{ 0.68, "pushed", true },
	{ 0.8, "below" },
	{ 1, "pouch", true },
}

-- What the left hand's fingers do meanwhile (HandPose; "grip" is how they hold the gun, "hold" the magazine). It comes off
-- the gun open, closes on the magazine, lets it fall, brings the next one, drives it home and takes hold of the gun again.
local FINGERS: HandPose.Keys = {
	{ 0, "grip" },
	{ 0.035, "leave", true },
	{ 0.075, "Open" },
	{ 0.135, "Open" },
	{ ReloadPose.Grab, "hold" },
	{ ReloadPose.LetGo - 0.015, "hold" },
	{ ReloadPose.LetGo + 0.03, "Splayed" },
	{ 0.37, "Relaxed" },
	{ ReloadPose.NewMag, "hold" },
	{ ReloadPose.Seated + 0.01, "hold" },
	{ 0.77, "Open" },
}
local FALLS_FINGERS: HandPose.Keys = {
	{ 0, "grip" },
	{ 0.045, "leave", true },
	{ 0.09, "Open" },
	{ 0.2, "Relaxed" },
	{ 0.33, "Relaxed" },
	{ ReloadPose.NewMag, "hold" },
	{ 0.63, "hold" },
	{ 0.69, "Heel" }, -- out of the way of the grip: the palm does the rest
	{ 0.77, "Heel" },
}
local END_FINGERS: { [string]: HandPose.Keys } = {
	none = { { 0.92, "Open" }, { 0.955, "leave" }, { 1, "grip", true } },
	Catch = { { 0.8, "Heel" }, { 0.87, "Heel" }, { 0.92, "Open" }, { 0.96, "leave" }, { 1, "grip", true } },
	Rack = { { 0.785, "Open" }, { 0.812, "pull" }, { 0.908, "pull" }, { 0.935, "Open" }, { 0.965, "leave" }, { 1, "grip", true } },
	Lid = { { 0.89, "Open" }, { 0.935, "Open" }, { 0.965, "leave" }, { 1, "grip", true } },
}
local SHELL_FINGERS: HandPose.Keys = {
	{ 0, "Relaxed" },
	{ 0.13, "Shell" },
	{ 0.56, "Shell" },
	{ 0.66, "ShellPushed" }, -- the thumb sends it in
	{ 0.7, "ShellPushed" },
	{ 0.82, "Open" },
	{ 1, "Relaxed" },
}
-- On a pistol the right thumb presses the magazine's catch just before that drops, and the slide's once there is a new one.
local CATCH_FROM, CATCH_DOWN, CATCH_TO = 0.07, FALLS_FROM, 0.25

export type Poses = { [string]: any }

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
local function along(keys: { Key }, poses: Poses, progress: number): CFrame
	progress = math.clamp(progress, 0, 1)
	local index = 2
	while index < #keys and progress > keys[index][1] do
		index += 1
	end
	local origin: CFrame = poses[keys[index - 1][2]]
	local t1, t2 = keys[index - 1][1], keys[index][1]
	local span = t2 - t1
	local move, turn = apart(origin, poses[keys[index][2]])
	-- how fast it goes through a key: from the one before it to the one after
	local function speed(at: number): (Vector3, Vector3)
		local mark = keys[at][3]
		if mark == true or (mark == "hit" and at < index) then
			return Vector3.zero, Vector3.zero
		elseif mark == "hit" then
			return move / span, Vector3.zero
		end
		local from = if mark == "after" then at else at - 1
		local to = if mark == "before" then at else at + 1
		local moveA, turnA = apart(origin, poses[keys[from][2]])
		local moveB, turnB = apart(origin, poses[keys[to][2]])
		local time = keys[to][1] - keys[from][1]
		return (moveB - moveA) / time, (turnB - turnA) / time
	end
	local x = (progress - t1) / span
	local x2, x3 = x * x, x * x * x
	local a, b, c = (x3 - 2 * x2 + x) * span, 3 * x2 - 2 * x3, (x3 - x2) * span
	local move1, turn1 = speed(index - 1)
	local move2, turn2 = speed(index)
	move = move1 * a + move * b + move2 * c
	turn = turn1 * a + turn * b + turn2 * c
	local angle = turn.Magnitude
	local round = if angle > 1e-4 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
	return CFrame.new(origin.Position + move) * origin.Rotation * round
end

local function joined(a: { any }, from: number, b: { any }): { any }
	local result = {}
	for i, key in a do
		if i >= from then
			table.insert(result, key)
		end
	end
	for _, key in b do
		table.insert(result, key)
	end
	return result
end

-- A palm under a magazine that nobody measured, `size` big: how the hand lies, in the gun's space.
local UNDER = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.new(-0.766, 0, 0.643), Vector3.new(0.643, 0, 0.766))

-- What is on the gun besides its magazine, all in the space of its body, for magazine():
--   Gun = its name (or that of whatever is loaded like one); Size = its magazine's
--   ByHand = whether the left hand works its bolt (not if false)
--   Rack = where its handle is (GunBuilder), and Lid = whether the lid of its belt can turn (only in our own viewmodel)
export type Parts = { Gun: string?, Size: Vector3?, Rack: Attachment?, Lid: boolean?, ByHand: boolean? }

-- The poses for swapping a magazine that sits at `magRest`. At "grab" the hand holds the magazine
-- where it sits in the gun, and it carries a magazine that way afterwards: `held` is where the
-- magazine is, seen from the hand.
function ReloadPose.magazine(leftGrip: CFrame, magRest: CFrame, parts: Parts?): Poses
	local of: Parts = parts or {}
	local hold = ReloadHolds.of(of.Gun)
	local out: Vector3, depth: number, grab: CFrame, falls: boolean
	if hold then
		out, depth, falls = hold.Out, hold.Depth, hold.Kind == "Grip"
		grab = CFrame.new(magRest.Position) * HandPose.place(hold.Hand)
	else
		local size = if of.Size then of.Size.Y else 0.55
		out, depth, falls = -Vector3.yAxis, size + 0.02, true
		grab = UNDER + magRest.Position - Vector3.new(0, size / 2 + 0.09, 0)
	end
	local down = -grab.XVector -- the way the back of the hand is
	local isBox = hold ~= nil and hold.Kind == "Box"
	local below = grab + out * (depth + 0.2)
	local poses: Poses = {
		grip = leftGrip,
		off = leftGrip + (hold and hold.Off or Vector3.new(-0.06, -0.06, 0) - leftGrip.XVector * 0.2),
		come = if hold and hold.Come then grab + hold.Come else grab + down * (if isBox then 0.24 else 0.17) + (if isBox then Vector3.zero else Vector3.new(-0.22, 0, 0)),
		grab = grab,
		slap = grab,
		out = grab + out * depth,
		below = below,
		pouch = turned(grab + out * depth + Vector3.new(-0.6, -1.6, 0.7), -28, 0, 0),
		held = grab:Inverse() * magRest,
		hold = if hold then hold.Fingers else HandPose.Poses.Cup,
		falls = falls,
		fall = out * depth,
		finish = "none",
	}

	-- what is still to be done with the bolt of one that had run dry
	local rack = of.Rack
	local side = rack and rack:GetAttribute("Side")
	if of.Lid and hold and hold.Lid then
		poses.lid = CFrame.new(hold.Hinge)
	elseif hold and hold.Catch and of.ByHand ~= false then
		poses.finish = "Catch"
		poses.catch = HandPose.place(hold.Catch)
		poses.near = poses.catch + (hold.Near or poses.catch.XVector * -0.2)
	elseif side == "Slide" then
		poses.finish = "Slide"
	elseif rack and (side == "Left" or side == "Top") and of.ByHand ~= false then
		poses.finish = "Rack"
		local handle = if hold and hold.Handle then HandPose.place(hold.Handle) else rack.CFrame
		local near = hold and hold.Near or handle.XVector * -0.2
		poses.handle = handle
		poses.near = handle + near
		poses.back = handle + Vector3.new(0, 0, (rack:GetAttribute("Travel") or 0) :: number)
		poses.clear = poses.back + near
		poses.pull = hold and hold.Pull or HandPose.Poses[if side == "Top" then "Slide" else "Handle"]
	elseif side == "Right" and hold and hold.Bolt then
		poses.finish = "Bolt" -- the right hand does (RackPose.bolt)
	end

	local start = if falls then FALLS else START
	if poses.lid then
		-- flat on top of it, the fingers over its far edge: they take it up, and the palm shuts it
		local edge: CFrame = HandPose.place(hold.Lid)
		local swung = ReloadPose.LidTurn
		poses.lidShut = edge
		poses.lidOpen = poses.lid * CFrame.Angles(swung, 0, 0) * poses.lid:Inverse() * edge
		poses.lidOver = poses.lidOpen + (hold.Over or Vector3.new(-0.3, 0.05, 0))
		poses.round = CFrame.new(hold.Round) * leftGrip.Rotation:Lerp(edge.Rotation, 0.6) -- over the box, between the gun and the lid
		poses.aside = CFrame.new(hold.Aside) * grab.Rotation:Lerp(edge.Rotation, 0.5) -- and past the side of it, to go under it
		poses.lidOff = edge + (hold.Near or Vector3.new(-0.3, 0.12, 0))
		start = joined(LID_START, 1, joined(START, 6, {}))
		poses.finish = "Lid"
	end
	poses.keys = joined(start, 1, if poses.lid then ENDS.Lid else ENDS.none)
	poses.dryKeys = joined(start, 1, ENDS[poses.finish] or ENDS.none)
	local fingers = if falls then FALLS_FINGERS else FINGERS
	poses.moves = joined(fingers, 1, if poses.lid then END_FINGERS.Lid else END_FINGERS.none)
	poses.dryMoves = joined(fingers, 1, END_FINGERS[poses.finish] or END_FINGERS.none)
	return poses
end

ReloadPose.LidTurn = math.rad(-36) -- how far a lid goes up

-- The hand `progress` (0 to 1) of the way through swapping a magazine. `dry`: the gun had run out.
function ReloadPose.magazineHand(poses: Poses, progress: number, dry: boolean?): CFrame
	return along(if dry then poses.dryKeys else poses.keys, poses, progress)
end

-- Where the magazine is by then, for a hand that is at `hand`; nil where it sits in the gun. And whether it can be seen.
function ReloadPose.magazineAt(poses: Poses, magRest: CFrame, progress: number, hand: CFrame): (CFrame?, boolean)
	local seen = progress < ReloadPose.LetGo or progress >= ReloadPose.NewMag
	if progress >= ReloadPose.Seated then
		return nil, true
	elseif progress < ReloadPose.LetGo and poses.falls then
		local fallen = math.clamp((progress - FALLS_FROM) / (ReloadPose.LetGo - FALLS_FROM), 0, 1)
		return if fallen > 0 then magRest + poses.fall * (fallen * fallen) else nil, seen
	elseif progress < ReloadPose.NewMag and poses.falls then
		return magRest + poses.fall, seen
	elseif progress < (if poses.lid then 0.195 else 0.175) then
		return nil, seen
	end
	return hand * poses.held, seen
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
function ReloadPose.magazineFingers(grip: HandPose.Pose, progress: number, poses: Poses?, dry: boolean?): HandPose.Pose
	if not poses then
		return HandPose.along(FINGERS, { grip = grip, hold = HandPose.Poses.Magazine }, progress)
	end
	if poses.from ~= grip then
		-- open, but with the thumb still along the gun
		local leave = table.clone(HandPose.Poses.Open)
		for i = 17, #grip do
			leave[i] = grip[i]
		end
		poses.from, poses.leave = grip, leave
	end
	return HandPose.along(if dry then poses.dryMoves else poses.moves, { grip = grip, leave = poses.leave, hold = poses.hold, pull = poses.pull }, progress)
end

-- How far the right thumb is on the magazine's catch, 0 to 1, or on the slide's (a pistol that had run dry).
function ReloadPose.catch(progress: number, dry: boolean?): number
	local pressed = smooth((progress - CATCH_FROM) / (CATCH_DOWN - CATCH_FROM)) * (1 - smooth((progress - CATCH_DOWN) / (CATCH_TO - CATCH_DOWN)))
	if dry then
		local shut = SHUT.Slide
		pressed = math.max(pressed, smooth((progress - shut + 0.07) / 0.07) * (1 - smooth((progress - shut - 0.02) / 0.08)))
	end
	return pressed
end

-- Whether the slide or bolt of a gun that had run dry is still held back.
function ReloadPose.isOpen(poses: Poses, progress: number): boolean
	return progress < (SHUT[poses.finish] or SHUT.none)
end

-- How far the hand has pulled its handle by then, 0 to 1.
function ReloadPose.pulled(poses: Poses, progress: number): number
	if poses.finish ~= "Rack" then
		return 0
	end
	return if progress < 0.89 then smooth((progress - 0.845) / 0.035) else 1 - math.clamp((progress - 0.89) / 0.02, 0, 1)
end

-- How far the lid over a belt is up, 0 to 1.
function ReloadPose.lidUp(progress: number): number
	return smooth((progress - LID_UP) / (LID_OPEN - LID_UP)) * (1 - math.clamp((progress - LID_DOWN) / (LID_SHUT - LID_DOWN), 0, 1) ^ 1.6)
end

-- Where something on that lid is by then.
function ReloadPose.lidded(poses: Poses, progress: number, rest: CFrame): CFrame
	return poses.lid * CFrame.Angles(ReloadPose.LidTurn * ReloadPose.lidUp(progress), 0, 0) * poses.lid:Inverse() * rest
end

-- What the gun does in the right hand from the left one's tugging at it, at its rear sight: pulled down as the magazine
-- comes out and springing up without it, pushed up by the new one, and jolted by its slide or bolt.
local function bump(progress: number, at: number, rise: number, fall: number): number
	return smooth((progress - at + rise) / rise) * (1 - smooth((progress - at) / fall))
end
function ReloadPose.jolt(poses: Poses, progress: number, dry: boolean?): CFrame
	local out = if poses.falls then 0 else bump(progress, 0.2, 0.03, 0.05)
	local free = bump(progress, OUT + 0.01, 0.035, 0.1)
	local home = bump(progress, ReloadPose.Seated, 0.02, 0.07)
	local shut = if dry and poses.finish ~= "Bolt" and poses.finish ~= "Lid" then bump(progress, (SHUT[poses.finish] or 2) + 0.012, 0.012, 0.06) else 0
	local pull = if dry and poses.finish == "Rack" then bump(progress, 0.875, 0.03, 0.03) else 0
	local light = if poses.falls then 0.5 else 1
	local up = -0.03 * out + 0.018 * free * light + 0.05 * home
	local pitch = -2.2 * out + 1.6 * free * light + 3.4 * home - 2.6 * shut + 1.6 * pull
	local roll = 2.4 * out - 2 * home + 1.4 * shut
	return CFrame.new(0, up, 0.02 * pull - 0.03 * shut) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
end

-- The same as magazineFingers, for shells (shellHand).
function ReloadPose.shellFingers(grip: HandPose.Pose, alpha: number, cycle: number, poses: Poses?): HandPose.Pose
	return HandPose.roll(grip, HandPose.along(SHELL_FINGERS, poses and poses.fingers or {}, cycle), smooth(alpha * 2.2), true) -- open before it goes
end

-- The poses for loading shell by shell.
function ReloadPose.shells(leftGrip: CFrame, rightGrip: CFrame, gun: string?): Poses
	local hold = ReloadHolds.of(gun)
	local push: CFrame
	if hold then
		push = HandPose.place(hold.Hand)
	else
		-- the loading port is under the receiver, just ahead of the trigger
		local port = rightGrip.Position:Lerp(leftGrip.Position, 0.4)
		push = CFrame.new(0, math.max(port.Y, leftGrip.Position.Y) - 0.06, port.Z) * leftGrip.Rotation
	end
	return {
		grip = leftGrip,
		push = push,
		pushed = push + (hold and hold.Into or Vector3.new(0, 0.02, -0.07)),
		below = turned(push + (hold and hold.Come or Vector3.new(-0.08, -0.26, 0.14)), 10, 0, 0),
		pouch = turned(push + (hold and hold.Pouch or Vector3.new(-0.5, -1.15, 0.6)), -30, 0, 0),
		off = leftGrip + (hold and hold.Off or leftGrip.XVector * -0.2),
		shell = if hold then hold.Shell else nil,
		slides = if hold then hold.Slides else nil,
		arms = if hold then hold.Arms else nil,
		fingers = if hold then hold.Fingers else nil,
	}
end

-- `alpha` is how far the hand has left the grip (0 to 1) and `cycle` how far through the current
-- shell it is (0 to 1): up from the pouch, push it in, back down.
function ReloadPose.shellHand(poses: Poses, alpha: number, cycle: number): CFrame
	local hand = along(SHELL_KEYS, poses, cycle)
	local x = smooth(alpha)
	-- off the gun first, and only then to it
	return poses.grip:Lerp(poses.off or poses.grip, math.min(x * 2.5, 1)):Lerp(hand, smooth((x - 0.15) / 0.85))
end

-- The same for one that takes them all in one reload: how far off the gun the hand is, and through which cartridge (0 to 1).
local ROUNDS, ROUNDS_FROM, ROUNDS_TO = 4, 0.1, 0.9
function ReloadPose.rounds(progress: number): (number, number?)
	local alpha = math.clamp(math.min(progress / ROUNDS_FROM, (1 - progress) / (1 - ROUNDS_TO)), 0, 1)
	local through = (progress - ROUNDS_FROM) / (ROUNDS_TO - ROUNDS_FROM)
	return alpha, if through >= 1 then nil else math.max(through, 0) * ROUNDS % 1
end

-- Whether there is a shell in the hand at that point.
function ReloadPose.hasShell(cycle: number): boolean
	return cycle > 0.12 and cycle < 0.7 -- it is out of sight when it takes one
end

-- Where that shell is, given the hand: along the barrel on top of the fingers. From `cycle` on the thumb pushes it into the
-- gun, ahead of the hand.
function ReloadPose.shellAt(hand: CFrame, poses: Poses?, cycle: number?): CFrame
	local at: Vector3 = poses and poses.shell or Vector3.new(0, 0.12, -0.12)
	local into = if poses and poses.shell and cycle then smooth((cycle - 0.55) / 0.13) else 0
	return CFrame.new(hand.Position + at + (poses and poses.slides or Vector3.new(0, 0.05, -0.16)) * into) * CFrame.Angles(0, math.pi / 2, 0)
end

-- Shows that shell or not, and puts it at `at` if it isn't welded to a hand.
function ReloadPose.showShell(shell: Part, shown: boolean, at: CFrame?)
	shell.Transparency = if shown then 0 else 1
	if at then
		shell.CFrame = at
	end
	local nose = shell:FindFirstChild("Nose")
	if nose and nose:IsA("BasePart") then
		nose.Transparency = shell.Transparency
		if at then
			nose.CFrame = at * CFrame.new(shell.Size.X / 2, 0, 0)
		end
	end
end

-- `gun`: what it is for; a launcher's are grenades (Round in ReloadHolds).
function ReloadPose.newShell(color: Color3, gun: string?): Part
	local hold = ReloadHolds.of(gun)
	local round = hold and hold.Round
	if round then
		local grenade = ReloadPose.newShell(color)
		grenade.Size = round.Size
		grenade.Material = Enum.Material.Metal
		local nose = grenade:Clone()
		nose.Name = "Nose"
		nose.Shape = Enum.PartType.Ball
		nose.Size = Vector3.one * round.Size.Y * 0.96
		nose.Color = round.Nose
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = grenade, nose
		weld.C0 = CFrame.new(round.Size.X / 2, 0, 0)
		weld.Parent = nose
		nose.Parent = grenade
		return grenade
	end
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
