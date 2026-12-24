-- How the new bodies' hands (Shared/PlayerBody) bend, finger by finger: what each pose is, and how one goes over into
-- another while a weapon is loaded, drawn, looked over or swung. Only numbers: PlayerBody.fingers puts them on a hand.
-- How each gun is held was measured on the gun itself (Shared/HandGrips).

local HandPose = {}

-- 23 numbers. Four for each of the index, middle, ring, little finger and thumb: how far its three joints bend (degrees),
-- and how far it leans toward the thumb's side (the thumb: away from the palm). Then how far the hand moves in the wrist
-- (studs, on a hand of the usual size) so that its palm is on what it holds.
export type Pose = { number }
-- What a hand does over some time: at each moment (0 to 1, or seconds) the pose it has got to.
export type Keys = { { any } }

HandPose.Fingers = { "index", "middle", "ring", "pinky", "thumb" }
local COUNT = 23
local THUMB = 17

-- A pose from each finger's { joint, joint, joint, lean? }.
local function pose(index: { number }, middle: { number }, ring: { number }, pinky: { number }, thumb: { number }, move: Vector3?): Pose
	local result = {}
	for _, finger in { index, middle, ring, pinky, thumb } do
		for i = 1, 4 do
			table.insert(result, finger[i] or 0)
		end
	end
	local at = move or Vector3.zero
	table.insert(result, at.X)
	table.insert(result, at.Y)
	table.insert(result, at.Z)
	return result
end
HandPose.pose = pose

-- The same bend for all four fingers.
local function even(fingers: { number }, thumb: { number }, move: Vector3?): Pose
	return pose(fingers, fingers, fingers, fingers, thumb, move)
end

HandPose.Poses = {
	-- nothing in it: loosely open, the little finger the most bent
	Relaxed = pose({ 12, 16, 10, 2 }, { 18, 22, 14 }, { 23, 27, 16 }, { 27, 30, 18, -3 }, { 0, 8, 10 }),
	-- fingers out, a little apart: letting go of something
	Open = pose({ 0, 8, 5, 6 }, { 4, 10, 6, 1 }, { 6, 12, 8, -3 }, { 6, 14, 8, -8 }, { -6, -4, 0, 6 }),
	Splayed = pose({ -8, 4, 2, 10 }, { -4, 5, 3, 2 }, { -3, 7, 4, -5 }, { -4, 8, 5, -13 }, { -12, -10, -4, 12 }),
	Fist = even({ 72, 92, 60 }, { 8, 35, 40 }),
	-- around a magazine: the palm on one side of it, the fingers round its front and onto the other, the thumb along it
	Magazine = pose({ 38, 80, 58, 1 }, { 44, 82, 58 }, { 48, 82, 56 }, { 56, 84, 54, -2 }, { 10, 24, 38 }),
	-- the flat of the hand, to push one home
	Heel = pose({ -4, 12, 10, 3 }, { -4, 14, 10, 1 }, { -2, 16, 12, -2 }, { 0, 18, 12, -6 }, { -8, 0, 4, 8 }),
	-- over a slide, the tips on one side and the heel of the hand on the other
	Slide = pose({ 58, 42, 26, 3 }, { 60, 44, 28, 1 }, { 60, 46, 28, -1 }, { 58, 46, 28, -4 }, { 4, 12, 14, -2 }),
	-- a handle hooked by the first two fingers, the others following
	Handle = pose({ 48, 66, 34, 1 }, { 54, 70, 36 }, { 60, 74, 40 }, { 62, 76, 42, -2 }, { 6, 26, 30 }),
	-- one shell on the fingers with the thumb behind it
	Shell = pose({ 30, 34, 18, 1 }, { 32, 36, 20 }, { 44, 52, 32 }, { 52, 60, 36, -2 }, { 6, 18, 22 }),
	ShellPushed = pose({ 14, 18, 10, 2 }, { 18, 22, 12 }, { 36, 46, 28 }, { 46, 56, 34, -2 }, { 14, 34, 36 }),
	-- typing: the index finger out, the others and the thumb tucked in
	Point = pose({ 10, 16, 10, 2 }, { 68, 88, 56 }, { 72, 90, 56 }, { 74, 90, 54, -2 }, { 12, 40, 42 }),
	-- held up flat, with something lying in it
	Palm = pose({ 6, 10, 8, 5 }, { 8, 12, 8, 1 }, { 10, 14, 10, -3 }, { 12, 16, 10, -9 }, { -8, 2, 6, 10 }, Vector3.new(0.05, -0.06, -0.03)),
	-- about to close on something in the air
	Cup = pose({ 26, 34, 22, 5 }, { 30, 38, 24, 1 }, { 34, 42, 26, -2 }, { 38, 44, 26, -7 }, { -4, 6, 10, 6 }, Vector3.new(0.09, -0.02, -0.03)),
} :: { [string]: Pose }

