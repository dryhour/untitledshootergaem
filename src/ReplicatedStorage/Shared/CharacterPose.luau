-- How everyone's character is posed for other people: the upper body tilts up and down with the
-- player's camera, both hands hold the gun at its RightGrip and LeftGrip attachments, the left hand
-- pulls its slide or bolt back when it is drawn and reloads it (the magazine it carries is ReloadController's), the right arm holds the knife ready and swings it, and the knees
-- bend when crouching so that the feet stay on the floor. On slopes and steps each foot goes where the ground under it is and
-- lies flat on it (poseGround). Planting and defusing the bomb, they lean over it with their
-- hands at work on it. A bullet that hurts them makes the body jerk (flinch).
-- (Your own first-person arms are separate: see ViewmodelController.)
-- It runs on every client, on top of the animations (AnimationController), and on the server, which plays none, so that
-- heads, bodies and crouched legs are there where people see them for bullets to hit.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = script.Parent
local LimbIK = require(Shared:WaitForChild("Utils"):WaitForChild("LimbIK"))
local Ragdoll = require(Shared:WaitForChild("Utils"):WaitForChild("Ragdoll"))
local KnifeSwing = require(Shared:WaitForChild("KnifeSwing"))
local KnifeConfig = require(Shared:WaitForChild("KnifeConfig"))
local BodyGrips = require(Shared:WaitForChild("BodyGrips"))
local RackPose = require(Shared:WaitForChild("RackPose"))
local ReloadPose = require(Shared:WaitForChild("ReloadPose"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local HandPose = require(Shared:WaitForChild("HandPose"))
local ReinforcePose = require(Shared:WaitForChild("ReinforcePose"))
local DefusePose = require(Shared:WaitForChild("DefusePose"))
local PlayerBody: any = if RunService:IsClient() then require(Shared:WaitForChild("PlayerBody")) else nil -- (only clients see it)
local Held = require(Shared:WaitForChild("Held"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local Bots = require(Shared:WaitForChild("Bots"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local byInstance = require(Shared:WaitForChild("Utils"):WaitForChild("byInstance"))

-- On the server no animation plays (PoseService), so joints stay the way they were last put. There, a pose that would come
-- out the same is not worked out again (settled): each takes dozens of new CFrames, for every body in every frame.
local KEEPS = RunService:IsServer()
local SAME_PITCH = 0.002 -- radians up or down that are not worth a new pose there (a head moves by less than 0.01 studs)
local SAME_PACE = 0.01 -- and how much a crouched one's speed may change (paceOf)

local MAX_TILT = math.rad(70)
local TILT_SPEED = 18 -- how quickly the body catches up with the angle the player last sent
local SHELL_TIME = 0.2 -- the left hand going to and from loading shells
local RAISE_TIME = 0.15 -- arms going to and from the gun
local MAX_AHEAD = 1.2 -- studs the right hand goes out at most to make room for a stock
local ARM_LENGTH = 2 -- studs; hold positions below are for arms this long
local AIM_TIME = 0.2 -- bringing the gun up to the eye to aim down its sights, and back
local AIM_SHIFT = Vector3.new(-0.5, 0.35, 0.1) -- how the gun moves then, in studs for ARM_LENGTH arms: X is a share of the hand's own X

-- Swinging the knife (Shared/KnifeSwing says where it goes, seen from the eyes), for arms ARM_LENGTH long.
local KNIFE_FROM = Vector3.new(0.2, 0.95, 0.1) -- where that is seen from, next to the middle of the upper torso
local KNIFE_SCALE = Vector3.new(0.8, 1, 0.75) -- brought in to where this arm can reach
local KNIFE_ELBOW = Vector3.new(0.8, -1, 0.3)
-- Between swings it is held lower than that, clear of the face, the blade tipped ahead.
local KNIFE_LOW, KNIFE_TIP = Vector3.new(0.08, -0.4, 0.05), CFrame.Angles(math.rad(-22), 0, 0)
local KNIFE_TWIST, KNIFE_MIDDLE = math.rad(20), 0.25 -- the body turns this much for each stud the knife is off here
local KNIFE_IN, KNIFE_OUT = 0.07, 0.3 -- seconds the arm takes to go into a swing and back out

-- Throwing a Grapple and being pulled by it: the left arm goes back, then out to the hook, and the legs trail.
local REACH_IN, REACH_OUT = 0.1, 0.25 -- seconds the arm takes to leave what it did, and to go back to it
local REACH_BACK, REACH_THROW = 0.12, 0.1 -- drawing back, and throwing
local REACH_COCKED = Vector3.new(-0.25, 0.75, 0.6) -- which way the arm points, drawn back
local REACH_ELBOW = Vector3.new(-0.8, -1, 0.3)
local LONE_TIME = 0.18 -- seconds the left arm takes from hanging down to loading a gun that is held in one hand, and back
local TRAIL_SPEED = 45 -- studs/second at which the legs trail all the way
local TRAIL = { Left = math.rad(38), Right = math.rad(18) } -- how far back each goes

-- Throwing a grenade or the C4: the right arm comes through from where it was drawn back. We hear of it as it is let go of.
local THROW_IN, THROW_OUT = 0.05, 0.25 -- seconds the arm takes to leave what it did, and to go back to it
local THROW_TIME = 0.24 -- from drawn back to all the way through
local THROW_ELBOW = Vector3.new(0.9, -0.8, 0.3)
local THROW_WAYS = { Vector3.new(0.3, 0.9, 0.35), Vector3.new(0.05, 0.6, -0.8), Vector3.new(-0.45, -0.6, -0.65) } -- which way it points: at first, half way and at last
local LOB_WAYS = { Vector3.new(0.2, -0.85, 0.5), Vector3.new(0.1, -0.6, -0.8), Vector3.new(0, 0.35, -0.95) } -- underhand
local THROW_TWIST = math.rad(22) -- the body turns this far into it

-- Planting and defusing: leaning over the bomb, both hands on it (only the left with a gun in the other).
local WORK_TIME = 0.3 -- seconds to lean down to it, and to come back up
local WORK_LEAN = math.rad(-48)
local WORK_APART = 0.42 -- studs between each hand and the middle of what they work on
local WORK_ELBOW = Vector3.new(0.9, -0.6, 0.5) -- the right one's
local WORK_REACH = 0.96 -- of the arm's length, at most
-- Defusing, the hands are on the defuse kit instead (Shared/DefusePose), held up before the chest.
local KIT_LEAN = math.rad(-20)
local KIT_AT = CFrame.new(-0.05, -0.35, -1.45) * CFrame.Angles(math.rad(50), 0, 0) -- from the upper torso, for arms ARM_LENGTH long
local KIT_LOOK = math.rad(-24) -- the head bows this much more, to look at it
local KIT_ELBOW = Vector3.new(0.7, -1, 0.35) -- the right one's

local JOINTS = { "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist" }

-- Crouching, for a body with legs LEG_LENGTH long. Standing still, one foot goes ahead and the other
-- back onto its toes; on the move the feet follow the walk animation.
local LEG_LENGTH = 3
local STANCE_SPEED = 2 -- studs/second by which the stance is gone
local STEP_HEIGHT = 0.4 -- how high crouched steps are, next to upright ones
local STRIDE = 0.5 -- and how long; longer ones put the back knee on the floor
local FEET = {
	Left = { Offset = Vector3.new(-0.1, 0, -0.6), Heel = 0, Knee = Vector3.new(-0.25, 0.2, -1) },
	Right = { Offset = Vector3.new(0.1, 0, 0.75), Heel = math.rad(40), Knee = Vector3.new(0.35, -0.2, -1) },
}

-- Feet on uneven ground: each is moved by how far the ground under it is above or below the level the body stands at, and
-- turned to lie on it, and the hips sink for the lower one to reach. The server does the same for whoever stands still, so
-- that bullets hit what people see; for those on the move it doesn't, and there clients sink the hips less.
local GROUND_UP, GROUND_DOWN = 1.2, 0.9 -- studs above and below that level the ground is looked for
local GROUND_SPEED, SINK_SPEED = 20, 12 -- how quickly the feet and the hips follow it
local GROUND_TIME = 0.12 -- seconds to go over to it from the air, and back
local GROUND_TILT = math.rad(45) -- the most a foot is turned; steeper than that is a wall to it
local SOLE = 0.35 -- of the foot's length: where its heel and toes are looked under, from its middle
local SWING = 0.5 -- studs over the ground at which a stepping foot is no longer turned to it
local MOST_SINK = 0.45
local MOVING_SINK = 0.4 -- of that, on the move
local TAKING_OFF = 20 -- studs/second up: a jump (running up a slope is slower than that)

-- Flinching when shot, only on clients: the server's body, which bullets hit, stays put, so keep these small or people
-- will aim at a head that isn't there. The hips and chest are knocked away from the bullet, and IK keeps the feet where
-- they stood and the hands part of the way to where they were.
local FLINCH_SPEED, FLINCH_DAMPING = 24, 0.5 -- of the springs: at its furthest after 0.05 s, over after about 0.3 s
local FLINCH_PEAK = 0.546 -- how far a spring damped that much gets, for each unit of push / FLINCH_SPEED
local FLINCH_CHEST = math.rad(7) -- how far it tips over
local FLINCH_TWIST = math.rad(8) -- and turns, hit a stud off its middle
local FLINCH_HEAD = math.rad(14) -- the head snapping back when that is what was hit
local FLINCH_HIPS = 0.1 -- studs the hips are shoved
local FLINCH_MOST = 1.4 -- quick hits add up to no more than this many times one
local FLINCH_HANDS = 0.5 -- how much of the chest's move the hands follow

local CharacterPose = {}

CharacterPose.Attribute = "LookPitch" -- on each character, set by PoseService: radians, up is positive
CharacterPose.CrouchAttribute = "Crouched" -- likewise
CharacterPose.ReachAttribute = "Reaching" -- a point their left arm is held out to (CharacterPose.reach): the hook of a Grapple
CharacterPose.BombCrouchAttribute = "BombCrouch" -- set by BombService while they plant or defuse, crouched over it: the point their hands are at

CharacterPose.WallAttribute = "Reinforcing" -- the spot on the cover being reinforced (PassiveService), while it is
CharacterPose.DefuseAttribute = "Defusing" -- likewise, only for defusing: since when (workspace:GetServerTimeNow())
CharacterPose.PlantAttribute = "Planting" -- and only for planting

-- Either kind of joint (Motor6D or AnimationConstraint), with where it sits on both its parts.
type Joint = {
	instance: any,
	c0: CFrame,
	c1: CFrame,
	c0Turn: CFrame, -- their rotations, and what undoes c1: used every frame, and always the same
	c1Turn: CFrame,
	c1Inverse: CFrame,
	c1TurnInverse: CFrame,
	base: CFrame,
	set: CFrame?,
}
-- How a gun is held. The gun is relative to the upper torso, and the grips to the gun's body.
type Hold = {
	cfg: any,
	joints: { [string]: CFrame }, -- the arm joints that hold it
	aimJoints: { [string]: CFrame }?, -- and with the gun up at the eye, aiming down its sights
	gun: CFrame,
	right: CFrame,
	left: CFrame, -- slid back to where the arm can reach
	arms: { [string]: LimbIK.Limb },
	poles: { [string]: Vector3 },
	magazine: ReloadPose.Poses?,
	shells: ReloadPose.Poses?,
	rack: RackPose.Poses?,
	rackTurn: CFrame,
	loadNear: Vector3, -- how much closer the gun comes for the left hand to reach what it does in a reload
	rackNear: Vector3, -- and in drawing it
	rackAt: Attachment?,
}
-- Springs, all as seen from the root part. The turns are an axis times an angle.
type Flinch = { chest: any, head: any, hips: any }
type Sole = { lift: number, up: Vector3 } -- how far to move a foot up, and the way the ground there faces (from the root part)
type Rig = {
	joints: { [string]: Joint },
	root: BasePart,
	hand: BasePart, -- the right one
	humanoid: Humanoid,
	size: Vector3,
	footSize: Vector3,
	gripR: Vector3,
	gripL: Vector3,
	pitch: number,
	raised: number, -- 0 arms as animated, 1 on the gun
	aimAlpha: number, -- 0 gun at the hip, 1 up at the eye, aiming
	tool: Instance?, -- the copy of the tool in its hand (Shared/Held)
	hold: Hold?,
	reloading: boolean,
	reloadStart: number?, -- os.clock(); nil once the magazine is swapped
	shellCycle: number, -- and how far through the current one, 0 to 1
	shellAlpha: number, -- how far the left hand is into loading shells
	lone: number, -- how far the left arm has come up to load a gun held in the right hand alone, 0 to 1
	knife: KnifeSwing.Swinger?, -- once they have swung one
	ready: number, -- 0 arm as animated, 1 holding the knife up before them
	swinging: number, -- 0 body as it is, 1 following the swing
	stance: number,
	drop: number, -- how far crouching has lowered the body, studs
	flinch: Flinch?, -- while they jerk from being shot
	reach: { at: Vector3, since: number }?, -- what the left arm is held out to
	reaching: number, -- 0 arm as it was, 1 held out
	work: { at: Vector3, since: number, kit: boolean, wall: boolean }?, -- the bomb they are planting or defusing (with the kit), or cover they reinforce
	working: number, -- 0 as they were, 1 leaning over it
	throw: { at: number, lob: boolean }?, -- the throw their right arm is making (os.clock())
	throwing: number, -- 0 arm as it was, 1 following the throw
	placing: { at: Vector3, ends: number }?, -- what they have just put on the floor
	trailing: number, -- 0 legs as animated, 1 streaming out behind them
	-- the pose the joints were left in, where they keep it (KEEPS); nil or false: to be worked out again
	keptPitch: number?,
	keptArms: boolean?,
	keptHold: Hold?,
	keptRaised: number?,
	keptAim: number?,
	keptReady: number?,
	keptKnife: KnifeSwing.Swinger?,
	keptLegs: boolean?,
	keptDrop: number?,
	keptPace: number?,
	below: RaycastParams?, -- for finding the floor under it
	-- on uneven ground (poseGround)
	ground: RaycastParams?,
	grounded: number, -- 0 in the air, 1 on the ground
	soles: { [string]: Sole },
	sunk: number, -- how far the hips are down, studs
	level: { floor: number, limbs: { [string]: CFrame } }?, -- our own legs as they last were on the ground, but for what it did to them (CharacterPose.aloft)
	keptAt: CFrame?, -- where it stood when that was last worked out; nil: it wasn't
}
local rigs: { [Model]: Rig } = byInstance()

local function newJoint(instance: any, c0: CFrame, c1: CFrame): Joint
	return {
		instance = instance,
		c0 = c0,
		c1 = c1,
		c0Turn = c0.Rotation,
		c1Turn = c1.Rotation,
		c1Inverse = c1:Inverse(),
		c1TurnInverse = c1.Rotation:Inverse(),
		base = CFrame.identity,
	}
end

local function findJoint(character: Model, part: string, name: string): Joint?
	local parent = character:FindFirstChild(part)
	for _, child in if parent then parent:GetChildren() else {} do
		if child.Name == name then
			if child:IsA("Motor6D") then
				return newJoint(child, child.C0, child.C1)
			elseif child:IsA("AnimationConstraint") and child.Attachment0 and child.Attachment1 then
				return newJoint(child, child.Attachment0.CFrame, child.Attachment1.CFrame)
			end
		end
	end
	return nil
end

-- Returns nil while the character is still loading, and for R6.
local function buildRig(character: Model): Rig?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = character:FindFirstChild("UpperTorso")
	local rightHand, leftHand = character:FindFirstChild("RightHand"), character:FindFirstChild("LeftHand")
	local gripR = rightHand and rightHand:FindFirstChild("RightGripAttachment")
	local gripL = leftHand and leftHand:FindFirstChild("LeftGripAttachment")
	if not (root and humanoid and torso and gripR and gripL) then
		return nil
	end
	local joints: { [string]: Joint } = {}
	for name, part in
		{
			Root = "LowerTorso",
			Waist = "UpperTorso",
			Neck = "Head",
			RightShoulder = "RightUpperArm",
			RightElbow = "RightLowerArm",
			RightWrist = "RightHand",
			LeftShoulder = "LeftUpperArm",
			LeftElbow = "LeftLowerArm",
			LeftWrist = "LeftHand",
			RightHip = "RightUpperLeg",
			RightKnee = "RightLowerLeg",
			RightAnkle = "RightFoot",
			LeftHip = "LeftUpperLeg",
			LeftKnee = "LeftLowerLeg",
			LeftAnkle = "LeftFoot",
		}
	do
		local joint = findJoint(character, part, name)
		if not joint then
			return nil
		end
		joints[name] = joint
	end
	return {
		joints = joints,
		root = root :: BasePart,
		hand = rightHand :: BasePart,
		humanoid = humanoid,
		size = (torso :: BasePart).Size,
		footSize = (character:FindFirstChild("LeftFoot") :: BasePart).Size,
		gripR = (gripR :: Attachment).Position,
		gripL = (gripL :: Attachment).Position,
		pitch = 0,
		raised = 0,
		aimAlpha = 0,
		reloading = false,
		shellAlpha = 0,
		lone = 0,
		shellCycle = 0,
		knife = nil,
		ready = 0,
		swinging = 0,
		stance = 0,
		drop = 0,
		reaching = 0,
		working = 0,
		throwing = 0,
		trailing = 0,
		grounded = 0,
		soles = { Left = { lift = 0, up = Vector3.yAxis }, Right = { lift = 0, up = Vector3.yAxis } },
		sunk = 0,
	}
end

local function limbOf(shoulder: Joint, elbow: Joint, wrist: Joint): LimbIK.Limb
	return {
		shoulderA = shoulder.c1.Position,
		elbowA = elbow.c0.Position,
		elbowB = elbow.c1.Position,
		wristB = wrist.c0.Position,
		wristC = wrist.c1.Position,
		upperLength = (elbow.c0.Position - shoulder.c1.Position).Magnitude,
		lowerLength = (wrist.c0.Position - elbow.c1.Position).Magnitude,
	}
end

local function armOf(rig: Rig, side: string): LimbIK.Limb
	return limbOf(rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"])
end

-- How far the left hand at `hand` is past what its arm reaches, as the way it would have to come back.
local function tooFar(rig: Rig, arm: LimbIK.Limb, hand: CFrame): Vector3
	local away = hand * arm.wristC - rig.joints.LeftShoulder.c0.Position
	return away.Unit * math.max(away.Magnitude - (arm.upperLength + arm.lowerLength) * 0.99, 0)
end

-- `gun` turned by `turn` about the right hand.
local function turnedGun(hold: Hold, turn: CFrame): CFrame
	local pivot = CFrame.new(hold.right.Position)
	return hold.gun * pivot * turn * pivot:Inverse()
end

-- How far the gun has to come in, turned by `turn`, for the left hand to get to all of `places` on it.
local function bringIn(rig: Rig, hold: Hold, turn: CFrame, places: { CFrame }): Vector3
	local gun = turnedGun(hold, turn)
	local moved = Vector3.zero
	for _ = 1, 4 do
		for _, place in places do
			moved -= tooFar(rig, hold.arms.Left, (gun + moved) * place * CFrame.new(-rig.gripL))
		end
	end
	return moved
end

-- The arm joints that put the hands on a gun at `gun`, the left one at `left` on it.
local function armJoints(rig: Rig, hold: Hold, gun: CFrame, left: CFrame): { [string]: CFrame }
	local joints: { [string]: CFrame } = {}
	for side, hand in
		{
			Right = gun * hold.right * CFrame.new(-rig.gripR),
			Left = gun * left * CFrame.new(-rig.gripL),
		}
	do
		if side == "Left" then
			hand -= tooFar(rig, hold.arms.Left, hand) -- rather than the arm coming off the shoulder
		end
		local shoulder, elbow, wrist = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
		local upper, lower = LimbIK.solve(hold.arms[side], hand, shoulder.c0.Position, hold.poles[side])
		joints[side .. "Shoulder"] = shoulder.c0:Inverse() * upper * shoulder.c1
		joints[side .. "Elbow"] = (upper * elbow.c0):Inverse() * lower * elbow.c1
		joints[side .. "Wrist"] = (lower * wrist.c0):Inverse() * hand * wrist.c1
	end
	return joints
end

local BOTH_HANDS = Vector3.new(0.08, 0.35, -1.5) -- BodyHold's RightHand while aiming one that only then is in both (AimBothHands)

-- Works out how to hold `tool`. All of it is relative to the upper torso, so it stays
-- the same however the body tilts and only has to be done once per gun.
local function holdGun(rig: Rig, tool: Instance): (Hold?, number)
	local cfg = GunConfig[tool:GetAttribute("GunType")]
	local body = tool:FindFirstChild("gun") :: BasePart?
	local right = body and body:FindFirstChild("RightGrip") :: Attachment?
	local left = body and body:FindFirstChild("LeftGrip") :: Attachment?
	if not cfg or not body or not right or not left then
		return nil, 0
	end
	local hold = cfg.BodyHold
	local stance = math.rad(hold.Stance)
	local aim = CFrame.Angles(0, stance, 0) -- straight ahead, seen from the turned torso

	local armR, armL = armOf(rig, "Right"), armOf(rig, "Left")
	local scale = (armR.upperLength + armR.lowerLength) / ARM_LENGTH
	local at: Vector3 = hold.RightHand
	local stock = body.Size.Z / 2 - right.Position.Z -- how far the gun goes on behind the hand
	at = Vector3.new(at.X, at.Y, math.min(at.Z, math.max(hold.Stock - stock, -MAX_AHEAD)))
	local gun = aim * CFrame.new(at * scale) * CFrame.new(-right.Position)
	local aimAt = if cfg.OneHanded and cfg.AimBothHands then BOTH_HANDS else at
	local aimGun = CFrame.new(Vector3.new(aimAt.X * AIM_SHIFT.X, AIM_SHIFT.Y, AIM_SHIFT.Z) * scale) * aim * CFrame.new(aimAt * scale) * CFrame.new(-right.Position)

	-- the left hand slides back along the gun until the arm can reach
	local shoulderL = rig.joints.LeftShoulder.c0.Position
	local reach = (armL.upperLength + armL.lowerLength) * 0.98
	local grip = left.CFrame
	for slide = 0, 1, 0.05 do
		grip = left.CFrame.Rotation + left.Position:Lerp(right.Position, slide)
		local handL = (if aimAt == at then gun else aimGun) * grip * CFrame.new(-rig.gripL)
		if (handL * armL.wristC - shoulderL).Magnitude <= reach then
			break
		end
	end

	-- and both lie on the gun itself, a little off those points
	local held = right.CFrame
	local fitted = BodyGrips.of(tool)
	if fitted then
		held *= HandPose.place(fitted.RightAt)
		grip *= HandPose.place(fitted.LeftAt)
	end
	local aimGrip = grip
	if cfg.OneHanded then -- beside the body, where it comes from to load it
		local down = (armL.upperLength + armL.lowerLength) * 0.9
		grip = gun:Inverse() * CFrame.new(shoulderL + Vector3.new(-0.15, -down, -0.15)) * CFrame.new(rig.gripL)
		aimGrip = if cfg.AimBothHands then aimGrip else grip
	end

	local mag = tool:FindFirstChild("Mag") :: BasePart?
	local rack = body:FindFirstChild("Rack") :: Attachment?
	local raised = not RackPose.byHand(tool)
	local result: Hold = {
		cfg = cfg,
		joints = {},
		gun = gun,
		right = held,
		left = grip,
		arms = { Right = armR, Left = armL },
		poles = { Right = aim:VectorToWorldSpace(hold.RightElbow), Left = aim:VectorToWorldSpace(hold.LeftElbow) },
		magazine = if mag and not cfg.ShellTime
			then ReloadPose.magazine(grip, body.CFrame:ToObjectSpace(mag.CFrame), { Gun = tool:GetAttribute("GunType") :: string?, Size = mag.Size })
			else nil,
		shells = if cfg.ShellTime then ReloadPose.shells(grip, held, tool:GetAttribute("GunType") :: string?) else nil,
		rack = if cfg.OneHanded then nil else RackPose.poses(grip, rack, held, raised),
		rackTurn = RackPose.turned(rack, raised),
		rackAt = rack,
		loadNear = Vector3.zero,
		rackNear = Vector3.zero,
	}
	local loading = if result.magazine then { result.magazine.grab, result.magazine.slap } elseif result.shells then { result.shells.push } else {}
	result.loadNear = bringIn(rig, result, cfg.ReloadTilt.Rotation, loading)
	if result.rack then
		result.rackNear = bringIn(rig, result, result.rackTurn.Rotation, { result.rack.grab, result.rack.back })
	end
	result.joints = armJoints(rig, result, gun, grip)
	result.aimJoints = armJoints(rig, result, aimGun, aimGrip)
	return result, stance
end

-- The arm joints holding the gun (or `from`, those of loading it), with it brought up to the eye as far as the player is
-- aiming.
local function steady(rig: Rig, hold: Hold, from: { [string]: CFrame }?): { [string]: CFrame }
	local up = hold.aimJoints
	local alpha = rig.aimAlpha
	local joints = from or hold.joints
	if not up or alpha <= 0 then
		return joints
	end
	alpha = alpha * alpha * (3 - 2 * alpha)
	local blended: { [string]: CFrame } = {}
	for name, joint in joints do
		blended[name] = joint:Lerp(up[name], alpha)
	end
	return blended
end

-- The arm joints right now: on the gun, or part of the way through drawing it or a reload. Everyone times it from
-- when they see the gun's Reloading attribute go on. The left hand's fingers go along with it on the new bodies, which
-- only clients see.
local function holdJoints(rig: Rig, hold: Hold, dt: number): { [string]: CFrame }
	local body = rig.root.Parent :: Instance
	local grip = if RunService:IsClient() then PlayerBody.grip(body, "Left") else nil
	local fingers: HandPose.Pose? = nil
	local cfg = hold.cfg
	if grip and cfg.OneHanded then
		grip = HandPose.roll(HandPose.Poses.Relaxed, grip, if cfg.AimBothHands then rig.aimAlpha else 0) -- (not the way it would be on the gun)
		fingers = grip
	end
	local now = os.clock()
	local reloading = rig.tool ~= nil and rig.tool:GetAttribute("Reloading") == true
	if reloading and not rig.reloading then
		rig.reloadStart = now
	end
	rig.reloading = reloading

	local left, tilt = nil, 0
	local elapsed = now - (rig.reloadStart or now)
	if hold.shells then
		rig.shellAlpha = math.clamp(rig.shellAlpha + (if reloading then dt else -dt) / SHELL_TIME, 0, 1)
		if rig.shellAlpha > 0 then
			tilt = rig.shellAlpha
			if reloading then
				rig.shellCycle = math.max(elapsed - cfg.ShellStart, 0) / cfg.ShellTime % 1
			end
			left = ReloadPose.shellHand(hold.shells, tilt, rig.shellCycle)
			fingers = grip and ReloadPose.shellFingers(grip, tilt, rig.shellCycle, hold.shells)
		end
	elseif rig.reloadStart then
		local progress = elapsed / cfg.ReloadTime
		if progress < 1 then
			tilt = ReloadPose.magazineTilt(progress)
			left = if hold.magazine then ReloadPose.magazineHand(hold.magazine, progress) else hold.left
			fingers = grip and hold.magazine and ReloadPose.magazineFingers(grip, progress, hold.magazine)
		else
			rig.reloadStart = nil
		end
	end
	rig.lone = math.clamp(rig.lone + (if left then dt else -dt) / LONE_TIME, 0, 1)
	local turned, near = cfg.ReloadTilt.Rotation, hold.loadNear
	local drawing = if hold.rack and not left then RackPose.progress(rig.tool) else nil
	if hold.rack and drawing then
		local raised = hold.rack.raised ~= nil
		left, tilt, turned = RackPose.hand(hold.rack, drawing), RackPose.tilt(drawing, raised), hold.rackTurn.Rotation
		near = hold.rackNear
		-- (the right hand stays put as a lever swings: the gun is welded to it, and would swing along)
		fingers = grip and RackPose.fingers(hold.rackAt, grip, drawing, raised)
	end
	if grip then
		PlayerBody.bend(body, "Left", fingers)
	end
	if not left then
		return steady(rig, hold)
	end
	-- the gun turns about the right hand, and comes in as far as the left one needs
	return steady(rig, hold, armJoints(rig, hold, turnedGun(hold, CFrame.identity:Lerp(turned, tilt)) + near * tilt, left))
end

-- The right arm's joints with the knife where the swing has it (at rest: held ready), and how far that turns the body
-- (radians, to the left).
local function knifeJoints(rig: Rig, knife: KnifeSwing.Swinger): ({ [string]: CFrame }?, number)
	local grip = rig.hand:FindFirstChild("RightGrip") -- what Roblox holds the tool in the hand with
	if not grip or not grip:IsA("JointInstance") then
		return nil, 0
	end
	local pose = KnifeSwing.step(knife, false)
	local seen = KnifeSwing.blade(pose, knife.style)
	local arm = armOf(rig, "Right")
	local scale = (arm.upperLength + arm.lowerLength) / ARM_LENGTH
	local low = 1 - rig.swinging * rig.swinging * (3 - 2 * rig.swinging)
	local at = CFrame.new((KNIFE_FROM + seen.Position * KNIFE_SCALE + KNIFE_LOW * low) * scale) * CFrame.identity:Lerp(KNIFE_TIP, low) * seen.Rotation
	local hand = at * grip.C1 * grip.C0:Inverse()
	local shoulder, elbow, wrist = rig.joints.RightShoulder, rig.joints.RightElbow, rig.joints.RightWrist
	local upper, lower = LimbIK.solve(arm, hand, shoulder.c0.Position, KNIFE_ELBOW)
	return {
		RightShoulder = shoulder.c0:Inverse() * upper * shoulder.c1,
		RightElbow = (upper * elbow.c0):Inverse() * lower * elbow.c1,
		RightWrist = (lower * wrist.c0):Inverse() * hand * wrist.c1,
	}, (KNIFE_MIDDLE - pose[1]) * KNIFE_TWIST
end

-- The left arm's joints with it held out to `reach.at`. `torso`: how the upper torso is turned, from the root part.
local function reachJoints(rig: Rig, reach: { at: Vector3, since: number }, torso: CFrame): { [string]: CFrame }
	local arm = armOf(rig, "Left")
	local shoulder, elbow, wrist = rig.joints.LeftShoulder, rig.joints.LeftElbow, rig.joints.LeftWrist
	local from = shoulder.c0.Position
	local seen = rig.root.CFrame:PointToObjectSpace(reach.at) - Vector3.yAxis * rig.size.Y / 2
	local way = torso:Inverse() * seen - from
	way = if way.Magnitude > 0.5 then way.Unit else -Vector3.zAxis
	way = Vector3.new(math.min(way.X, 0.5), way.Y, math.min(way.Z, 0.2)).Unit -- not through their own chest
	local t = math.clamp((os.clock() - reach.since - REACH_BACK) / REACH_THROW, 0, 1)
	way = REACH_COCKED:Lerp(way, math.sin(t * math.pi / 2)).Unit
	local up = -way -- the hand's fingers point along its -Y
	local side = up:Cross(if math.abs(up.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis).Unit
	local turned = CFrame.fromMatrix(Vector3.zero, side, up)
	local length = (arm.upperLength + arm.lowerLength) * (0.7 + 0.27 * t)
	local hand = turned + (from + way * length - turned * arm.wristC)
	local upper, lower = LimbIK.solve(arm, hand, from, REACH_ELBOW)
	return {
		LeftShoulder = shoulder.c0:Inverse() * upper * shoulder.c1,
		LeftElbow = (upper * elbow.c0):Inverse() * lower * elbow.c1,
		LeftWrist = (lower * wrist.c0):Inverse() * hand * wrist.c1,
	}
end

-- The right arm's joints `since` seconds into a throw. `torso`: as in reachJoints.
local function throwJoints(rig: Rig, since: number, lob: boolean, torso: CFrame): { [string]: CFrame }
	local arm = armOf(rig, "Right")
	local shoulder, elbow, wrist = rig.joints.RightShoulder, rig.joints.RightElbow, rig.joints.RightWrist
	local from = shoulder.c0.Position
	local ways = if lob then LOB_WAYS else THROW_WAYS
	local t = math.sin(math.clamp(since / THROW_TIME, 0, 1) * math.pi / 2)
	local way = ways[1]:Lerp(ways[2], t):Lerp(ways[2]:Lerp(ways[3], t), t).Unit
	local up = -way -- the hand's fingers point along its -Y
	local side = up:Cross(if math.abs(up.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis).Unit
	local turned = CFrame.fromMatrix(Vector3.zero, side, up)
	local length = (arm.upperLength + arm.lowerLength) * (0.75 + 0.2 * math.sin(t * math.pi))
	local hand = turned + (from + way * length - turned * arm.wristC)
	local upper, lower = LimbIK.solve(arm, hand, from, THROW_ELBOW)
	return {
		RightShoulder = shoulder.c0:Inverse() * upper * shoulder.c1,
		RightElbow = (upper * elbow.c0):Inverse() * lower * elbow.c1,
		RightWrist = (lower * wrist.c0):Inverse() * hand * wrist.c1,
	}
end

-- The arm joints with the hands at the bomb, busy with it. `torso`: as in reachJoints. `both`: or the left hand only.
local function workJoints(rig: Rig, work: { at: Vector3, since: number }, torso: CFrame, both: boolean): { [string]: CFrame }
	local joints: { [string]: CFrame } = {}
	local seen = rig.root.CFrame:PointToObjectSpace(work.at) - Vector3.yAxis * rig.size.Y / 2
	local time = os.clock() - work.since
	for side, sign in { Right = 1, Left = -1 } do
		if side == "Right" and not both then
			continue
		end
		local arm = armOf(rig, side)
		local shoulder, elbow, wrist = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
		local from = shoulder.c0.Position
		-- the hands take turns: one steadies while the other fiddles
		local beat = math.sin(time * 5 + (if sign > 0 then 0 else math.pi))
		local fiddle = Vector3.new(math.sin(time * 11 + sign) * 0.05, math.max(beat, 0) * 0.14, math.cos(time * 9 + sign) * 0.05)
		local way = torso:Inverse() * (seen + Vector3.new(sign * WORK_APART, 0, 0) + fiddle) - from
		local length = math.clamp(way.Magnitude, 0.5, (arm.upperLength + arm.lowerLength) * WORK_REACH)
		way = if way.Magnitude > 0.1 then way.Unit else -Vector3.yAxis
		local up = -way -- the hand's fingers point along its -Y
		local across = up:Cross(if math.abs(up.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis).Unit
		local turned = CFrame.fromMatrix(Vector3.zero, across, up)
		local hand = turned + (from + way * length - turned * arm.wristC)
		local upper, lower = LimbIK.solve(arm, hand, from, WORK_ELBOW * Vector3.new(sign, 1, 1))
		joints[side .. "Shoulder"] = shoulder.c0:Inverse() * upper * shoulder.c1
		joints[side .. "Elbow"] = (upper * elbow.c0):Inverse() * lower * elbow.c1
		joints[side .. "Wrist"] = (lower * wrist.c0):Inverse() * hand * wrist.c1
	end
	return joints
end

-- The arm joints reinforcing cover: the driver in the right hand, the left one flat on the steel (Shared/ReinforcePose).
local function wallJoints(rig: Rig, work: { at: Vector3, since: number }, torso: CFrame): { [string]: CFrame }
	local joints: { [string]: CFrame } = {}
	local seen = torso:Inverse() * (rig.root.CFrame:PointToObjectSpace(work.at) - Vector3.yAxis * rig.size.Y / 2)
	local arm = armOf(rig, "Right")
	local from = { Right = rig.joints.RightShoulder.c0.Position, Left = rig.joints.LeftShoulder.c0.Position }
	local places = {}
	places.Right, places.Left = ReinforcePose.wall(os.clock() - work.since, seen, from.Right, from.Left, arm.upperLength + arm.lowerLength)
	for side, sign in { Right = 1, Left = -1 } do
		arm = armOf(rig, side)
		local shoulder, elbow, wrist = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
		local hand = places[side] * CFrame.new(-(if sign > 0 then rig.gripR else rig.gripL))
		local upper, lower = LimbIK.solve(arm, hand, from[side], WORK_ELBOW * Vector3.new(sign, 1, 1))
		joints[side .. "Shoulder"] = shoulder.c0:Inverse() * upper * shoulder.c1
		joints[side .. "Elbow"] = (upper * elbow.c0):Inverse() * lower * elbow.c1
		joints[side .. "Wrist"] = (lower * wrist.c0):Inverse() * hand * wrist.c1
	end
	return joints
end

-- The arm joints with the defuse kit in the left hand and the right one typing on it. It goes along with the upper torso.
local function kitJoints(rig: Rig, since: number): { [string]: CFrame }
	local joints: { [string]: CFrame } = {}
	local typing = DefusePose.typing(os.clock() - since, 1)
	for side, sign in { Right = 1, Left = -1 } do
		local arm = armOf(rig, side)
		local shoulder, elbow, wrist = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
		local kit = KIT_AT + KIT_AT.Position * ((arm.upperLength + arm.lowerLength) / ARM_LENGTH - 1)
		local hand = kit * (if sign > 0 then typing else DefusePose.Left) * CFrame.new(-(if sign > 0 then rig.gripR else rig.gripL))
		local upper, lower = LimbIK.solve(arm, hand, shoulder.c0.Position, KIT_ELBOW * Vector3.new(sign, 1, 1))
		joints[side .. "Shoulder"] = shoulder.c0:Inverse() * upper * shoulder.c1
		joints[side .. "Elbow"] = (upper * elbow.c0):Inverse() * lower * elbow.c1
		joints[side .. "Wrist"] = (lower * wrist.c0):Inverse() * hand * wrist.c1
	end
	return joints
end

-- The joint as the animations left it. They don't always run (far away, say), and then it still
-- holds what we set last time, which must not be added to again.
local function animated(joint: Joint): CFrame
	local current = joint.instance.Transform
	if current ~= joint.set then
		joint.base = current
	end
	return joint.base
end

local function set(joint: Joint, transform: CFrame)
	joint.instance.Transform = transform
	joint.set = joint.instance.Transform
end

-- How far crouching has lowered the body. Whoever moves the character has it in the Drop attribute;
-- everyone else knows only that it crouches, and hears so before they see the body come down. So on
-- the ground they go by the height of the body, and in the air they time it.
local function currentDrop(character: Model, rig: Rig, dt: number): number
	local known = rig.root:GetAttribute("Drop") :: number?
	if known then
		return known
	end
	local crouched = character:GetAttribute(CharacterPose.CrouchAttribute) == true
		or character:GetAttribute(CharacterPose.BombCrouchAttribute) ~= nil
	if not crouched and rig.drop <= 0 then
		return 0
	end
	local params = rig.below
	if not params then
		params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		params.RespectCanCollide = true
		rig.below = params
	end
	local standing = rig.humanoid.HipHeight + rig.root.Size.Y / 2
	local floor = workspace:Raycast(rig.root.Position, Vector3.new(0, -standing - 0.3, 0), params)
	if floor then
		local lowered = math.clamp(standing - floor.Distance, 0, MovementConfig.CrouchDrop)
		return if crouched then math.max(rig.drop, lowered) else math.min(rig.drop, lowered)
	end
	local goal = if crouched then MovementConfig.CrouchDrop else 0
	local step = MovementConfig.CrouchRate * dt
	return rig.drop + math.clamp(goal - rig.drop, -step, step)
end

-- How fast it goes along the ground, 0 to 1: at 1 the legs are no longer in the crouching stance.
local function paceOf(rig: Rig): number
	local velocity = rig.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	return math.clamp(velocity.Magnitude / STANCE_SPEED, 0, 1)
end

-- How high the floor it stands on is, from the root part. (Whoever moves the character has HipHeight lowered already.)
local function floorOf(rig: Rig): number
	local hipHeight = rig.humanoid.HipHeight + (if rig.root:GetAttribute("Drop") then rig.drop else 0)
	return rig.drop - hipHeight - rig.root.Size.Y / 2
end

-- How far the lowest corner of a foot is above `floor`.
local function clearance(rig: Rig, foot: CFrame, floor: number): number
	local half = rig.footSize / 2
	return foot.Y - math.abs(foot.RightVector.Y) * half.X - math.abs(foot.UpVector.Y) * half.Y - math.abs(foot.LookVector.Y) * half.Z - floor
end

-- The body has come down by `rig.drop`, so each foot goes up by as much, to where it would be standing.
local function poseLegs(rig: Rig)
	local joints = rig.joints
	local bent = math.clamp(rig.drop / MovementConfig.CrouchDrop, 0, 1)
	local still = bent * (1 - paceOf(rig))
	local hips = joints.Root.c0 * joints.Root.instance.Transform * joints.Root.c1Inverse -- from the root part

	local floor = floorOf(rig)

	for side, stand in FEET do
		local hip, knee, ankle = joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"]
		local hipBase, kneeBase, ankleBase = animated(hip), animated(knee), animated(ankle)
		if bent <= 0 then
			set(hip, hipBase)
			set(knee, kneeBase)
			set(ankle, ankleBase)
			continue
		end
		local leg = limbOf(hip, knee, ankle)
		local scale = (leg.upperLength + leg.lowerLength) / LEG_LENGTH

		-- where the animation has the foot, then raised and moved into the stance
		local foot = hips * hip.c0 * hipBase * hip.c1Inverse
		foot = foot * knee.c0 * kneeBase * knee.c1Inverse
		foot = foot * ankle.c0 * ankleBase * ankle.c1Inverse
		local hipAt = hips * hip.c0.Position
		local shorter = (hipAt.Z - foot.Z) * (1 - STRIDE) * bent
		foot += Vector3.new(0, rig.drop, shorter) + stand.Offset * scale * still
		local toes = CFrame.new(0, -rig.footSize.Y / 2, -rig.footSize.Z / 2)
		foot = foot * toes * CFrame.Angles(-stand.Heel * still, 0, 0) * toes:Inverse()

		-- lower steps, but never through the floor
		local above = clearance(rig, foot, floor)
		foot -= Vector3.yAxis * (if above < 0 then above else above * (1 - STEP_HEIGHT) * bent)

		local upper, lower = LimbIK.solve(leg, foot, hipAt, stand.Knee, true)
		local blend = math.min(bent * 4, 1) -- eases out of the animated pose
		set(hip, hipBase:Lerp((hips * hip.c0):Inverse() * upper * hip.c1, blend))
		set(knee, kneeBase:Lerp((upper * knee.c0):Inverse() * lower * knee.c1, blend))
		set(ankle, ankleBase:Lerp((lower * ankle.c0):Inverse() * foot * ankle.c1, blend))
	end
end

local function turnOf(turn: Vector3): CFrame
	local angle = turn.Magnitude
	return if angle > 1e-5 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
end

-- Where the part a joint holds is, with the part it hangs from at `parent`.
local function placed(parent: CFrame, joint: Joint): CFrame
	return parent * joint.c0 * joint.instance.Transform * joint.c1Inverse
end

-- Turns the part a joint holds about that joint, by `turn` as seen from the root part.
local function turnJoint(parent: CFrame, joint: Joint, turn: CFrame)
	local frame = (parent * joint.c0).Rotation
	set(joint, frame:Inverse() * turn * frame * joint.instance.Transform)
end

-- Bends a limb, whose parts are at `upper`, `lower` and `last`, so that its end goes to `target`, with its top moved from `from`
-- to `to`. It is solved for both and only the difference is added, so the limb keeps its own pose.
local function rebend(limb: LimbIK.Limb, upper: CFrame, lower: CFrame, last: CFrame, target: CFrame, from: Vector3, to: Vector3, isLeg: boolean): (CFrame, CFrame)
	-- it goes on bending the way it does; a straight one has knees go forwards and elbows back
	local along = (last * limb.wristC - from).Unit
	local out = upper * limb.elbowA - from
	local pole = out - along * out:Dot(along) + Vector3.new(0, 0, if isLeg then -0.1 else 0.1)
	local upperWas, lowerWas = LimbIK.solve(limb, last, from, pole, isLeg)
	local upperNow, lowerNow = LimbIK.solve(limb, target, to, pole, isLeg)
	return upperNow * upperWas:Inverse() * upper, lowerNow * lowerWas:Inverse() * lower
end

-- Bends a posed limb so that its end goes from where it is to `goal(where it is)`, with what it hangs from moved from
-- `before` to `after`.
local function carryLimb(before: CFrame, after: CFrame, top: Joint, middle: Joint, tip: Joint, goal: (CFrame) -> CFrame, isLeg: boolean)
	local upper = placed(before, top)
	local lower = placed(upper, middle)
	local last = placed(lower, tip)
	local target = goal(last)

	upper, lower = rebend(limbOf(top, middle, tip), upper, lower, last, target, (before * top.c0).Position, (after * top.c0).Position, isLeg)

	set(top, (after * top.c0):Inverse() * upper * top.c1)
	set(middle, (upper * middle.c0):Inverse() * lower * middle.c1)
	set(tip, (lower * tip.c0):Inverse() * target * tip.c1)
end

-- The ground under a foot (from the root part, as all this is): how far above `floor` it is, and which way it faces. Looked for
-- under the heel and the toes, and the higher of the two holds it, so that a foot over the edge of a step stays level on it.
local function groundUnder(rig: Rig, params: RaycastParams, foot: CFrame, floor: number): (number, Vector3)
	local at = rig.root.CFrame
	local middle = foot * Vector3.new(0, -rig.footSize.Y / 2, 0)
	local height, up = -math.huge, Vector3.yAxis
	for _, along in { -SOLE, SOLE } do
		local point = foot * Vector3.new(0, 0, along * rig.footSize.Z)
		local from = at * Vector3.new(point.X, floor + GROUND_UP, point.Z)
		local hit = workspace:Raycast(from, Vector3.yAxis * -(GROUND_UP + GROUND_DOWN), params)
		if hit then
			local place, normal = at:PointToObjectSpace(hit.Position), at:VectorToObjectSpace(hit.Normal)
			if normal.Y < math.cos(GROUND_TILT) then
				normal = Vector3.yAxis
			end
			-- how high that surface is under the middle of the foot
			local there = place.Y + (normal.X * (place.X - middle.X) + normal.Z * (place.Z - middle.Z)) / normal.Y
			if there > height then
				height, up = there, normal
			end
		end
	end
	if height == -math.huge then
		return 0, Vector3.yAxis -- over an edge: it stays where it is
	end
	return math.clamp(height - floor, -GROUND_DOWN, GROUND_UP), up
end

-- A foot moved up by `lift` and turned about its sole to lie on ground that faces `up`, `flat` of the way (0 to 1).
local function stood(rig: Rig, foot: CFrame, lift: number, up: Vector3, flat: number): CFrame
	local turn = Vector3.yAxis:Cross(up)
	local tilt = turnOf(if turn.Magnitude > 1e-4 then turn.Unit * math.acos(math.clamp(up.Y, -1, 1)) * flat else Vector3.zero)
	local under = foot * Vector3.new(0, -rig.footSize.Y / 2, 0)
	return CFrame.new(under + Vector3.yAxis * lift) * tilt * CFrame.new(-under) * foot
end

-- Puts the feet of a posed body on the ground that is really there. `pace`: how fast it goes (paceOf).
local function poseGround(character: Model, rig: Rig, pace: number, dt: number)
	local params = rig.ground
	if not params then
		params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		params.CollisionGroup = "Bullets" -- (CharacterCollider.BulletGroup) not other characters' colliders
		params.RespectCanCollide = true
		rig.ground = params
	end
	local floor = floorOf(rig)
	local on = rig.trailing <= 0.01
		and not (KEEPS and pace >= 1)
		and rig.root.AssemblyLinearVelocity.Y < TAKING_OFF
		and workspace:Spherecast(rig.root.Position, 0.5, Vector3.new(0, floor - 0.1, 0), params :: RaycastParams) ~= nil
	local before = rig.grounded
	rig.grounded = if KEEPS then (if on then 1 else 0) else math.clamp(before + (if on then dt else -dt) / GROUND_TIME, 0, 1)
	if rig.grounded <= 0 then
		rig.sunk = 0
		return
	end

	local joints = rig.joints
	local hips = placed(CFrame.identity, joints.Root)
	local follow = if KEEPS or before <= 0 then 1 else 1 - math.exp(-GROUND_SPEED * dt)
	local lowest = 0
	local feet: { [string]: CFrame } = {}
	local limbs: { [string]: CFrame } = { LowerTorso = hips }
	for side, sole in rig.soles do
		local upper = placed(hips, joints[side .. "Hip"])
		local lower = placed(upper, joints[side .. "Knee"])
		local foot = placed(lower, joints[side .. "Ankle"])
		feet[side] = foot
		limbs[side .. "UpperLeg"], limbs[side .. "LowerLeg"], limbs[side .. "Foot"] = upper, lower, foot
		if on then
			local lift, up = groundUnder(rig, params :: RaycastParams, foot, floor)
			sole.lift += (lift - sole.lift) * follow
			sole.up = sole.up:Lerp(up, follow).Unit
		end
		lowest = math.min(lowest, sole.lift)
	end
	if on and Players.LocalPlayer and character == Players.LocalPlayer.Character then
		rig.level = { floor = floor, limbs = limbs }
	end
	local bent = math.clamp(rig.drop / MovementConfig.CrouchDrop, 0, 1) -- (crouched legs reach as it is)
	local sink = math.min(-lowest, MOST_SINK) * (1 - bent) * (1 - pace * (1 - MOVING_SINK))
	rig.sunk += (sink - rig.sunk) * (if KEEPS or before <= 0 then 1 else 1 - math.exp(-SINK_SPEED * dt))
	local sunk = rig.sunk * rig.grounded

	local hipsNow = hips - Vector3.yAxis * sunk
	if sunk > 1e-3 then
		set(joints.Root, CFrame.new(joints.Root.c0Turn:Inverse() * Vector3.new(0, -sunk, 0)) * joints.Root.instance.Transform)
	end
	for side, sole in rig.soles do
		if sunk <= 1e-3 and math.abs(sole.lift) < 0.01 and sole.up.Y > 0.9998 then
			continue -- level ground
		end
		local hip, knee, ankle = joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"]
		local foot = feet[side]
		-- flat on the ground, or as it swings over it the less the higher it is
		local flat = rig.grounded * (1 - math.clamp(clearance(rig, foot, floor) / SWING, 0, 1))
		local target = stood(rig, foot, sole.lift * rig.grounded, sole.up, flat)
		-- no further than the leg goes
		local leg = limbOf(hip, knee, ankle)
		local toHip = (hipsNow * hip.c0).Position - target * leg.wristC
		local over = toHip.Magnitude - (leg.upperLength + leg.lowerLength) * 0.999
		if over > 0 then
			target += toHip.Unit * over
		end
		carryLimb(hips, hipsNow, hip, knee, ankle, function()
			return target
		end, true)
	end
end

-- For our own legs seen from above (FeetController), in the air: where the hips and each part of the legs go, from the root
-- part. They hold the pose they had on the ground, as it would be on level ground, but the feet don't go through what is under
-- them: coming down on a slope or a step, each turns to it and stops on it. Nil if they haven't been on the ground yet.
function CharacterPose.aloft(character: Model): { [string]: CFrame }?
	local rig = rigs[character]
	local level, params = rig and rig.level, rig and rig.ground
	if not level or not params then
		return nil
	end
	local limbs = table.clone(level.limbs)
	for side in rig.soles do
		local foot = limbs[side .. "Foot"]
		local lift, up = groundUnder(rig, params, foot, level.floor)
		if lift <= -SWING or (lift == 0 and up == Vector3.yAxis) then
			continue -- nothing near
		end
		local hip = rig.joints[side .. "Hip"]
		local flat = (1 + math.min(lift, 0) / SWING) * (1 - math.clamp(clearance(rig, foot, level.floor) / SWING, 0, 1)) -- (less for one caught in mid-step)
		local target = stood(rig, foot, math.max(lift, 0), up, flat)
		local at = (limbs.LowerTorso * hip.c0).Position
		local upper, lower = side .. "UpperLeg", side .. "LowerLeg"
		limbs[upper], limbs[lower] = rebend(limbOf(hip, rig.joints[side .. "Knee"], rig.joints[side .. "Ankle"]), limbs[upper], limbs[lower], foot, target, at, at, true)
		limbs[side .. "Foot"] = target
	end
	return limbs
end

-- On top of the finished pose: the body knocked about by a bullet.
local function poseFlinch(rig: Rig, flinch: Flinch, dt: number)
	local chest, head, hips = flinch.chest:step(dt), flinch.head:step(dt), flinch.hips:step(dt)
	local joints = rig.joints
	if
		chest.Magnitude + head.Magnitude + hips.Magnitude < 1e-3
		and flinch.chest.velocity.Magnitude + flinch.head.velocity.Magnitude + flinch.hips.velocity.Magnitude < 0.02
	then
		rig.flinch = nil -- (pose has put the hips back already)
		return
	end

	local hipsWas = placed(CFrame.identity, joints.Root)
	local torsoWas = placed(hipsWas, joints.Waist)
	-- a shove also sinks them a little, which leaves the legs room to keep the feet down
	local shove = hips - Vector3.yAxis * hips.Magnitude * 0.6
	local rootFrame = joints.Root.c0.Rotation
	set(joints.Root, CFrame.new(rootFrame:Inverse() * shove) * joints.Root.instance.Transform)
	local hipsNow = placed(CFrame.identity, joints.Root)
	turnJoint(hipsNow, joints.Waist, turnOf(chest))
	local torsoNow = placed(hipsNow, joints.Waist)
	turnJoint(torsoNow, joints.Neck, turnOf(head - chest * 0.5)) -- the head lags behind the chest

	-- both hands move as one, so they stay on the gun
	local follow = CFrame.identity:Lerp(torsoNow * torsoWas:Inverse(), FLINCH_HANDS)
	for _, side in { "Right", "Left" } do
		carryLimb(torsoWas, torsoNow, joints[side .. "Shoulder"], joints[side .. "Elbow"], joints[side .. "Wrist"], function(hand)
			return follow * hand
		end, false)
		carryLimb(hipsWas, hipsNow, joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"], function(foot)
			return foot
		end, true)
	end
end

-- Whether the hands are at something on the gun: loading it, or pulling its slide back.
local function handling(rig: Rig): boolean
	local tool = rig.tool
	return rig.reloading
		or rig.reloadStart ~= nil
		or rig.shellAlpha > 0
		or rig.lone > 0
		or (tool ~= nil and (tool:GetAttribute("Reloading") == true or RackPose.progress(tool) ~= nil))
end

-- The joints are to be worked out again, whatever they were left like.
local function forgetPose(rig: Rig)
	rig.keptPitch, rig.keptArms, rig.keptLegs = nil, false, false
end

local function pose(character: Model, rig: Rig, pitch: number, dt: number)
	if rig.flinch then
		set(rig.joints.Root, animated(rig.joints.Root)) -- without last frame's shove
	end
	local tool = Held.look(character)
	if tool ~= rig.tool then
		rig.tool = tool
		rig.reloading, rig.reloadStart, rig.shellAlpha, rig.lone = false, nil, 0, 0
		local hold, stance = nil, 0
		if tool then
			hold, stance = holdGun(rig, tool)
		end
		if hold then
			rig.hold, rig.stance = hold, stance
		else
			rig.tool = if tool and tool:GetAttribute("GunType") then nil else tool -- still loading: try again
		end
	end
	local holding = rig.tool ~= nil and rig.tool:GetAttribute("GunType") ~= nil
	-- aiming down sights (GunService.aim sets it from the client)
	local aiming = holding and character:GetAttribute("Aiming") == true
	rig.aimAlpha = math.clamp(rig.aimAlpha + (if aiming then dt else -dt) / AIM_TIME, 0, 1)
	rig.raised = math.clamp(rig.raised + (if holding then dt else -dt) / RAISE_TIME, 0, 1)
	local raised = rig.raised

	local skin = tool and tool:GetAttribute(KnifeConfig.SkinAttribute)
	local armed = skin ~= nil
	if armed then
		local look = KnifeConfig.skin(skin)
		local last = rig.knife and rig.knife.style
		if not last or last ~= KnifeSwing.style(look.Style) and last ~= KnifeSwing.Styles[KnifeSwing.seen(look.Heavy) or ""] then
			rig.knife = KnifeSwing.new(look.Style)
		end
	end
	local knife = rig.knife
	rig.ready = math.clamp(rig.ready + (if armed then dt else -dt) / RAISE_TIME, 0, 1)
	local ready = rig.ready * rig.ready * (3 - 2 * rig.ready)
	local slashing = knife ~= nil and armed and os.clock() - knife.swungAt < knife.style.Low
	rig.swinging = math.clamp(rig.swinging + (if slashing then dt / KNIFE_IN else -dt / KNIFE_OUT), 0, 1)
	local slash: { [string]: CFrame }?, twist = nil, 0
	if knife and (rig.swinging > 0 or rig.ready > 0) then
		slash, twist = knifeJoints(rig, knife)
	end
	local swinging = if slash then rig.swinging * rig.swinging * (3 - 2 * rig.swinging) else 0

	-- the right arm throwing
	local throw = rig.throw
	local since = if throw then os.clock() - throw.at else math.huge
	rig.throwing = math.clamp(rig.throwing + (if since < THROW_TIME then dt / THROW_IN else -dt / THROW_OUT), 0, 1)
	if throw and rig.throwing <= 0 and since >= THROW_TIME then
		throw, rig.throw = nil, nil
	end
	local throwing = rig.throwing * rig.throwing * (3 - 2 * rig.throwing)
	if throw then
		twist, swinging = THROW_TWIST * math.clamp(since / THROW_TIME, 0, 1), math.max(swinging, throwing)
	end

	-- the left arm out to the hook of a Grapple, and the legs trailing as it pulls
	local point = character:GetAttribute(CharacterPose.ReachAttribute)
	if typeof(point) == "Vector3" then
		if not rig.reach or rig.reach.at ~= point then
			rig.reach = { at = point, since = os.clock() }
		end
	end
	local out = typeof(point) == "Vector3"
	rig.reaching = math.clamp(rig.reaching + (if out then dt / REACH_IN else -dt / REACH_OUT), 0, 1)
	if rig.reaching <= 0 then
		rig.reach = nil
	end
	local fast = if out then math.clamp(rig.root.AssemblyLinearVelocity.Magnitude / TRAIL_SPEED, 0, 1) else 0
	rig.trailing += (fast * fast - rig.trailing) * (1 - math.exp(-8 * dt))

	-- leaning over the bomb, or what they just put down
	local bomb = character:GetAttribute(CharacterPose.BombCrouchAttribute)
	local placing = rig.placing
	if placing then
		if os.clock() >= placing.ends then
			rig.placing = nil
		elseif not bomb then
			bomb = placing.at
		end
	end
	local wall = character:GetAttribute(CharacterPose.WallAttribute)
	bomb = bomb or wall
	local busy = typeof(bomb) == "Vector3"
	if busy and (not rig.work or rig.work.at ~= bomb) then
		rig.work = { at = bomb :: Vector3, since = os.clock(), kit = character:GetAttribute(CharacterPose.DefuseAttribute) ~= nil, wall = bomb == wall }
	end
	rig.working = math.clamp(rig.working + (if busy then dt else -dt) / WORK_TIME, 0, 1)
	if rig.working <= 0 then
		rig.work = nil
	end
	local working = rig.working * rig.working * (3 - 2 * rig.working)
	local kit = if rig.work and rig.work.kit then working else 0
	if not (rig.work and rig.work.wall) then -- (at a wall they stand as they are)
		pitch += ((if kit > 0 then KIT_LEAN else WORK_LEAN) - pitch) * working
	end

	-- which parts of the pose are still there from last time
	local settled = KEEPS and rig.swinging <= 0 and not throw and not rig.reach and not rig.work and not rig.flinch
	local still = settled
		and (raised == 0 or (raised == 1 and not handling(rig)))
		and (rig.aimAlpha == 0 or rig.aimAlpha == 1)
		and (rig.ready == 0 or (rig.ready == 1 and rig.keptKnife == knife))
	local sameArms = still and rig.keptArms and rig.keptHold == rig.hold and rig.keptRaised == raised and rig.keptAim == rig.aimAlpha and rig.keptReady == rig.ready
	local sameTilt = sameArms and rig.keptPitch ~= nil and math.abs(pitch - rig.keptPitch) < SAME_PITCH
	local planted = settled and rig.trailing <= 0.01
	local going = paceOf(rig)
	local pace = if rig.drop > 0 then going else 0
	local sameLegs = planted and rig.keptLegs and rig.keptDrop == rig.drop and math.abs(pace - (rig.keptPace or 0)) < SAME_PACE
	if sameLegs then -- and the same ground, for those who stand on it
		local at, was = rig.root.CFrame, rig.keptAt
		sameLegs = if was
			then (at.Position - was.Position).Magnitude < 0.02 and at.LookVector:Dot(was.LookVector) > 0.9998
			else going >= 1
	end
	if sameTilt and sameLegs then
		return
	end

	-- The torso faces where the camera does, whatever the legs and hips are doing.
	local joints = rig.joints
	local torso = CFrame.identity -- (only the arms use it, when these are worked out too)
	if not sameTilt then
		local tilt = CFrame.Angles(pitch, 0, 0)
		local hips = joints.Root.c0Turn * joints.Root.instance.Transform.Rotation * joints.Root.c1TurnInverse
		local waist = animated(joints.Waist)
		local toWaist = hips * joints.Waist.c0Turn
		torso = toWaist * waist.Rotation * joints.Waist.c1TurnInverse
		torso = tilt * CFrame.Angles(0, twist * swinging, 0) * torso:Lerp(CFrame.Angles(0, -rig.stance * (1 - kit), 0), math.max(raised, kit))
		set(joints.Waist, toWaist:Inverse() * torso * joints.Waist.c1Turn + waist.Position)

		local neck = animated(joints.Neck)
		local steadied = math.max(raised, swinging, kit)
		if steadied > 0 then
			-- eyes on the target, not where the turned shoulders point
			local toNeck = torso * joints.Neck.c0Turn
			neck = neck:Lerp(toNeck:Inverse() * tilt * CFrame.Angles(KIT_LOOK * kit, 0, 0) * joints.Neck.c1Turn + neck.Position, steadied)
		end
		set(joints.Neck, neck)
		rig.keptPitch = if settled then pitch else nil
	end

	if not sameArms then
		local hold = if raised > 0 and rig.hold then holdJoints(rig, rig.hold, dt) else nil
		local leftFree = rig.hold ~= nil and rig.hold.cfg.OneHanded
		local reached = if rig.reach then reachJoints(rig, rig.reach, torso) else nil
		local reaching = rig.reaching * rig.reaching * (3 - 2 * rig.reaching)
		local thrown = if throw then throwJoints(rig, since, throw.lob, torso) else nil
		local work = rig.work
		local worked = if not work then nil elseif work.kit then kitJoints(rig, work.since) elseif work.wall then wallJoints(rig, work, torso) else workJoints(rig, work, torso, not holding)
		for _, name in JOINTS do
			local joint = joints[name]
			local base = animated(joint)
			if hold then
				local on = raised
				if leftFree and string.sub(name, 1, 1) == "L" then
					local held = math.max(rig.lone, if (rig.hold :: Hold).cfg.AimBothHands then rig.aimAlpha else 0)
					on *= held * held * (3 - 2 * held) -- it swings as they walk
				end
				base = if on == 1 then hold[name] else base:Lerp(hold[name], on)
			end
			if slash and slash[name] then
				base = base:Lerp(slash[name], math.max(swinging, ready))
			end
			if thrown and thrown[name] then
				base = base:Lerp(thrown[name], throwing)
			end
			if reached and reached[name] then
				base = base:Lerp(reached[name], reaching)
			end
			if worked and worked[name] then
				base = base:Lerp(worked[name], working)
			end
			set(joint, base)
		end
		rig.keptArms, rig.keptHold, rig.keptRaised, rig.keptAim = still, rig.hold, raised, rig.aimAlpha
		rig.keptReady, rig.keptKnife = rig.ready, knife
	end

	if not sameLegs then
		set(joints.Root, animated(joints.Root)) -- the hips back up, if they were sunk
		poseLegs(rig)
		poseGround(character, rig, going, dt)
		if rig.trailing > 0.01 then
			local from = placed(CFrame.identity, joints.Root)
			for side, back in TRAIL do
				turnJoint(from, joints[side .. "Hip"], CFrame.Angles(-back * rig.trailing, 0, 0))
			end
		end
		rig.keptLegs, rig.keptDrop, rig.keptPace = planted, rig.drop, pace
		rig.keptAt = if going < 1 then rig.root.CFrame else nil
	end
	if rig.flinch then
		poseFlinch(rig, rig.flinch, dt)
		forgetPose(rig)
	end
end

local function push(spring: any, peak: Vector3, most: number)
	local perUnit = FLINCH_SPEED / FLINCH_PEAK
	spring:kick(peak * perUnit)
	local speed = spring.velocity.Magnitude
	if speed > most * FLINCH_MOST * perUnit then
		spring.velocity *= most * FLINCH_MOST * perUnit / speed
	end
end

local function flinchOf(rig: Rig): Flinch
	local flinch = rig.flinch
	if not flinch then
		flinch = {
			chest = Springs.new(Vector3.zero, FLINCH_SPEED, FLINCH_DAMPING),
			head = Springs.new(Vector3.zero, FLINCH_SPEED, FLINCH_DAMPING),
			hips = Springs.new(Vector3.zero, FLINCH_SPEED, FLINCH_DAMPING),
		} :: Flinch
		rig.flinch = flinch
	end
	return flinch
end

-- Client: a bullet hurt someone else on `part`, at `position`, where the surface faces `normal` (GunController). They
-- are knocked straight away from that side.
function CharacterPose.flinch(part: BasePart, position: Vector3, normal: Vector3)
	local character = part.Parent
	local rig = character and rigs[character :: any]
	if not rig or character == Players.LocalPlayer.Character then
		return -- our own body stays still under our camera
	end
	local away = rig.root.CFrame:VectorToObjectSpace(-normal) * Vector3.new(1, 0, 1)
	if away.Magnitude < 0.1 then
		away = Vector3.zAxis -- from right above or below: backwards
	end
	away = away.Unit
	local at = rig.root.CFrame:PointToObjectSpace(position)

	local flinch = flinchOf(rig)
	local name = part.Name
	local over = Vector3.yAxis:Cross(away) -- turning about this tips them away
	local twist = Vector3.yAxis * math.clamp(at:Cross(away).Y, -1, 1) * FLINCH_TWIST
	local tip = 1
	if name == "Head" then
		push(flinch.head, over * FLINCH_HEAD, FLINCH_HEAD)
		tip = 0.6
	elseif name:find("Leg") or name:find("Foot") then
		tip = -0.6 -- the legs go from under them: they fold over the hit
	end
	push(flinch.chest, over * FLINCH_CHEST * tip + twist, FLINCH_CHEST)
	push(flinch.hips, away * FLINCH_HIPS, FLINCH_HIPS)
end

-- Client: the rope of someone else's Grapple snaps tight, pulling them to `at`: the head and chest are left behind.
function CharacterPose.whip(character: Model?, at: Vector3)
	local rig = character and rigs[character]
	if not rig then
		return
	end
	local way = rig.root.CFrame:PointToObjectSpace(at) * Vector3.new(1, 0, 1)
	local away = if way.Magnitude > 0.1 then -way.Unit else Vector3.zAxis
	local flinch = flinchOf(rig)
	local over = Vector3.yAxis:Cross(away)
	push(flinch.head, over * FLINCH_HEAD * 1.4, FLINCH_HEAD)
	push(flinch.chest, over * FLINCH_CHEST * 1.4, FLINCH_CHEST)
	push(flinch.hips, away * FLINCH_HIPS, FLINCH_HIPS)
end

-- The last thing each body was told to do by swingKnife, throw and setDown, for whoever looks out of its eyes
-- (SpectateItemController). `at`: os.clock().
export type Move = { kind: "swing" | "throw" | "setDown", at: number, lob: boolean?, style: string? }
local moves: { [Model]: Move } = byInstance()

function CharacterPose.lastMove(character: Model): Move?
	return moves[character]
end

local function note(character: Model?, kind: "swing" | "throw" | "setDown", lob: boolean?, style: string?)
	if character then
		moves[character] = { kind = kind, at = os.clock(), lob = lob, style = style }
	end
end

-- Client: someone swings their knife (KnifeController), one swung in that style (KnifeSwing.Styles).
function CharacterPose.swingKnife(character: Model?, style: string?)
	note(character, "swing", nil, style)
	style = KnifeSwing.seen(style)
	local rig = character and rigs[character]
	if rig then
		local knife = rig.knife
		if not knife or knife.style ~= KnifeSwing.style(style) then
			knife = KnifeSwing.new(style)
		end
		rig.knife = knife
		KnifeSwing.swing(knife)
	end
end

-- Client: someone lets go of what they throw (GrenadeController, AbilityController), `lob`: underhand.
function CharacterPose.throw(character: Model?, lob: boolean?)
	note(character, "throw", lob == true)
	local rig = character and rigs[character]
	if rig then
		rig.throw = { at = os.clock(), lob = lob == true }
	end
end

-- Client: someone has put something on the floor at `at` (AbilityController): they are bent over it, and come back up.
function CharacterPose.setDown(character: Model?, at: Vector3)
	note(character, "setDown")
	local rig = character and rigs[character]
	if rig then
		rig.placing = { at = at, ends = os.clock() + WORK_TIME }
	end
end

-- Server: holds their left arm out to `at` (a Grapple's hook), or lets it down again.
function CharacterPose.reach(character: Model, at: Vector3?)
	character:SetAttribute(CharacterPose.ReachAttribute, at)
end

-- Bodies that are no player's or bot's, posed like theirs (the shop's preview), and how far up each one looks.
local extras: { [Model]: () -> number } = {}

function CharacterPose.add(character: Model, pitch: () -> number)
	extras[character] = pitch
end

function CharacterPose.remove(character: Model)
	extras[character] = nil
	rigs[character] = nil :: any
end

local function update(character: Model, dt: number, localPitch: (() -> number)?)
	if not character:IsDescendantOf(workspace) then
		return
	end
	local rig = rigs[character]
	local torso = character:FindFirstChild("UpperTorso") :: BasePart?
	if not rig or not torso or rig.size ~= torso.Size or not rig.joints.Waist.instance:IsDescendantOf(character) then
		local new = buildRig(character)
		rigs[character] = new :: any
		rig = new :: any
	end
	if not rig then
		return
	end
	if rig.humanoid.Health <= 0 or Ragdoll.isRagdolled(character) then
		forgetPose(rig)
		return
	end
	if extras[character] then
		rig.pitch = extras[character]()
	elseif localPitch and Players.LocalPlayer and character == Players.LocalPlayer.Character then
		rig.pitch = localPitch()
	else
		local target = (character:GetAttribute(CharacterPose.Attribute) or 0) :: number
		rig.pitch += (target - rig.pitch) * (1 - math.exp(-TILT_SPEED * dt))
	end
	rig.drop = currentDrop(character, rig, dt)
	pose(character, rig, math.clamp(rig.pitch, -MAX_TILT, MAX_TILT), dt)
end

-- `localPitch` gives this client's own camera angle, which needn't wait for the server.
function CharacterPose.start(localPitch: (() -> number)?)
	-- after the animations have posed the joints, before they are applied
	RunService.PreSimulation:Connect(function(dt)
		for _, character in Bots.allCharacters() do -- bots are posed like players
			update(character, dt, localPitch)
		end
		for character in extras do
			update(character, dt, localPitch)
		end
	end)
end

return CharacterPose
