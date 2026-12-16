-- Where the left hand goes during a reload, in the space of the gun's body. Used for our own
-- first-person arms (ViewmodelController) and for how everyone else sees it (CharacterPose).
local ReloadPose = {}

-- Swapping a magazine, in fractions of the reload time.
ReloadPose.Grab = 0.15 -- the hand has the magazine
ReloadPose.LetGo = 0.27 -- the old magazine drops
ReloadPose.NewMag = 0.45 -- a fresh one is in the hand, out of sight
ReloadPose.Seated = 0.72 -- and in the gun
local TILT_IN, TILT_OUT = 0.12, 0.86 -- in between, the gun turns its magazine well toward the hand
-- Where the left hand is at each moment (the poses come from magazine()).
local KEYS = {
	{ 0, "grip" },
	{ 0.10, "grab" },
	{ ReloadPose.Grab, "grab" },
	{ ReloadPose.LetGo, "pull" },
	{ 0.42, "pouch" },
	{ 0.62, "below" },
	{ ReloadPose.Seated, "grab" },
	{ 0.76, "slap" },
	{ 0.80, "grab" },
	{ 0.93, "grip" },
	{ 1, "grip" },
}

export type Poses = { [string]: CFrame }

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Turns `cframe` where it stands, by angles (degrees) about the gun body's axes.
local function turned(cframe: CFrame, x: number, y: number, z: number): CFrame
	return CFrame.new(cframe.Position) * CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)) * cframe.Rotation
end

-- The poses for swapping a magazine that sits at `magRest`. At "grab" the hand holds the magazine
-- where it sits in the gun, and it carries a magazine that way afterwards: `held` is where the
-- magazine is, seen from the hand.
function ReloadPose.magazine(leftGrip: CFrame, magRest: CFrame): Poses
	local grab = CFrame.new(magRest.Position + Vector3.new(0, -0.3, 0)) * leftGrip.Rotation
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
	for i = 2, #KEYS do
		local key = KEYS[i]
		if progress <= key[1] then
			local previous = KEYS[i - 1]
			local a = (progress - previous[1]) / math.max(key[1] - previous[1], 1e-3)
			return poses[previous[2]]:Lerp(poses[key[2]], smooth(a))
		end
	end
	return poses.grip
end

-- How far the gun turns toward the hand by then, 0 to 1.
function ReloadPose.magazineTilt(progress: number): number
	return math.min(smooth(progress / TILT_IN), smooth((1 - progress) / (1 - TILT_OUT)))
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
		pouch = turned(push + Vector3.new(-0.6, -1.5, 0.9), -35, 0, 0),
	}
end

-- `alpha` is how far the hand has left the grip (0 to 1) and `cycle` how far through the current
-- shell it is (0 to 1): up from the pouch, push it in, back down.
function ReloadPose.shellHand(poses: Poses, alpha: number, cycle: number): CFrame
	local hand
	if cycle < 0.5 then
		hand = poses.pouch:Lerp(poses.below, smooth(cycle / 0.5))
	elseif cycle < 0.75 then
		hand = poses.below:Lerp(poses.push, smooth((cycle - 0.5) / 0.25))
	else
		hand = poses.push:Lerp(poses.pouch, smooth((cycle - 0.75) / 0.25))
	end
	return poses.grip:Lerp(hand, smooth(alpha))
end

-- Whether there is a shell in the hand at that point.
function ReloadPose.hasShell(cycle: number): boolean
	return cycle < 0.75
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
