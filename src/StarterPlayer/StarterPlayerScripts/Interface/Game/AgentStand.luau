-- How the agent select Character stands (AgentSelect): at ease, its weight going slowly from one leg to the other over
-- feet that stay where they are, breathing, with its arms loose and its head looking about a little. Worked out for any
-- moment, so it never loops or ends. Studs and radians; the joints are the Character's own Motor6Ds, by the part they move.
local AgentStand = {}

local PERIOD = 5.2 -- seconds from one side to the other and back
local SHIFT = 0.15 -- how far the hips go to each side
local TILT = math.rad(2.6) -- and how far they tip, up on the side that is stood on
local STANCE = math.rad(5) -- each leg, out from straight down
local TOES = math.rad(9) -- each foot, turned out
local SINK = 0.045 -- how far the hips are down from standing straight, so the knees aren't locked
local HIP = 0.3245 -- the hips, out from the middle
local THIGH, SHIN = 1.431, 1.601 -- hip to knee, knee to ankle

local function wave(time: number, period: number, late: number): number
	return math.sin((time - late) * math.pi * 2 / period)
end

-- Every joint's Transform `time` seconds in, by the name of the part it moves.
function AgentStand.pose(time: number): { [string]: CFrame }
	local weight = wave(time, PERIOD, 0) * 0.85 + wave(time, PERIOD * 2.3, 0) * 0.15 -- 1 is all on the right leg
	local after = wave(time, PERIOD, 0.45) -- what hangs from them comes along later
	local breath = wave(time, 3.4, 0)
	local across, down, tilt = SHIFT * weight, -SINK, TILT * weight
	local pose = {
		LowerTorso = CFrame.new(across, down, 0) * CFrame.Angles(0, 0, tilt),
		UpperTorso = CFrame.Angles(math.rad(-0.8 + 0.7 * breath), math.rad(2.2) * after, -tilt * 1.7),
		Head = CFrame.Angles(math.rad(-0.4 * breath), math.rad(5) * wave(time, 8.7, 1), tilt * 0.55),
	}
	for name, side in { Right = 1, Left = -1 } do
		-- the leg from where the hip is now to where the foot always is
		local x = side * (HIP + (THIGH + SHIN) * math.sin(STANCE)) - (across + side * HIP * math.cos(tilt))
		local y = THIGH + SHIN + down + side * HIP * math.sin(tilt)
		local long = math.min(math.sqrt(x * x + y * y), (THIGH + SHIN) * 0.9995)
		local out = math.atan2(x, y)
		local lift = math.acos((THIGH * THIGH + long * long - SHIN * SHIN) / (2 * THIGH * long))
		local bend = math.pi - math.acos((THIGH * THIGH + SHIN * SHIN - long * long) / (2 * THIGH * SHIN))
		local toes = CFrame.Angles(0, -side * TOES, 0)
		pose[name .. "UpperLeg"] = CFrame.Angles(0, 0, out - tilt) * toes * CFrame.Angles(lift, 0, 0)
		pose[name .. "LowerLeg"] = CFrame.Angles(-bend, 0, 0)
		pose[name .. "Foot"] = (CFrame.Angles(0, 0, out) * toes * CFrame.Angles(lift - bend, 0, 0)):Inverse() * toes
		pose[name .. "UpperArm"] = CFrame.Angles(math.rad(-3 + 2.2 * side * after), 0, side * math.rad(9.5 + 0.7 * breath) + math.rad(1.4) * after)
		pose[name .. "LowerArm"] = CFrame.Angles(math.rad(17 + 1.6 * side * after), 0, -side * math.rad(3))
		pose[name .. "Hand"] = CFrame.Angles(math.rad(4), 0, 0)
	end
	return pose
end

-- The joints of `model`, by the name of the part each moves.
function AgentStand.joints(model: Model): { [string]: Motor6D }
	local joints = {}
	for _, part in model:GetChildren() do
		local joint = part:IsA("BasePart") and part:FindFirstChildOfClass("Motor6D")
		if joint and joint.Part1 == part then
			joints[part.Name] = joint
		end
	end
	return joints
end

-- Has them stand as they do `time` seconds in, or, without it, as they were made.
function AgentStand.set(joints: { [string]: Motor6D }, time: number?)
	local pose: { [string]: CFrame } = if time then AgentStand.pose(time) else {}
	for name, joint in joints do
		joint.Transform = pose[name] or CFrame.identity
	end
end

return AgentStand
