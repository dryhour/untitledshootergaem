-- First-person viewmodel: a copy of the held gun plus the player's own arms.
-- The arms are posed every frame with two-bone IK so the hands stay on the gun's
-- RightGrip and LeftGrip attachments. Move or rotate those attachments on the tool's
-- "gun" part in Studio to change the hold: an attachment's rotation is the hand's
-- rotation (+Y toward the wrist, -Z toward the thumb).
-- During a reload the left hand leaves its grip to swap the magazine (the tool's "Mag" part).
-- What hasn't changed isn't done again: the fingers while they lie still on the gun, and all of it while we stand still and
-- look at one spot with nothing going on (isStill).
-- It is drawn in a full-screen ViewportFrame, so walls never cut into it, and lit to match
-- the world by ViewmodelLightController.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GunConfig"))
local HandGrips = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HandGrips"))
local GadgetPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GadgetPose"))
local HandPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HandPose"))
local KnifeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KnifeConfig"))
local LimbIK = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("LimbIK"))
local PlayerBody = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlayerBody"))
local RackPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RackPose"))
local ReloadHolds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReloadHolds"))
local ReloadPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReloadPose"))
local ViewmodelSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ViewmodelSettings"))
local CameraController = require(script.Parent.CameraController)
local SwingController = require(script.Parent.SwingController)
local ViewmodelLightController = require(script.Parent.ViewmodelLightController)

local camera = workspace.CurrentCamera

local ViewmodelController = {}

local ARM_PARTS = { "UpperArm", "LowerArm", "Hand" }

-- What happens when during a reload.
local RELOAD_STEPS = { { ReloadPose.LetGo, "out" }, { ReloadPose.NewMag, "new" }, { ReloadPose.Seated, "in" } }

-- The right index finger, on top of how it lies on the trigger (HandGrips): waiting there and pulling it, in degrees more
-- for each joint; and off it, straight along the gun, while the hands are busy with something else.
local WAITING = { -3, -7, -5 }
local PULLING = { 2, 6, 5 }
local OFF_TRIGGER = { 1, 9, 7, 8 }
local PULL_TIME, PULL_BACK = 0.045, 0.13 -- seconds for one shot: down, and up again
local OFF_SPEED = 14 -- how quickly it goes off the trigger and back
local BRASS = Color3.fromRGB(205, 165, 80)
local HANGS = Vector3.new(-1.1, -2.1, -0.6) -- where the left hand is while a gun is held in the right one alone: out of sight (in camera space)
local CATCH = { 6, 26, 16, 0 } -- how much further the right thumb bends onto a pistol's magazine catch

-- Our arms holding something that isn't a gun, in camera space, like Arms in GunConfig
local ITEM_ARMS = {
	RightShoulder = Vector3.new(1.1, -1.35, 0.2),
	LeftShoulder = Vector3.new(-1.3, -1.35, -0.1),
	RightElbowPole = Vector3.new(1, -0.6, 0.2),
	LeftElbowPole = Vector3.new(-0.6, -1, 0),
	Scale = 1.15,
}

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

-- A full-screen ViewportFrame under the HUD, looking through a copy of the main camera. There is only
-- the one, made at the start and kept: a new one is lit wrong for a second or two, until its sky is in.
local screen: ScreenGui, screenWorld: WorldModel, screenCamera: Camera

