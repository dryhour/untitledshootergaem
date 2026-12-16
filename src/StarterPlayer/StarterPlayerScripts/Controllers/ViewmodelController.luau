-- First-person viewmodel: a copy of the held gun plus the player's own arms.
-- The arms are posed every frame with two-bone IK so the hands stay on the gun's
-- RightGrip and LeftGrip attachments. Move or rotate those attachments on the tool's
-- "gun" part in Studio to change the hold: an attachment's rotation is the hand's
-- rotation (+Y toward the wrist, -Z toward the thumb).
-- During a reload the left hand leaves its grip to swap the magazine (the tool's "Mag" part).
-- It is drawn in a full-screen ViewportFrame, so walls never cut into it.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LimbIK = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("LimbIK"))
local CameraController = require(script.Parent.CameraController)

local camera = workspace.CurrentCamera

local ViewmodelController = {}

local ARM_PARTS = { "UpperArm", "LowerArm", "Hand" }

-- A reload, in fractions of the reload time.
local GRAB = 0.15 -- the hand has the magazine
local LET_GO = 0.27 -- the old magazine drops
local NEW_MAG = 0.45 -- a fresh one is in the hand, out of sight
local SEATED = 0.72 -- and in the gun
local TILT_IN, TILT_OUT = 0.12, 0.86 -- in between, the gun turns its magazine well toward the hand
-- Where the left hand is at each moment (the poses come from reloadPoses).
local RELOAD_KEYS = {
	{ 0, "grip" },
	{ 0.10, "grab" },
	{ GRAB, "grab" },
	{ LET_GO, "pull" },
	{ 0.42, "pouch" },
	{ 0.62, "below" },
	{ SEATED, "grab" },
	{ 0.76, "slap" },
	{ 0.80, "grab" },
	{ 0.93, "grip" },
	{ 1, "grip" },
}
local RELOAD_STEPS = { { LET_GO, "out" }, { NEW_MAG, "new" }, { SEATED, "in" } }

-- Viewmodel parts are anchored copies that nothing can touch and that cast no shadows.
local function prepare(part: BasePart)
	for _, d in part:GetDescendants() do
		if
			d:IsA("JointInstance")
			or d:IsA("Constraint")
			or d:IsA("WeldConstraint")
			or d:IsA("BaseWrap")
			or d:IsA("Sound")
			or d:IsA("TouchTransmitter")
			or d:IsA("LuaSourceContainer")
		then
			d:Destroy()
		end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.LocalTransparencyModifier = 0
end

-- Copies one R15 arm off the character. Returns nil for rigs without R15 arm attachments.
local function buildArm(character: Model, side: string, scale: number)
	local parts = {}
	for _, suffix in ARM_PARTS do
		local source = character:FindFirstChild(side .. suffix)
		if not (source and source:IsA("BasePart")) then
			return nil
		end
		local copy = source:Clone()
		prepare(copy)
		if scale ~= 1 then
			copy.Size *= scale
			for _, child in copy:GetChildren() do
				if child:IsA("Attachment") then
					child.Position *= scale
				end
			end
		end
		table.insert(parts, copy)
	end

	local upper, lower, hand = parts[1], parts[2], parts[3]
	local function point(part: BasePart, name: string): Vector3?
		local attachment = part:FindFirstChild(side .. name)
		return if attachment and attachment:IsA("Attachment") then attachment.Position else nil
	end
	local arm = {
		side = side,
		parts = parts,
		upper = upper,
		lower = lower,
		hand = hand,
		-- rig attachment positions, each in its own part's space
		shoulderA = point(upper, "ShoulderRigAttachment"),
		elbowA = point(upper, "ElbowRigAttachment"),
		elbowB = point(lower, "ElbowRigAttachment"),
		wristB = point(lower, "WristRigAttachment"),
		wristC = point(hand, "WristRigAttachment"),
		gripC = point(hand, "GripAttachment"),
	}
	if not (arm.shoulderA and arm.elbowA and arm.elbowB and arm.wristB and arm.wristC and arm.gripC) then
		return nil
	end
	arm.upperLength = (arm.elbowA - arm.shoulderA).Magnitude
	arm.lowerLength = (arm.wristB - arm.elbowB).Magnitude
	return arm
