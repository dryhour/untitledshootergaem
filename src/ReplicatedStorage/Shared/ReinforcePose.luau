-- Our hands while we reinforce cover (ReinforceController): the left palm shoves the folded steel against it and holds it
-- there, the right hand drives its bolts in with an impact driver, and a last slap says it is up. And everyone else's, as
-- CharacterPose has their arms do it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HandPose = require(Shared:WaitForChild("HandPose"))

local V = Vector3.new

-- A hand's place from where its palm is, which way its wrist is from there and which way its thumb points.
local function grip(position: Vector3, wrist: Vector3, thumb: Vector3): CFrame
	local up = wrist.Unit
	local back = -(thumb - up * thumb:Dot(up)).Unit
	return CFrame.fromMatrix(position, up:Cross(back), up, back)
end

local ReinforcePose = {}

-- in seconds since the key went down (ReinforceFx goes by them too; AbilityConfig.Reinforce.Hold is when it is done)
ReinforcePose.Drills = { { 0.4, 0.58 }, { 0.66, 0.84 }, { 0.92, 1.1 } } -- when the driver runs
ReinforcePose.Done = 1.14 -- all of it is on

-- on the driver, from its middle
ReinforcePose.Right = grip(V(0.09, 0.02, 0.24), V(0.5, -0.25, 0.85), V(-0.05, 1, 0.12))
ReinforcePose.RightFingers = HandPose.pose({ 14, 58, 38, 2 }, { 48, 74, 54, 1 }, { 50, 78, 56 }, { 52, 78, 54, -3 }, { 16, 22, 18, 6 })
ReinforcePose.LeftFingers = HandPose.pose({ -6, 6, 4, 5 }, { -4, 7, 5, 1 }, { -3, 8, 6, -3 }, { -2, 10, 6, -8 }, { -8, -4, 0, 12 })

-- all of this in camera space: the driver at rest, and the palm on its way to the steel, on it, and back for the slap
local READY = V(0.42, -0.42, -1.3)
local PALM_BACK, PALM_ON, PALM_WIND = V(-0.24, -0.42, -1.05), V(-0.3, -0.17, -1.95), V(-0.34, -0.26, -1.4)
local SHOVE = 0.2 -- seconds
local WIND, SLAP = 0.96, 0.05 -- when the hand comes back for the slap, and how long before the end it goes out again
local LEAN = 0.16 -- how far in the driver is pushed as it runs

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- How far the driver is on its bolt (out and back once for each), and how it shakes.
local function driving(time: number): (number, Vector3)
	local on, running = 0, false
	for _, drill in ReinforcePose.Drills do
		on = math.max(on, smooth((time - drill[1] + 0.1) / 0.1) * (1 - smooth((time - drill[2]) / 0.1)))
		running = running or (time > drill[1] and time < drill[2])
	end
	return on, if running then V(math.sin(time * 190), math.cos(time * 233), math.sin(time * 151)) * 0.006 else Vector3.zero
end

-- `time`: seconds since the key went down. `bolt`: the one being driven, in camera space. For ViewmodelController.handle.
function ReinforcePose.frame(time: number, bolt: Vector3)
	local on, shake = driving(time)
	local aim = if bolt.Z < -0.5 then bolt.Unit else -Vector3.zAxis
	aim = V(math.clamp(aim.X, -0.35, 0.35), math.clamp(aim.Y, -0.35, 0.35), -1).Unit
	local at = READY + V(aim.X * 0.55, aim.Y * 0.45, 0) + aim * (LEAN * on) + shake
	-- it points at the bolt, from the right and a little below
	local driver = CFrame.lookAt(at, at + aim + V(-0.2, 0.12, 0)) * CFrame.Angles(math.rad(-9 * (1 - on)), 0, math.rad(-5) + shake.X * 2)

	local palm, bend = PALM_ON, 0
	if time < SHOVE then
		local out = time / SHOVE
		palm, bend = PALM_BACK:Lerp(PALM_ON, out * out), 1 - out
	elseif time < ReinforcePose.Done - SLAP then
		local back = smooth((time - WIND) / (ReinforcePose.Done - SLAP - WIND - 0.02))
		palm, bend = PALM_ON:Lerp(PALM_WIND, back), back * 0.6
		palm += V(0, 0, 0.05 * math.exp(-(time - SHOVE) * 14)) -- it gives as it lands
	else
		local out = math.clamp((time - ReinforcePose.Done + SLAP) / SLAP, 0, 1)
		palm, bend = PALM_WIND:Lerp(PALM_ON, out * out), 0.6 * (1 - out)
	end
	palm += shake * 0.6
	local left = grip(palm, V(-0.12, -1, 0.35 + bend * 0.5), V(1, 0.2, 0.1))
	return {
		at = driver,
		right = ReinforcePose.Right,
		left = driver:Inverse() * left,
		rightFingers = ReinforcePose.RightFingers,
		leftFingers = ReinforcePose.LeftFingers,
	}
end

---------------------------------------------------------------------
-- Everyone else's
---------------------------------------------------------------------
local MIDDLE = CFrame.new(0, 0.0275, -0.1775) -- the driver's middle, from its grip
local BIT = 0.6 -- studs its bit is past the grip, less what goes over the bolt

-- Where their hands are, right and left, seen from the upper torso. `spot`: on the cover, `right` and `left`: the shoulders,
-- all from there too. `reach`: how long an arm is.
function ReinforcePose.wall(time: number, spot: Vector3, right: Vector3, left: Vector3, reach: number): (CFrame, CFrame)
	local on, shake = driving(time)
	local function toward(from: Vector3, goal: Vector3, short: number, most: number): (Vector3, Vector3)
		local way = goal - from
		local far = way.Magnitude
		way = V(math.clamp(way.X, -far * 0.5, far * 0.5), math.clamp(way.Y, -far * 0.6, far * 0.5), math.min(way.Z, -far * 0.5)).Unit
		return from + way * math.clamp(far - short, reach * 0.45, reach * most), way
	end
	local palm, way = toward(right, spot + V(0.4, 0.1, 0), BIT, 0.7 + 0.12 * on)
	local driver = CFrame.lookAt(palm + shake * 3, palm + way) * MIDDLE
	local back = smooth((time - WIND) / 0.1) * (1 - smooth((time - ReinforcePose.Done + SLAP) / SLAP))
	local flat = toward(left, spot + V(-0.4, 0.15, 0), 0.05 + back * 0.6, 0.93 - back * 0.25)
	return driver * ReinforcePose.Right, grip(flat, V(-0.12, -1, 0.35), V(1, 0.2, 0.1))
end

return ReinforcePose
