-- The knife's two slashes, the same for your own arms (KnifeController) and for how other people see you
-- (CharacterPose): where the knife is at every moment of them, as seen from the eyes.
local KnifeSwing = {}

local FORWARD = CFrame.Angles(0, -math.pi / 2, 0) -- the models' blades point along -X

-- A place for the knife: { right, up, back (studs, in camera space), pitch, yaw, roll (degrees) }. The blade points
-- forward at no pitch or yaw; pitch raises it, yaw turns it left, and a roll of 90 lays it flat with the palm down
-- (a little more shows you its side, which would otherwise be edge-on).
export type Pose = { number }
export type Swinger = {
	swungAt: number, -- os.clock() of the last swing
	backhand: boolean,
	pose: Pose, -- where the knife is now
	startPose: Pose, -- and where it was as this swing began
	turning: boolean?, -- this swing is over and the hand is turning for the next; nil until that is known
}
type Path = { { at: number, pose: Pose } }

local REST: Pose = { 0.62, -0.62, -1.75, 62, 24, 0 }

-- Where the knife is at each moment (seconds). It is laid flat as it is drawn back, then the arm carries it
-- across with the blade level, on past the target and slowly back. It runs smoothly through every place, from wherever
-- it is at the start.
local FOREHAND: Path = { -- right to left, palm up, with the blade out to the right
	{ at = 0.12, pose = { 0.9, -0.56, -1.6, 6, -88, -104 } },
	{ at = 0.17, pose = { 0.62, -0.5, -1.95, 4, -76, -112 } },
	{ at = 0.215, pose = { 0.08, -0.5, -2.15, 4, -54, -114 } },
	{ at = 0.275, pose = { -0.48, -0.55, -1.9, 6, -34, -110 } },
	{ at = 0.37, pose = { -0.6, -0.62, -1.7, 10, -28, -102 } },
	{ at = 0.54, pose = { -0.55, -0.68, -1.66, 14, -26, -94 } }, -- low until the next swing could begin (Config.Interval)
	{ at = 0.88, pose = REST },
}
local BACKHAND: Path = { -- and left to right
	{ at = 0.1, pose = { -0.55, -0.62, -1.6, 6, 94, 108 } },
	{ at = 0.155, pose = { -0.25, -0.54, -1.95, 4, 78, 114 } },
	{ at = 0.2, pose = { 0.3, -0.51, -2.15, 4, 54, 116 } },
	{ at = 0.26, pose = { 0.85, -0.52, -1.9, 6, 32, 110 } },
	{ at = 0.36, pose = { 0.95, -0.57, -1.7, 10, 28, 102 } },
	{ at = 0.54, pose = { 0.92, -0.62, -1.66, 14, 26, 94 } },
	{ at = 0.88, pose = REST },
}
local COMBO = 1 -- a swing this soon (seconds) after the last comes back the other way

KnifeSwing.Rest = REST
KnifeSwing.Low = 0.54 -- seconds a swing stays low for, before the knife comes back up

-- Where a pose has the knife, seen from the eyes.
function KnifeSwing.blade(pose: Pose): CFrame
	return CFrame.new(pose[1], pose[2], pose[3])
		* CFrame.fromEulerAnglesYXZ(math.rad(pose[4]), math.rad(pose[5]), math.rad(pose[6]))
		* FORWARD
end

function KnifeSwing.new(): Swinger
	return { swungAt = -math.huge, backhand = false, pose = REST, startPose = REST, turning = nil }
end

-- Starts a swing, from wherever the knife is.
function KnifeSwing.swing(swinger: Swinger)
	local now = os.clock()
	swinger.backhand = not swinger.backhand and now - swinger.swungAt < COMBO
	swinger.swungAt = now
	swinger.startPose = swinger.pose
	swinger.turning = nil
end

-- Where the knife is now: a curve through the swing's places (Catmull-Rom), so it never stops on one. `again`: another
-- swing is coming right after this one.
function KnifeSwing.step(swinger: Swinger, again: boolean): Pose
	local elapsed = os.clock() - swinger.swungAt
	local path = if swinger.backhand then BACKHAND else FOREHAND
	local last = #path
	if elapsed >= path[last].at then
		swinger.pose = REST
		return REST
	end
	local function at(index: number): (number, Pose)
		if index < 1 then
			return 0, swinger.startPose
		end
		if index == last - 1 and swinger.turning then
			return path[index].at, (if swinger.backhand then FOREHAND else BACKHAND)[1].pose
		end
		return path[index].at, path[index].pose
	end
	local index = 1
	while elapsed > path[index].at do
		index += 1
	end
	if index == last - 1 and swinger.turning == nil then
		swinger.turning = again -- the hand turns over now, ready to come back the other way
	end
	local t1, from = at(index - 1)
	local t2, to = at(index)
	local span = t2 - t1
	local x = (elapsed - t1) / span
	local result = {}
	for i = 1, #REST do
		-- how fast it goes through each end; still at the very start and end
		local v1, v2 = 0, 0
		if index > 1 then
			local t0, before = at(index - 2)
			v1 = (to[i] - before[i]) / (t2 - t0)
		end
		if index < last then
			local t3, after = at(index + 1)
			v2 = (after[i] - from[i]) / (t3 - t1)
		end
		local x2, x3 = x * x, x * x * x
		result[i] = (2 * x3 - 3 * x2 + 1) * from[i] + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * to[i] + (x3 - x2) * span * v2
	end
	swinger.pose = result
	return result
end

return KnifeSwing