end

-- Classic shirts only draw on body parts that share a model with a Humanoid.
local function dress(arms: Model, character: Model)
	local shirt = character:FindFirstChildOfClass("Shirt")
	if not shirt then
		return
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.AutomaticScalingEnabled = false
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.Parent = arms
	shirt:Clone().Parent = arms
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Turns `cframe` where it stands, by angles (degrees) about the gun body's axes.
local function turned(cframe: CFrame, x: number, y: number, z: number): CFrame
	return CFrame.new(cframe.Position) * CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)) * cframe.Rotation
end

-- The left hand's reload poses, in the gun body's space. At "grab" the hand holds the
-- magazine where it sits in the gun, and it carries a magazine that way afterwards.
local function reloadPoses(leftGrip: CFrame, magRest: CFrame)
	local grab = CFrame.new(magRest.Position + Vector3.new(0, -0.3, 0)) * leftGrip.Rotation
	return {
		grip = leftGrip,
		grab = grab,
		pull = turned(grab + Vector3.new(0, -0.75, 0.1), -15, 0, 0),
		pouch = turned(grab + Vector3.new(-0.6, -2.4, 0.8), -40, 0, 0),
		below = turned(grab + Vector3.new(0, -0.55, -0.05), 12, 0, 0),
		slap = grab + Vector3.new(0, -0.14, 0),
	}
end

local function reloadHand(poses, progress: number): CFrame
	for i = 2, #RELOAD_KEYS do
		local key = RELOAD_KEYS[i]
		if progress <= key[1] then
			local previous = RELOAD_KEYS[i - 1]
			local a = (progress - previous[1]) / math.max(key[1] - previous[1], 1e-3)
			return poses[previous[2]]:Lerp(poses[key[2]], smooth(a))
		end
	end
	return poses.grip
end