-- `grip` with only the index finger still in it, for spinning what hangs on that; the others out of its way. `index`:
-- how that one bends, if not as it does already.
function HandPose.hooked(grip: Pose, index: { number }?): Pose
	local result = pose({ 0, 0, 0 }, { 14, 26, 16, -2 }, { 10, 22, 14, -7 }, { 6, 18, 12, -15 }, { -14, -6, 2, 14 })
	for i = 1, 4 do
		result[i] = if index then index[i] or 0 else grip[i]
	end
	for i = COUNT - 2, COUNT do
		result[i] = grip[i]
	end
	return result
end

-- How far a hand is from the grip it goes to, from { x, y, z, turn about x, y, z } (studs and degrees, in that order).
function HandPose.place(at: { number }): CFrame
	return CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(math.rad(at[4]), math.rad(at[5]), math.rad(at[6]))
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function HandPose.lerp(from: Pose, to: Pose, alpha: number): Pose
	if alpha <= 0 then
		return from
	elseif alpha >= 1 then
		return to
	end
	local result = table.create(COUNT)
	for i = 1, COUNT do
		result[i] = from[i] + (to[i] - from[i]) * alpha
	end
	return result
end

-- The same, but one finger after another, as a hand closes on something: the little finger first, or with `opening` the
-- index finger first. The thumb and the palm come last of all, or first.
local AFTER = { 0.36, 0.24, 0.12, 0, 0.3 } -- when each finger starts
local LASTS = 1 - 0.36
function HandPose.roll(from: Pose, to: Pose, alpha: number, opening: boolean?): Pose
	if alpha <= 0 then
		return from
	elseif alpha >= 1 then
		return to
	end
	local result = table.create(COUNT)
	for finger = 1, 5 do
		local after = if opening then 0.36 - AFTER[finger] else AFTER[finger]
		local x = smooth((alpha - after) / LASTS)
		for i = finger * 4 - 3, finger * 4 do
			result[i] = from[i] + (to[i] - from[i]) * x
		end
	end
	local x = smooth(alpha)
	for i = COUNT - 2, COUNT do
		result[i] = from[i] + (to[i] - from[i]) * x
	end
	return result
end

-- `from`, with the index finger of `other`, as much as `alpha`.
function HandPose.index(from: Pose, other: { number }, alpha: number): Pose
	local result = table.clone(from)
	for i = 1, 4 do
		result[i] = from[i] + (other[i] - from[i]) * alpha
	end
	return result
end

-- `from`, with its thumb bent this much more.
function HandPose.thumb(from: Pose, more: { number }, alpha: number): Pose
	local result = table.clone(from)
	for i = 1, 4 do
		result[THUMB - 1 + i] += (more[i] or 0) * alpha
	end
	return result
end

-- Where `keys` have the hand at that moment. Each is { when, a pose's name (in `own`, or one of HandPose.Poses) }; a
-- third, true, has it go there one finger after another.
function HandPose.along(keys: Keys, own: { [string]: Pose }, at: number): Pose
	local function named(name: string): Pose
		return own[name] or HandPose.Poses[name]
	end
	local last = #keys
	if at <= keys[1][1] then
		return named(keys[1][2])
	elseif at >= keys[last][1] then
		return named(keys[last][2])
	end
	local index = 2
	while at > keys[index][1] do
		index += 1
	end
	local from, to = keys[index - 1], keys[index]
	local x = (at - from[1]) / (to[1] - from[1])
	if from[2] == to[2] then
		return named(to[2])
	elseif to[3] then
		return HandPose.roll(named(from[2]), named(to[2]), x)
	end
	return HandPose.lerp(named(from[2]), named(to[2]), smooth(x))
end

return HandPose