local function buildScreen()
	local gui = Instance.new("ScreenGui")
	screen = gui
	gui.Name = "ViewmodelGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- the whole screen, so it lines up with the world
	gui.DisplayOrder = -1

	local frame = Instance.new("ViewportFrame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	ViewmodelLightController:attach(frame) -- the world's light, shadows and sky
	frame.Parent = gui

	local viewCamera = Instance.new("Camera")
	viewCamera.CFrame = camera.CFrame
	viewCamera.FieldOfView = CameraController:viewmodelFov()
	viewCamera.Parent = frame
	frame.CurrentCamera = viewCamera

	-- shirts need a WorldModel to draw
	local world = Instance.new("WorldModel")
	world.Parent = frame

	screenWorld, screenCamera = world, viewCamera
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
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
-- `rightGrip` is the gun's own; `held`: where the left hand really is on it.
local function buildShellAnim(rightGrip: CFrame, held: CFrame, gunModel: Model, color: Color3, gunType: string?)
	local shell = ReloadPose.newShell(color, gunType)
	for _, part in { shell, table.unpack(shell:GetChildren()) } do
		if part:IsA("BasePart") then
			prepare(part)
		end
	end
	ReloadPose.showShell(shell, false)
	shell.Parent = gunModel

	return { shell = shell, poses = ReloadPose.shells(held, rightGrip, gunType), cycle = 0 }
end

-- Where a hand goes on something held that isn't a gun: `wrist` and `thumb` are the ways those point.
function ViewmodelController.gripPose(position: Vector3, wrist: Vector3, thumb: Vector3): CFrame
	local up = wrist.Unit
	local back = -(thumb - up * thumb:Dot(up)).Unit
	return CFrame.fromMatrix(position, up:Cross(back), up, back)
end

-- The same for a tool that isn't a gun (a throwable, the bomb), drawn `scale` times its size and held
-- at its handle. `right` and `left` are the hands' places on it, from gripPose; without `left` only the right arm
-- is there. Hides the real one.
-- The arms are `character`'s, or ours without it.
function ViewmodelController.buildItem(self, tool: Tool, handle: BasePart, scale: number, right: CFrame, left: CFrame?, character: Model?)
	-- dressed up as a gun: a "gun" part with a grip for each hand
	local model = Instance.new("Model")
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") then
			local copy = child:Clone()
			copy:ClearAllChildren()
			copy.Parent = model
			if child == handle then
				copy.Name = "gun"
				model.PrimaryPart = copy
			end
			child.LocalTransparencyModifier = 1
		end
	end
	model:ScaleTo(scale)
	for name, pose in { RightGrip = right, LeftGrip = left } :: { [string]: CFrame } do
		local grip = Instance.new("Attachment")
		grip.Name = name
		grip.CFrame = pose
		grip.Parent = model.PrimaryPart
	end
	local viewmodel = self:build(model :: any, character or Players.LocalPlayer.Character, ITEM_ARMS)
	local knife = tool:GetAttribute(KnifeConfig.SkinAttribute)
	if viewmodel and knife then
		viewmodel.grips = HandGrips[KnifeConfig.skin(knife).Name]
	end
	model:Destroy()
	return viewmodel
end

-- Whether all of a gun has reached us. A tool can be in the hand a moment before its parts are there, when it has only
-- just been made (picked up off the ground, say) or its attachments are being changed.
function ViewmodelController.isReady(_self, tool: Instance): boolean
	local body = tool:FindFirstChild("gun")
	if not body or not tool:GetAttribute("GunType") then
		return false
	end
	for _, name in { "Muzzle", "Sight", "RightGrip", "LeftGrip" } do
		if not body:FindFirstChild(name) then
			return false
		end
	end
	local parts = 0
	for _, child in tool:GetChildren() do
		parts += if child:IsA("BasePart") then 1 else 0
	end
	return parts >= ((body:GetAttribute("Parts") or 0) :: number)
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
			local slide = part:FindFirstChild("SlideWeld")
			if slide then
				copy:SetAttribute("SlideTravel", slide:GetAttribute("Travel")) -- before prepare takes its weld away
				copy:SetAttribute("SlideByHand", slide:GetAttribute("ByHand"))
				copy:SetAttribute("SlideTurns", slide:GetAttribute("Hinge") ~= nil)
			end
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
	local anchor, muzzleFx = buildEffectsAnchor()
	local gunType = tool:GetAttribute("GunType")
	local cfg = if gunType then GunConfig[gunType] else nil
	local viewmodel = {
		model = model,
		anchor = anchor,
		muzzleFx = muzzleFx, -- attach muzzle effects here
		gun = gunModel,
		body = body,
		muzzle = body:FindFirstChild("Muzzle"),
		shell = gunModel:FindFirstChild("shell"),
		mag = mag,
		magRest = mag and body.CFrame:ToObjectSpace(mag.CFrame), -- where it sits, in the body's space
		magPose = nil, -- while reloading: where it is instead
		wrist = nil :: Vector3?, -- the right hand, as the rear sight sees it (GunKick)
		rock = nil :: CFrame?, -- while reloading: how the left hand's work moves the gun (ReloadPose.jolt)
		staysOpen = false, -- and whether the slide or bolt of one that had run dry is still back
		lid = nil :: any, -- a belt's: { part, rest, pose }
		belt = nil :: any, -- { part, rest }
		left = nil, -- while reloading: the left hand's pose in the body's space
		letGo = 0, -- how far the left hand has let go of the gun, 0 to 1
		loading = 0, -- how far they go along with one turned aside to load it (Arms in ReloadHolds) or to work its bolt (RackPose)
		loadingArms = nil :: any, -- and how
		loose = 0, -- how far the arms go along with a gun that is looked over, 0 to 1 (loosen)
		followed = nil :: any, -- and how (InspectPose.Arms)
		lone = cfg ~= nil and cfg.OneHanded == true, -- held in the right hand alone
		support = nil :: any, -- of such a one, where the left hand closes round the right one to aim, and its fingers (AimBothHands)
		seen = if cfg then cfg.HipOffset * body.PivotOffset:Inverse() else nil, -- its body, held at the hip (camera space)
		right = nil, -- while working a lever: the right hand's
		reloadAnim = nil,
		shellAnim = nil,
		arms = {},
		slides = {}, -- parts that go back when it fires: { part, rest (in the body's space), travel, byHand (only when pulled), hinge (a lever: what it turns about) }
		folds = {}, -- parts of a butterfly knife that turn: { part, rest (in the body's space), of (its Fold in KnifeConfig) }
		turned = nil, -- by how much each does now, by that name; nil: open
		slide = 0, -- how far back, 0 to 1
		pulled = 0, -- the same, by hand
		rack = nil, -- the left hand's poses for pulling it back
		rackTurn = CFrame.identity,
		racking = false, -- the hand is doing so
		-- the new hands' fingers (HandPose)
		grips = HandGrips[gunType or ""], -- how they hold it
		fingers = {} :: { [string]: HandPose.Pose }, -- what they are doing instead, by side
		sidearm = cfg ~= nil and cfg.BodyHold.Stance == 0, -- held like a pistol
		thumb = 0, -- how far the right one is on the magazine's catch, 0 to 1
		shotAt = -math.huge, -- os.clock() of the last shot
		offTrigger = 0, -- 0 the index finger on the trigger, 1 off it
		idle = false, -- the gun isn't ready to fire: off it goes
		posedAt = os.clock(),
		bent = {}, -- what the fingers were last bent for (poseFingers)
		posed = nil, -- and all of it posed for (isStill); nil: to be posed whatever it is
	}
	local hinge = body:FindFirstChild("Rack")
	for _, part in gunModel:GetChildren() do
		local travel = part:GetAttribute("SlideTravel")
		if part:IsA("BasePart") and travel then
			table.insert(viewmodel.slides, {
				part = part,
				rest = body.CFrame:ToObjectSpace(part.CFrame),
				travel = travel,
				byHand = part:GetAttribute("SlideByHand") == true,
				hinge = if part:GetAttribute("SlideTurns") and hinge then hinge.CFrame else nil,
			})
		end
		local fold = part:GetAttribute(KnifeConfig.FoldAttribute)
		if part:IsA("BasePart") and fold then
			table.insert(viewmodel.folds, { part = part, rest = body.CFrame:ToObjectSpace(part.CFrame), of = fold })
		end
	end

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
			end
		end
		dress(armsModel, character)
		viewmodel.skin = PlayerBody.arms(armsModel, character, viewmodel.arms, armsConfig.Scale or 1, tool) -- the new body's, over them
		if viewmodel.skin then
			SwingController.draw(viewmodel.skin)
		end

		-- the new hands lie on the gun itself, a little off where the old ones go (HandGrips), and all the left one does starts there
		local rightGrip, leftGrip = body:FindFirstChild("RightGrip"), body:FindFirstChild("LeftGrip")
		local right, left = rightGrip and rightGrip.CFrame, leftGrip and leftGrip.CFrame
		local grips = viewmodel.grips
		if viewmodel.skin and grips then
			if right and grips.RightAt then
				rightGrip.CFrame = right * HandPose.place(grips.RightAt)
			end
			if left and grips.LeftAt then
				leftGrip.CFrame = left * HandPose.place(grips.LeftAt)
			end
		end
		if left and cfg and cfg.OneHanded then -- it hangs down by our side, and only comes up to load it
			local seen = cfg.HipOffset * body.PivotOffset:Inverse()
			if cfg.AimBothHands then
				viewmodel.support = { at = leftGrip.CFrame, fingers = grips and grips.Left or HandPose.Poses.Relaxed }
			end
			leftGrip.CFrame = left.Rotation + seen:Inverse() * HANGS
			if grips then
				grips = table.clone(grips)
				grips.Left, grips.LeftAt = HandPose.Poses.Relaxed, nil
				viewmodel.grips = grips
			end
		end
		if rightGrip then
			viewmodel.wrist = body.PivotOffset:PointToObjectSpace(rightGrip.CFrame.Position)
		end
		local last = viewmodel.arms[#viewmodel.arms]
		if last and last.side == "Left" then
			local hold = ReloadHolds.of(gunType)
			local color = shellColor or (if hold and hold.Kind == "Shell" and cfg then cfg.CasingColor or BRASS else nil)
			if color and right then
				viewmodel.shellAnim = buildShellAnim(right, leftGrip.CFrame, gunModel, color, gunType)
			end
			if right then
				local rack = body:FindFirstChild("Rack")
				local raised = not RackPose.byHand(tool)
				viewmodel.rack = RackPose.poses(leftGrip.CFrame, rack, rightGrip.CFrame, raised)
				viewmodel.rackTurn = RackPose.turned(rack, raised)
			end
			if mag then
				for _, part in if hold and hold.Lid then gunModel:GetChildren() else {} do
					local mesh = if part:IsA("MeshPart") then part.MeshId else ""
					local key = if mesh:find(hold.LidMesh, 1, true) then "lid" elseif mesh:find(hold.BeltMesh, 1, true) then "belt" else nil
					if key then
						viewmodel[key] = { part = part, rest = body.CFrame:ToObjectSpace(part.CFrame) }
					end
				end
				viewmodel.reloadAnim = {
					poses = ReloadPose.magazine(leftGrip.CFrame, viewmodel.magRest, {
						Gun = tool:GetAttribute("Grips") or gunType,
						Size = mag.Size,
						Rack = body:FindFirstChild("Rack"),
						ByHand = RackPose.byHand(tool),
						Lid = viewmodel.lid ~= nil,
					}),
					last = 0,
					dry = false,
				}
			end
		end
		armsModel.Parent = model
	end

	-- red dots' reticles (GunBuilder): drawn over the ViewportFrame, which can only draw them lit like the gun, dim
	viewmodel.reticles = {}
	for _, part in gunModel:GetChildren() do
		local decal = part.Name == "ProjectorSight" and part:FindFirstChildOfClass("Decal")
		if decal then
			decal.Transparency = 1
			local label = Instance.new("ImageLabel")
			label.Name = "Reticle"
			label.BackgroundTransparency = 1
			label.Image = decal.Texture
			label.ImageColor3 = decal.Color3
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.ZIndex = 2
			label.Visible = false
			label.Parent = screen
			table.insert(viewmodel.reticles, { part = part, face = decal.Face, label = label })
		end
	end

	model.Parent = screenWorld
	return viewmodel
end

local LET_GO = CFrame.new(-1.1, -2.1, -0.9) -- where the left hand is once it has let go: out of sight (in camera space)

local RETICLE_SEEN = math.cos(math.rad(1.5)) -- the eye this near the sight's line sees all of its reticle
local RETICLE_GONE = math.cos(math.rad(5)) -- and none of it this far off

-- Puts each red dot's reticle where its sight shows it on screen: seen through the sight only, so it fades in as the
-- eye comes onto the sight's line.
local function placeReticles(viewmodel)
	local size = screen.AbsoluteSize
	local view = screenCamera.CFrame
	local perStud = size.Y / 2 / math.tan(math.rad(screenCamera.FieldOfView / 2))
	for _, reticle in viewmodel.reticles do
		local part, label = reticle.part, reticle.label
		local normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(reticle.face))
		local face = part.Position + normal * (part.Size.Z / 2)
		local toEye = view.Position - face
		local seen = view:PointToObjectSpace(face)
		local depth = -seen.Z
		local along = toEye.Unit:Dot(normal)
		if viewmodel.noReticle or depth <= 0 or along <= RETICLE_GONE or not viewmodel.model.Parent then
			label.Visible = false
			continue
		end
		-- (by hand: a camera of a ViewportFrame's can't say where things are on screen)
		label.Position = UDim2.fromOffset(size.X / 2 + seen.X * perStud / depth, size.Y / 2 - seen.Y * perStud / depth)
		local across = part.Size.X * perStud / depth
		label.Size = UDim2.fromOffset(across, across)
		label.ImageTransparency = 1 - math.clamp((along - RETICLE_GONE) / (RETICLE_SEEN - RETICLE_GONE), 0, 1)
		label.Visible = true
	end
end

-- Whether it has a holosight, and whether that one's reticle may be seen (GunHud.reticle): from the next pivotTo on.
function ViewmodelController.hasReticle(_self, viewmodel): boolean
	return #viewmodel.reticles > 0
end
function ViewmodelController.showReticle(_self, viewmodel, shown: boolean)
	viewmodel.noReticle = not shown
end

-- Where something on the viewmodel has to be in the world to show up at the same spot and size on
-- screen: on a wide window the two are drawn with different fields of view, so it goes further out.
function ViewmodelController.toWorld(_self, cframe: CFrame): CFrame
	local ratio = math.tan(math.rad(CameraController:viewmodelFov() / 2)) / math.tan(math.rad(camera.FieldOfView / 2))
	local at = camera.CFrame:PointToObjectSpace(cframe.Position)
	return cframe.Rotation + camera.CFrame:PointToWorldSpace(Vector3.new(at.X, at.Y, at.Z * ratio))
end

local STILL = 1e-4 -- studs (and as far for the ways it points): less than can be seen
local LOWERED = CFrame.new(0.15, -1.9, 0.3) * CFrame.Angles(math.rad(-35), 0, 0) -- where what is held goes, put down

-- How far the left hand has come up round the right one, with a gun held in that alone: 0 at the hip, 1 aiming.
local function supported(viewmodel): number
	local up = if viewmodel.support then math.clamp(viewmodel.aim or 0, 0, 1) else 0
	return up * up * (3 - 2 * up)
end
local ROUND = Vector3.new(-0.12, -0.05, 0) -- and how far to the left of the straight way there it goes, halfway (camera space)

-- Bends the fingers of the new hands: on the gun, or doing whatever they are busy with. Returns whether they are still:
-- they stay like this until something else changes.
local function poseFingers(viewmodel): boolean
	local grips = viewmodel.grips
	if not viewmodel.skin or not grips then
		return true -- (PlayerBody.hold closed them once and for all)
	end
	local now = os.clock()
	local dt = now - viewmodel.posedAt
	viewmodel.posedAt = now
	local right = viewmodel.fingers.Right
	local onTrigger = not right and grips.Left ~= nil -- a gun
	local still, pulled = true, 0
	if onTrigger then
		local busy = viewmodel.idle or viewmodel.racking or viewmodel.fingers.Left ~= nil
		local wanted = if busy then 1 else 0
		viewmodel.offTrigger += (wanted - viewmodel.offTrigger) * (1 - math.exp(-OFF_SPEED * dt))
		if math.abs(wanted - viewmodel.offTrigger) < 1e-3 then
			viewmodel.offTrigger = wanted
		end
		local since = now - viewmodel.shotAt
		pulled = if since < PULL_TIME then since / PULL_TIME else 1 - math.clamp((since - PULL_TIME) / PULL_BACK, 0, 1)
		still = viewmodel.offTrigger == wanted and since >= PULL_TIME + PULL_BACK
	end
	local open = math.max(viewmodel.letGo, ViewmodelController.leftAway)
	local both = supported(viewmodel)
	local bent = viewmodel.bent
	if
		bent.grips == grips
		and bent.right == right
		and bent.left == viewmodel.fingers.Left
		and bent.offTrigger == viewmodel.offTrigger
		and bent.pulled == pulled
		and bent.thumb == viewmodel.thumb
		and bent.open == open
		and bent.both == both
	then
		return still
	end
	bent.grips, bent.right, bent.left = grips, right, viewmodel.fingers.Left
	bent.offTrigger, bent.pulled, bent.thumb, bent.open = viewmodel.offTrigger, pulled, viewmodel.thumb, open
	bent.both = both
	if not right then
		right = grips.Right
		if onTrigger then
			local index = { 0, 0, 0, right[4] }
			for joint = 1, 3 do
				index[joint] = math.max(right[joint] + WAITING[joint] + (PULLING[joint] - WAITING[joint]) * pulled, math.min(right[joint], 0))
			end
			right = HandPose.index(right, index, 1)
			right = HandPose.index(right, grips.IndexOff or OFF_TRIGGER, viewmodel.offTrigger)
			if viewmodel.thumb > 0 then
				right = HandPose.thumb(right, CATCH, viewmodel.thumb)
			end
		end
	end
	PlayerBody.fingers(viewmodel.skin, "Right", right)
	if grips.Left then
		local left = viewmodel.fingers.Left or grips.Left
		if both > 0 then
			left = HandPose.roll(left, viewmodel.support.fingers, both)
		end
		PlayerBody.fingers(viewmodel.skin, "Left", HandPose.roll(left, HandPose.Poses.Relaxed, open, true))
	end
	return still
end

-- An arm that goes along with what its hand holds, `loose` (0 to 1) of the way: from another shoulder, and with the elbow
-- behind the hand, a little to the little finger's side and hanging down, so that the wrist stays nearly straight. The
-- shoulder and the way the elbow bends, in camera space, for a `hand` that is there.
local LEAN = 0.35
local HANGING = { Right = Vector3.new(0.15, -0.24, 0), Left = Vector3.new(-0.15, -0.24, 0) }
local function follow(arm: any, hand: CFrame, loose: number, arms: any): (Vector3, Vector3)
	local shoulder = arm.shoulder:Lerp(arms[arm.side], loose)
	local behind = hand * arm.wristC + (hand.YVector + hand.ZVector * LEAN).Unit * arm.lowerLength
	return shoulder, arm.pole.Unit:Lerp((behind - shoulder).Unit + HANGING[arm.side], loose)
end

local function near(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < STILL
		and (a.LookVector - b.LookVector).Magnitude < STILL
		and (a.UpVector - b.UpVector).Magnitude < STILL
end

-- Whether it would be posed just as it is: `seen` is where it goes in camera space, `view` the camera. It is measured from
-- when it was last posed, so that it can't creep away.
local function isStill(viewmodel, seen: CFrame, view: CFrame, side: CFrame): boolean
	local posed = viewmodel.posed
	for _, arm in viewmodel.arms do
		if arm.gripped ~= arm.grip.CFrame then
			return false -- the place for the hand was moved (KnifeController)
		end
	end
	return posed ~= nil
		and posed.still
		and near(posed.seen, seen)
		and near(posed.view, view)
		and near(screenCamera.CFrame, view) -- (something else that is held may have moved it)
		and posed.side == side
		and posed.left == viewmodel.left
		and posed.right == viewmodel.right
		and posed.magPose == viewmodel.magPose
		and posed.slide == viewmodel.slide
		and posed.pulled == viewmodel.pulled
		and posed.turned == viewmodel.turned
		and posed.letGo == math.max(viewmodel.letGo, ViewmodelController.leftAway)
		and posed.loose == viewmodel.loose
		and posed.both == supported(viewmodel)
		and posed.noReticle == viewmodel.noReticle
		-- the fingers
		and posed.grips == viewmodel.grips
		and posed.rightFingers == viewmodel.fingers.Right
		and posed.leftFingers == viewmodel.fingers.Left
		and posed.thumb == viewmodel.thumb
		and posed.shotAt == viewmodel.shotAt
		and posed.idle == viewmodel.idle
		and posed.racking == viewmodel.racking
		-- the screen
		and posed.fov == CameraController:viewmodelFov()
		and posed.worldFov == camera.FieldOfView
		and posed.size == screen.AbsoluteSize
end

-- Puts the gun's rear sight at `cframe`, then poses the magazine and the arms onto it. `viewmodel.aim`, if set, is how far
-- it is up at the eye (0 to 1): the player's own place for it, to the left or right (ViewmodelSettings), is for the hip.
function ViewmodelController.pivotTo(_self, viewmodel, cframe: CFrame)
	if viewmodel.rock then
		cframe *= viewmodel.rock
	end
	if ViewmodelController.jolt ~= CFrame.identity and not viewmodel.loneLeft then
		cframe = camera.CFrame * ViewmodelController.jolt * camera.CFrame:ToObjectSpace(cframe)
	end
	local view = camera.CFrame
	local side = CFrame.identity
	if not viewmodel.loneLeft then
		side = CFrame.new(ViewmodelSettings.side * (1 - math.clamp(viewmodel.aim or 0, 0, 1)), 0, 0)
		local seen = side * view:ToObjectSpace(cframe)
		local down = ViewmodelController.putDown
		if down > 0 and not viewmodel.staysUp then
			seen = CFrame.identity:Lerp(LOWERED, down) * seen
		end
		cframe = view * seen
	end
	local seen = view:ToObjectSpace(cframe)
	if isStill(viewmodel, seen, view, side) then
		viewmodel.posedAt = os.clock()
		return
	end
	viewmodel.gun:PivotTo(cframe)
	local body = viewmodel.body.CFrame
	if viewmodel.mag then
		viewmodel.mag.CFrame = body * (viewmodel.magPose or viewmodel.magRest)
	end
	local lid, belt = viewmodel.lid, viewmodel.belt
	if lid then
		lid.part.CFrame = body * (lid.pose or lid.rest)
	end
	if belt then -- it goes with its box
		belt.part.CFrame = viewmodel.mag.CFrame * viewmodel.magRest:Inverse() * belt.rest
		belt.part.LocalTransparencyModifier = viewmodel.mag.LocalTransparencyModifier
	end
	for _, s in viewmodel.slides do
		if s.hinge then
			s.part.CFrame = body * RackPose.swing(s.hinge, viewmodel.pulled, s.rest)
			continue
		end
		local back = if s.byHand then viewmodel.pulled else math.max(viewmodel.slide, viewmodel.pulled)
		s.part.CFrame = (body * s.rest) + body.ZVector * (s.travel * back)
	end
	for _, fold in viewmodel.folds do
		fold.part.CFrame = body * (viewmodel.turned and viewmodel.turned[fold.of] or CFrame.identity) * fold.rest
	end
	screenCamera.CFrame = view
	screenCamera.FieldOfView = CameraController:viewmodelFov()
	local both = supported(viewmodel)
	for _, arm in viewmodel.arms do
		local pose = if arm.side == "Left" then viewmodel.left else viewmodel.right
		local target = if pose then body * pose else arm.grip.WorldCFrame
		if both > 0 and arm.side == "Left" then
			target = target:Lerp(body * viewmodel.support.at, both) + view:VectorToWorldSpace(ROUND * math.sin(math.pi * both))
		end
		local letGo = if viewmodel.loneLeft then 0 else math.max(viewmodel.letGo, ViewmodelController.leftAway)
		local loose, arms = viewmodel.loose, viewmodel.followed
		if loose > 0 and arm.side == "Left" and viewmodel.seen then
			-- looked over: the hand turns to how it hangs as it lets go, always the same way round from how it holds the gun
			letGo = if viewmodel.lone then math.max(letGo, loose) else letGo
			local at = view:ToObjectSpace(target)
			local rest = (viewmodel.seen * arm.grip.CFrame).Rotation
			local turned = CFrame.identity:Lerp(at.Rotation * rest:Inverse(), 1 - letGo) * rest:Lerp(arms.Hangs, letGo)
			target = view * (turned + at.Position:Lerp(LET_GO.Position, letGo))
		elseif arm.side == "Left" and letGo > 0 then
			target = target:Lerp(view * LET_GO * view:ToObjectSpace(target).Rotation, letGo)
		end
		arm.gripped = arm.grip.CFrame
		arm.hand.CFrame = target * CFrame.new(-arm.gripC)
		local shoulder, pole = arm.shoulder, arm.pole
		if viewmodel.loading > loose then
			loose, arms = viewmodel.loading, viewmodel.loadingArms
		end
		if loose > 0 then
			shoulder, pole = follow(arm, view:ToObjectSpace(arm.hand.CFrame), loose, arms)
		end
		arm.upper.CFrame, arm.lower.CFrame = LimbIK.solve(arm, arm.hand.CFrame, view * side * shoulder, view:VectorToWorldSpace(pole))
	end
	local still = poseFingers(viewmodel)
	if viewmodel.skin then
		PlayerBody.pose(viewmodel.skin, view)
	end
	if viewmodel.muzzle then
		viewmodel.anchor.CFrame = ViewmodelController:toWorld(viewmodel.muzzle.WorldCFrame)
	end
	if viewmodel.reticles then
		placeReticles(viewmodel)
	end
	local posed = viewmodel.posed or {}
	viewmodel.posed = posed
	posed.still, posed.seen, posed.view, posed.side = still, seen, view, side
	posed.left, posed.right, posed.magPose = viewmodel.left, viewmodel.right, viewmodel.magPose
	posed.slide, posed.pulled, posed.turned = viewmodel.slide, viewmodel.pulled, viewmodel.turned
	posed.letGo, posed.noReticle = math.max(viewmodel.letGo, ViewmodelController.leftAway), viewmodel.noReticle
	posed.loose, posed.both = viewmodel.loose, both
	posed.grips, posed.rightFingers, posed.leftFingers = viewmodel.grips, viewmodel.fingers.Right, viewmodel.fingers.Left
	posed.thumb, posed.shotAt, posed.idle, posed.racking = viewmodel.thumb, viewmodel.shotAt, viewmodel.idle, viewmodel.racking
	posed.fov, posed.worldFov, posed.size = CameraController:viewmodelFov(), camera.FieldOfView, screen.AbsoluteSize
end

-- Puts a grenade or gadget where `frame` (Shared/GadgetPose) has it, the hands and fingers on it, `sway` on top. Once it
-- has left the hand it isn't seen any more, but for a grenade's pin and lever.
function ViewmodelController.handle(self, viewmodel, frame: GadgetPose.Frame, sway: CFrame)
	viewmodel.right, viewmodel.left = frame.right, frame.left
	viewmodel.grips = { Right = frame.rightFingers, Left = frame.leftFingers }
	viewmodel.fingers.Right, viewmodel.fingers.Left = frame.rightFingers, frame.leftFingers
	if frame.gone and not viewmodel.emptied then
		viewmodel.emptied = true
		for _, part in viewmodel.gun:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "Pin" and part.Name ~= "Lever" then
				part.Transparency = 1
			end
		end
	end
	viewmodel.aim = frame.middle or 0
	self:pivotTo(viewmodel, camera.CFrame * frame.at * sway)
end

-- Poses the left hand and the magazine `progress` (0 to 1) of the way through a reload;
-- nil puts them back. Returns how far the gun should turn toward the hand (0 to 1) and the
-- step passed since the last call, if any: "out" (the old magazine let go), "new" (a fresh
-- one in hand) or "in" (seated). `dry`: the gun has run out; its slide or bolt stays open (`staysOpen`) until the end.
function ViewmodelController.reload(self, viewmodel, progress: number?, dry: boolean?): (number, string?)
	local anim = viewmodel.reloadAnim
	local mag = viewmodel.mag
	if progress == nil then
		viewmodel.left = nil
		viewmodel.fingers.Left = nil
		viewmodel.thumb = 0
		viewmodel.magPose = nil
		viewmodel.rock, viewmodel.staysOpen, viewmodel.pulled = nil, false, 0
		if viewmodel.lid then
			viewmodel.lid.pose = nil
		end
		if mag then
			mag.LocalTransparencyModifier = 0
		end
		if anim then
			anim.last = 0
		elseif viewmodel.shellAnim then
			self:loadShells(viewmodel, 0)
		end
		return 0, nil
	end

	local tilt = ReloadPose.magazineTilt(progress)
	if not anim then
		if viewmodel.shellAnim then -- one cartridge after another
			local alpha, cycle = ReloadPose.rounds(progress)
			self:loadShells(viewmodel, alpha, cycle)
			return alpha, nil
		end
		return tilt, nil
	end
	if anim.last == 0 then
		anim.dry = dry == true
	end

	local poses = anim.poses
	local hand = ReloadPose.magazineHand(poses, progress, anim.dry)
	viewmodel.left = hand
	local grips = viewmodel.grips
	if grips and grips.Left then
		viewmodel.fingers.Left = ReloadPose.magazineFingers(grips.Left, progress, poses, anim.dry)
		viewmodel.thumb = if viewmodel.sidearm then ReloadPose.catch(progress, anim.dry) else 0
	end
	local at, seen = ReloadPose.magazineAt(poses, viewmodel.magRest, progress, hand)
	viewmodel.magPose = at
	mag.LocalTransparencyModifier = if seen then 0 else 1
	viewmodel.rock = ReloadPose.jolt(poses, progress, anim.dry)
	viewmodel.staysOpen = anim.dry and ReloadPose.isOpen(poses, progress)
	viewmodel.pulled = if anim.dry then ReloadPose.pulled(poses, progress) else 0
	if viewmodel.lid then
		viewmodel.lid.pose = ReloadPose.lidded(poses, progress, viewmodel.lid.rest)
	end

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
-- how far through the current shell it is (0 to 1): up from the pouch, push it in, back down; nil once it is done, and it
-- goes back from where it was.
function ViewmodelController.loadShells(_self, viewmodel, alpha: number, cycle: number?)
	local anim = viewmodel.shellAnim
	if not anim then
		return
	end
	if alpha < 0.01 then
		viewmodel.left = nil
		viewmodel.loading = 0
		viewmodel.fingers.Left = nil
		ReloadPose.showShell(anim.shell, false)
		return
	end
	local at: number = cycle or anim.cycle
	anim.cycle = at
	viewmodel.left = ReloadPose.shellHand(anim.poses, alpha, at)
	viewmodel.loading = if anim.poses.arms then alpha * alpha * (3 - 2 * alpha) else 0
	viewmodel.loadingArms = anim.poses.arms
	if viewmodel.grips and viewmodel.grips.Left then
		viewmodel.fingers.Left = ReloadPose.shellFingers(viewmodel.grips.Left, alpha, at, anim.poses)
	end
	ReloadPose.showShell(anim.shell, ReloadPose.hasShell(at) and alpha > 0.5, viewmodel.body.CFrame * ReloadPose.shellAt(viewmodel.left, anim.poses, at))
end

-- Poses the left hand and the slide or bolt `progress` (0 to 1) of the way through drawing the gun; nil when that is
-- done. Returns how far the gun should be turned to its rackTurn (0 to 1). Comes after loadShells and reload.
function ViewmodelController.pullBack(_self, viewmodel, progress: number?): number
	if not progress or not viewmodel.rack then
		if viewmodel.racking then
			viewmodel.racking = false
			viewmodel.fingers.Left = nil
			viewmodel.left = nil
			viewmodel.right = nil
			viewmodel.pulled = 0
			if viewmodel.rack and viewmodel.rack.bolt then
				viewmodel.fingers.Right = nil
				viewmodel.loading = 0
			end
		end
		return 0
	end
	viewmodel.racking = true
	local raised = viewmodel.rack.raised ~= nil
	viewmodel.left = RackPose.hand(viewmodel.rack, progress)
	viewmodel.right = RackPose.right(viewmodel.rack, progress)
	if viewmodel.grips and viewmodel.grips.Left then
		viewmodel.fingers.Left = RackPose.fingers(viewmodel.body:FindFirstChild("Rack"), viewmodel.grips.Left, progress, raised)
	end
	if viewmodel.rack.bolt then
		if viewmodel.grips and viewmodel.grips.Left then
			viewmodel.fingers.Right = RackPose.rightFingers(viewmodel.rack, viewmodel.grips.Right, progress)
		end
		viewmodel.loading, viewmodel.loadingArms = RackPose.boltLoose(progress), RackPose.BoltArms
		viewmodel.pulled = RackPose.boltPull(progress)
		return RackPose.boltTilt(progress)
	end
	viewmodel.pulled = if raised then 0 else RackPose.pull(progress, viewmodel.rack.lever ~= nil)
	return RackPose.tilt(progress, raised)
end

-- The gun has just fired: the finger pulls the trigger.
function ViewmodelController.shot(_self, viewmodel)
	viewmodel.shotAt = os.clock()
end

-- Whether the gun is being looked over, say, and not about to fire: the finger comes off the trigger.
function ViewmodelController.setIdle(_self, viewmodel, idle: boolean)
	viewmodel.idle = idle
end

-- The field of view things in our hands are drawn with.
function ViewmodelController.fov(): number
	return CameraController:viewmodelFov()
end

-- How far the left hand is off whatever is held, 0 to 1, because it is busy: GrappleArmController's own arm (a viewmodel
-- with `loneLeft`) is up instead.
ViewmodelController.leftAway = 0

-- How far what is held is down out of sight, 0 to 1, because both hands are busy with something else: a viewmodel with
-- `staysUp` (BombController's, defusing).
ViewmodelController.putDown = 0

-- How far what is held is thrown about, in camera space (GrappleWhipController).
ViewmodelController.jolt = CFrame.identity

-- Takes the left hand off the gun, down out of sight: how far, 0 to 1, from the next pivotTo on.
function ViewmodelController.letGo(_self, viewmodel, amount: number)
	viewmodel.letGo = math.clamp(amount, 0, 1)
end

-- Lets the elbows and shoulders go along with a gun that is looked over (InspectPose.arms), from the next pivotTo on.
function ViewmodelController.loosen(_self, viewmodel, amount: number, arms: any?)
	viewmodel.loose, viewmodel.followed = if arms then amount else 0, arms
end

-- How far back the slide is (0 to 1), for the next pivotTo.
function ViewmodelController.setSlide(_self, viewmodel, amount: number)
	viewmodel.slide = amount
end

function ViewmodelController.setVisible(_self, viewmodel, visible: boolean)
	local parent = if visible then screenWorld else nil
	if viewmodel.model.Parent == parent then
		return
	end
	viewmodel.model.Parent = parent
	viewmodel.posed = nil
	for _, reticle in viewmodel.reticles or {} do
		reticle.label.Visible = reticle.label.Visible and visible
	end
end

-- Everything in our hands at once: hidden while the shop is open.
function ViewmodelController.hideAll(_self, hidden: boolean)
	screen.Enabled = not hidden
end

function ViewmodelController.destroy(_self, viewmodel)
	viewmodel.model:Destroy()
	viewmodel.anchor:Destroy()
	for _, reticle in viewmodel.reticles or {} do
		reticle.label:Destroy()
	end
end

function ViewmodelController.init(_self)
	buildScreen()
	-- so the meshes of a gun, knife or grenade are there the first time it is taken out
	task.spawn(function()
		local models = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Models")
		ContentProvider:PreloadAsync({ models })
	end)
end

return ViewmodelController