-- A full-screen ViewportFrame under the HUD, looking through a copy of the main camera.
local function buildScreen()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ViewmodelGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- the whole screen, so it lines up with the world
	gui.DisplayOrder = -1

	local frame = Instance.new("ViewportFrame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	-- matched by eye to the world: a soft sky fill plus a warm sun from the same side
	frame.Ambient = Color3.fromRGB(150, 155, 165)
	frame.LightColor = Color3.fromRGB(255, 244, 225)
	frame.LightDirection = -Lighting:GetSunDirection()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky:Clone().Parent = frame -- metal reflects it, instead of going flat and dark
	end
	frame.Parent = gui

	local viewCamera = Instance.new("Camera")
	viewCamera.CFrame = camera.CFrame
	viewCamera.FieldOfView = CameraController:viewmodelFov()
	viewCamera.Parent = frame
	frame.CurrentCamera = viewCamera

	-- shirts need a WorldModel to draw
	local world = Instance.new("WorldModel")
	world.Parent = frame

	return gui, world, viewCamera
end

-- Particles and lights don't draw in a ViewportFrame, so the muzzle's effects hang off an
-- unseen part in the world that follows the muzzle.
local function buildEffectsAnchor(): (BasePart, Attachment)
	local part = Instance.new("Part")
	part.Name = "MuzzleAnchor"
	part.Size = Vector3.one * 0.05
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = camera.CFrame
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	part.Parent = camera
	return part, attachment
end

-- For guns loaded shell by shell: the left hand's poses, and the shell it carries.
local function buildShellAnim(body: BasePart, leftGrip: CFrame, rightGrip: CFrame, gunModel: Model, color: Color3)
	local shell = Instance.new("Part")
	shell.Name = "LoadingShell"
	shell.Shape = Enum.PartType.Cylinder
	shell.Size = Vector3.new(0.26, 0.11, 0.11)
	shell.Color = color
	shell.Material = Enum.Material.SmoothPlastic
	prepare(shell)
	shell.Transparency = 1
	shell.Parent = gunModel

	-- the loading port is under the receiver, just ahead of the trigger
	local port = rightGrip.Position:Lerp(leftGrip.Position, 0.4)
	local push = CFrame.new(0, math.max(port.Y, leftGrip.Position.Y) - 0.06, port.Z) * leftGrip.Rotation
	return {
		shell = shell,
		grip = leftGrip,
		push = push,
		below = turned(push + Vector3.new(-0.05, -0.28, 0.12), 14, 0, 0),
		pouch = turned(push + Vector3.new(-0.6, -1.5, 0.9), -35, 0, 0),
	}
end

-- Builds the viewmodel for `tool`, with `character`'s arms when `armsConfig` is given.
-- Returns nil when the tool has no "gun" part.
-- `shellColor` is for guns loaded shell by shell.
function ViewmodelController.build(_self, tool: Tool, character: Model?, armsConfig: any?, shellColor: Color3?)
	local gunModel = Instance.new("Model")
	gunModel.Name = "Gun"
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			prepare(copy)
			copy.Parent = gunModel
		end
	end
	local body = gunModel:FindFirstChild("gun")
	if not (body and body:IsA("BasePart")) then
		gunModel:Destroy()
		return nil
	end
	local sight = body:FindFirstChild("Sight")
	if sight and sight:IsA("Attachment") then
		body.PivotOffset = sight.CFrame -- the gun is positioned by its rear sight
	end
	gunModel.PrimaryPart = body

	local model = Instance.new("Model")
	model.Name = "Viewmodel"
	gunModel.Parent = model

	local mag = gunModel:FindFirstChild("Mag")
	mag = if mag and mag:IsA("BasePart") then mag else nil
	local gui, world, viewCamera = buildScreen()
	local anchor, muzzleFx = buildEffectsAnchor()
	local viewmodel = {
		model = model,
		gui = gui,
		viewCamera = viewCamera,
		anchor = anchor,
		muzzleFx = muzzleFx, -- attach muzzle effects here
		gun = gunModel,
		body = body,
		muzzle = body:FindFirstChild("Muzzle"),
		shell = gunModel:FindFirstChild("shell"),
		mag = mag,
		magRest = mag and body.CFrame:ToObjectSpace(mag.CFrame), -- where it sits, in the body's space
		magPose = nil, -- while reloading: where it is instead
		left = nil, -- while reloading: the left hand's pose in the body's space
		reloadAnim = nil,
		shellAnim = nil,
		arms = {},
	}

	if character and armsConfig then
		local armsModel = Instance.new("Model")
		armsModel.Name = "Arms"
		for _, side in { "Right", "Left" } do
			local grip = body:FindFirstChild(side .. "Grip")
			local arm = grip and buildArm(character, side, armsConfig.Scale or 1)
			if arm then
				arm.grip = grip
				arm.shoulder = armsConfig[side .. "Shoulder"]
				arm.pole = armsConfig[side .. "ElbowPole"]
				for _, part in arm.parts do
					part.Parent = armsModel
				end
				table.insert(viewmodel.arms, arm)
				local right = body:FindFirstChild("RightGrip")
				if side == "Left" and shellColor and right then
					viewmodel.shellAnim = buildShellAnim(body, grip.CFrame, right.CFrame, gunModel, shellColor)
				end
				if side == "Left" and mag then
					local poses = reloadPoses(grip.CFrame, viewmodel.magRest)
					viewmodel.reloadAnim = { poses = poses, held = poses.grab:Inverse() * viewmodel.magRest, last = 0 }
				end
			end
		end
		dress(armsModel, character)
		armsModel.Parent = model
	end

	model.Parent = world
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return viewmodel
end

-- Where something on the viewmodel has to be in the world to show up at the same spot and size on
-- screen: on a wide window the two are drawn with different fields of view, so it goes further out.
function ViewmodelController.toWorld(_self, cframe: CFrame): CFrame
	local ratio = math.tan(math.rad(CameraController:viewmodelFov() / 2)) / math.tan(math.rad(camera.FieldOfView / 2))
	local at = camera.CFrame:PointToObjectSpace(cframe.Position)
	return cframe.Rotation + camera.CFrame:PointToWorldSpace(Vector3.new(at.X, at.Y, at.Z * ratio))
end

-- Puts the gun's rear sight at `cframe`, then poses the magazine and the arms onto it.
function ViewmodelController.pivotTo(_self, viewmodel, cframe: CFrame)
	viewmodel.gun:PivotTo(cframe)
	local body = viewmodel.body.CFrame
	if viewmodel.mag then
		viewmodel.mag.CFrame = body * (viewmodel.magPose or viewmodel.magRest)
	end
	local view = camera.CFrame
	viewmodel.viewCamera.CFrame = view
	viewmodel.viewCamera.FieldOfView = CameraController:viewmodelFov()
	for _, arm in viewmodel.arms do
		local target = if arm.side == "Left" and viewmodel.left then body * viewmodel.left else arm.grip.WorldCFrame
		arm.hand.CFrame = target * CFrame.new(-arm.gripC)
		arm.upper.CFrame, arm.lower.CFrame =
			LimbIK.solve(arm, arm.hand.CFrame, view * arm.shoulder, view:VectorToWorldSpace(arm.pole))
	end
	if viewmodel.muzzle then
		viewmodel.anchor.CFrame = ViewmodelController:toWorld(viewmodel.muzzle.WorldCFrame)
	end
end

-- Poses the left hand and the magazine `progress` (0 to 1) of the way through a reload;
-- nil puts them back. Returns how far the gun should turn toward the hand (0 to 1) and the
-- step passed since the last call, if any: "out" (the old magazine let go), "new" (a fresh
-- one in hand) or "in" (seated).
function ViewmodelController.reload(_self, viewmodel, progress: number?): (number, string?)
	local anim = viewmodel.reloadAnim
	local mag = viewmodel.mag
	if progress == nil then
		viewmodel.left = nil
		viewmodel.magPose = nil
		if mag then
			mag.LocalTransparencyModifier = 0
		end
		if anim then
			anim.last = 0
		end
		return 0, nil
	end

	local tilt = math.min(smooth(progress / TILT_IN), smooth((1 - progress) / (1 - TILT_OUT)))
	if not anim then
		return tilt, nil
	end

	local hand = reloadHand(anim.poses, progress)
	viewmodel.left = hand
	viewmodel.magPose = if progress >= GRAB and progress < SEATED then hand * anim.held else nil
	mag.LocalTransparencyModifier = if progress >= LET_GO and progress < NEW_MAG then 1 else 0

	local step = nil
	for _, mark in RELOAD_STEPS do
		if anim.last < mark[1] and progress >= mark[1] then
			step = mark[2]
		end
	end
	anim.last = progress
	return tilt, step
end

-- Poses the left hand loading shells: `alpha` is how far it has left the grip (0 to 1) and `cycle`
-- how far through the current shell it is (0 to 1): up from the pouch, push it in, back down.
function ViewmodelController.loadShells(_self, viewmodel, alpha: number, cycle: number)
	local anim = viewmodel.shellAnim
	if not anim then
		return
	end
	if alpha < 0.01 then
		viewmodel.left = nil
		anim.shell.Transparency = 1
		return
	end
	local hand
	if cycle < 0.5 then
		hand = anim.pouch:Lerp(anim.below, smooth(cycle / 0.5))
	elseif cycle < 0.75 then
		hand = anim.below:Lerp(anim.push, smooth((cycle - 0.5) / 0.25))
	else
		hand = anim.push:Lerp(anim.pouch, smooth((cycle - 0.75) / 0.25))
	end
	viewmodel.left = anim.grip:Lerp(hand, smooth(alpha))
	anim.shell.Transparency = if cycle < 0.75 and alpha > 0.5 then 0 else 1
	-- lies along the barrel on top of the fingers
	anim.shell.CFrame = viewmodel.body.CFrame
		* CFrame.new(viewmodel.left.Position + Vector3.new(0, 0.12, -0.12))
		* CFrame.Angles(0, math.pi / 2, 0)
end

function ViewmodelController.setVisible(_self, viewmodel, visible: boolean)
	viewmodel.gui.Enabled = visible
end

function ViewmodelController.destroy(_self, viewmodel)
	viewmodel.gui:Destroy() -- takes the model with it
	viewmodel.anchor:Destroy()
end

return ViewmodelController
