-- The kill cam (FLAGS.KILL_CAM, 1v1s): after you are killed, a replay of the last few seconds through your killer's
-- eyes, with the two of you drawn as plain figures moving the way they did. ReplayService sends what was recorded.
-- Then the view goes back to the normal one for your body (DeathCameraController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunStats = require(Shared:WaitForChild("GunStats"))
local Locomotion = require(Shared:WaitForChild("Locomotion"))
local Slide = require(Shared:WaitForChild("Slide"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local Game = script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game")
local GunHud = require(Game:WaitForChild("GunHud"))
local NoiseOverlay = require(Game:WaitForChild("NoiseOverlay"))

local EffectsController = require(script.Parent.EffectsController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local CameraController = require(script.Parent.CameraController)

local camera = workspace.CurrentCamera
local EYE = 1.6 -- studs above the root's middle (the root sits at about hip height)
local FALL_TIME = 0.6 -- seconds the killed figure takes to be knocked to the floor
local HOLD = 2 -- seconds it stays lying there before the kill cam ends
local CROUCH_DROP = 1.3 -- studs the body comes down crouching (MovementConfig.CrouchDrop)
local SPEED = 1 -- how fast the replay plays
local SKIP_AFTER = 1 -- seconds before space skips it
local rng = Random.new()

type Frames = { { number } }

-- Roblox's own R15 animations: the replayed figure does what the recording says. Walking and running are
-- Shared/Locomotion's.
local ANIMATIONS = {
	idle = "rbxassetid://507766388",
	jump = "rbxassetid://507765000",
	fall = "rbxassetid://507767968",
}
local WALK_SPEED = 1.5 -- studs/second from which it walks or runs

local KillCamController = {}

KillCamController.active = false -- read by the effects, which are left out while it is playing

-- The recorded values at `time` (seconds before the kill, negative), blended between the two nearest frames.
local function sample(frames: Frames, time: number): (Vector3?, number, number, number)
	if #frames == 0 then
		return nil, 0, 0, 0
	end
	local before, after = frames[1], frames[#frames]
	local at = 1
	for index = 1, #frames - 1 do
		if frames[index][1] <= time and frames[index + 1][1] >= time then
			before, after = frames[index], frames[index + 1]
			at = index
			break
		end
	end
	if time >= frames[#frames][1] then
		at = #frames
	end
	local span = after[1] - before[1]
	local a = if span > 1e-4 then math.clamp((time - before[1]) / span, 0, 1) else 0
	local position = Vector3.new(before[2], before[3], before[4]):Lerp(Vector3.new(after[2], after[3], after[4]), a)
	local turn = (after[5] - before[5] + math.pi) % (2 * math.pi) - math.pi -- the short way round
	return position, before[5] + turn * a, before[6] + (after[6] - before[6]) * a, at
end

local function figure(color: Color3): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, offset: Vector3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Size = size
		p.Shape = shape or Enum.PartType.Block
		p:SetAttribute("Offset", offset)
		p.Parent = model
		return p
	end
	part("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0.5, 0))
	part("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 2, 0), Enum.PartType.Ball)
	part("LegL", Vector3.new(0.9, 2, 1), Vector3.new(-0.5, -1.5, 0))
	part("LegR", Vector3.new(0.9, 2, 1), Vector3.new(0.5, -1.5, 0))
	return model
end

local function place(model: Model, base: CFrame)
	if model:GetAttribute("Avatar") then
		model:PivotTo(base) -- the real model, pivoted on its root part
		return
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CFrame = base * CFrame.new(part:GetAttribute("Offset") :: Vector3)
		end
	end
end

local function banner(killer: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "KillCam"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	NoiseOverlay.add(gui) -- film grain over the replay, under the words
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.12)
	label.Size = UDim2.fromOffset(500, 40)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 28
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = "KILL CAM"
	label.Parent = gui
	local who = label:Clone()
	who.Position = UDim2.fromScale(0.5, 0.12) + UDim2.fromOffset(0, 38)
	who.TextSize = 18
	who.Font = Enum.Font.GothamBold
	who.Text = `killed by {killer}`
	who.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Called by ReplayService.
function KillCamController.play(self, killer: string, theirs: Frames, ours: Frames, marks: Frames?, shotList: Frames?, guns: Instance?, account: string?)
	if KillCamController.active or #theirs < 2 then
		self.networker:fire("done") -- nothing to show: the next life can start
		return
	end
	KillCamController.active = true
	EffectsController.muted = true
	-- the guns come as copies in a folder: wait for them to have arrived (the folder itself may be late)
	guns = guns or ReplicatedStorage:WaitForChild("KillCamGuns", 3)
	if guns then
		local waited: { [number]: boolean } = {}
		for _, frame in theirs do
			local id = frame[7]
			if id and id > 0 and not waited[id] then
				waited[id] = true
				local tool = guns:WaitForChild(tostring(id), 3)
				if tool then
					tool:WaitForChild("gun", 2) -- its parts
				else
					warn(`KillCam: gun {id} never arrived`)
				end
			end
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "KillCamFigures"
	folder.Parent = workspace
	local tracks: { [string]: AnimationTrack } = {}
	local playing: string? = nil
	local steps: any = nil -- from Locomotion, once the model is loaded
	local rootHeight = 3 -- studs from the floor up to the figure's root, standing
	local joints: { [string]: Motor6D } = {} -- the legs' joints, bent for crouching
	local crouchAlpha = 0
	local flinch = Springs.new(0, 22, 0.35) -- a jolt backwards when the killer's bullets land
	local fallDir: Vector3? = nil -- the way the body goes down: away from the killer
	local victim = figure(Color3.fromRGB(70, 130, 255)) -- until our own model is made
	victim.Parent = folder
	task.spawn(function()
		-- the target dummies' model (ReplayService puts a copy where we can get it), or a plain rig without it
		local template = ReplicatedStorage:WaitForChild("KillCamDummy", 5)
		local ok, model = true, if template then template:Clone() else nil
		if not model then
			ok, model = pcall(function()
				return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
			end)
		end
		if not ok or not model or not folder.Parent then
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.EvaluateStateMachine = false
		end
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				-- only the root is held; the rest hang off its joints, so the animations can move them
				item.Anchored = item.Name == "HumanoidRootPart"
				item.CanCollide = false
				item.CanQuery = false
				item.CanTouch = false
			end
		end
		if humanoid then
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = humanoid
			steps = Locomotion.new(animator, humanoid)
			for name, id in ANIMATIONS do
				local animation = Instance.new("Animation")
				animation.AnimationId = id
				local loaded, track = pcall(animator.LoadAnimation, animator, animation)
				if loaded and track then
					track.Looped = true
					track.Priority = if name == "idle" then Enum.AnimationPriority.Idle elseif name == "jump" or name == "fall" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
					track.Looped = name ~= "jump"
					tracks[name] = track
				end
			end
		end
		for _, name in { "LeftHip", "RightHip", "LeftKnee", "RightKnee" } do
			local joint = model:FindFirstChild(name, true)
			if joint and joint:IsA("Motor6D") then
				joints[name] = joint
			end
		end
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if humanoid and root then
			rootHeight = humanoid.HipHeight + root.Size.Y / 2
		end
		model:SetAttribute("Avatar", true)
		victim:Destroy()
		victim = model
		victim.Parent = folder
	end)
	local gui = banner(killer)
	local markIndex = 1
	local pending: Frames = marks or {}
	GunHud:replay(true)

	-- the killer's gun and hands, doing what they did
	local who = Players:FindFirstChild(account or "")
	local body = if who and who:IsA("Player") then who.Character else nil
	local view: any = nil
	local viewId = 0
	local aimAlpha = 0
	local reloadStart = 0
	local wasReloading = false
	local shotIndex = 1
	local pendingShots: Frames = shotList or {}
	local function newView(tool: Instance)
		local cfg = GunStats.of(tool)
		if not cfg then
			return nil
		end
		local vm = ViewmodelController:build(tool :: Tool, body, cfg.Arms, cfg.ShellTime and cfg.CasingColor)
		if not vm then
			return nil
		end
		if not vm.muzzle then
			ViewmodelController:destroy(vm)
			return nil
		end
		local s = cfg.Springs
		local fxOk, fx = pcall(function()
			return EffectsController:muzzle(vm.muzzleFx)
		end)
		return {
			cfg = cfg,
			vm = vm,
			motion = ViewmodelMotion.new(s),
			aim = Springs.new(0, 5 / cfg.AimTime, s.Aim.Damping),
			pos = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping),
			rot = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping),
			tilt = Springs.new(0, s.Reload.Speed, s.Reload.Damping),
			fx = if fxOk then fx else nil,
			shellAlpha = 0,
			slide = Slide.new(tool:GetAttribute("SlideDelay") :: number?),
		}
	end
	local function clearGun()
		if view then
			ViewmodelController:destroy(view.vm)
			view = nil
		end
		viewId = 0
		CameraController:setFov(CameraController.BaseFov)
	end
	local function setGun(id: number)
		if id == viewId then
			return
		end
		clearGun()
		viewId = id
		aimAlpha, wasReloading = 0, false
		local tool = if id ~= 0 and guns then guns:FindFirstChild(tostring(id)) else nil
		if tool then
			local ok, built = pcall(newView, tool)
			if ok then
				view = built
			else
				warn(`KillCam: could not show the gun: {built}`)
			end
		elseif id ~= 0 then
			warn(`KillCam: no copy of gun {id}`)
		end
	end
	local function approach(current: number, goal: number, dt: number, seconds: number): number
		return current + math.clamp(goal - current, -dt / seconds, dt / seconds)
	end
	-- Every frame: which gun, its shots, its reloads, the sights and the way it moves with the killer.
	local function stepGun(dt: number, clock: number, position: Vector3, index: number)
		local frame = theirs[math.clamp(index, 1, #theirs)]
		setGun(frame[7] or 0)
		while pendingShots[shotIndex] and pendingShots[shotIndex][1] <= clock do
			local shot = pendingShots[shotIndex]
			shotIndex += 1
			local now = view
			if now and shot[2] == viewId then
				if now.fx then
					pcall(EffectsController.muzzleFlash, EffectsController, now.fx, now.cfg)
				end
				now.slide:fire()
				now.pos:kick(Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0.2, 0.6), rng:NextNumber(3, 4)))
				now.rot:kick(Vector3.new(rng:NextNumber(60, 85), rng:NextNumber(-20, 20), rng:NextNumber(-45, 45)))
			end
		end
		local now = view
		if not now then
			return
		end
		local cfg = now.cfg
		local reloading = frame[9] == 1
		if reloading and not wasReloading then
			local first = math.clamp(index, 1, #theirs)
			while first > 1 and theirs[first - 1][9] == 1 do
				first -= 1
			end
			reloadStart = theirs[first][1] -- when it began, which may be before we started watching
		elseif not reloading and wasReloading and not cfg.ShellTime then
			ViewmodelController:reload(now.vm, nil)
		end
		wasReloading = reloading

		local aiming = frame[8] == 1 and not reloading
		aimAlpha = approach(aimAlpha, if aiming then 1 else 0, dt, cfg.AimTime)
		CameraController:setFov(CameraController.BaseFov + (cfg.AimFov - CameraController.BaseFov) * aimAlpha)
		now.aim.target = if aiming then 1 else 0
		local offset = cfg.HipOffset:Lerp(cfg.AimOffset, now.aim:step(dt))
		ViewmodelController:setVisible(now.vm, not (cfg.Scope == true and aimAlpha > 0.85))
		-- how they were moving, for the bobbing, leaning and landings
		local earlier = sample(theirs, clock - 0.1)
		local velocity = if earlier then (position - earlier) / 0.1 else Vector3.zero
		local lowered, moved = now.motion:step(dt, ({ AssemblyLinearVelocity = velocity } :: any), aimAlpha)
		local rot = now.rot:step(dt)
		moved *= CFrame.new(now.pos:step(dt)) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		local tilt, step = 0, nil
		if cfg.ShellTime then
			now.shellAlpha = approach(now.shellAlpha, if reloading then 1 else 0, dt, 0.25)
			tilt = now.shellAlpha
			local loading = math.max(clock - reloadStart - cfg.ShellStart, 0)
			ViewmodelController:loadShells(now.vm, now.shellAlpha, loading / cfg.ShellTime % 1)
		elseif reloading then
			local progress = (clock - reloadStart) / cfg.ReloadTime
			if progress < 1 then
				tilt, step = ViewmodelController:reload(now.vm, progress)
			end
		end
		now.tilt.target = tilt
		tilt = now.tilt:step(dt)
		local dip = lowered * CFrame.identity:Lerp(cfg.ReloadTilt or CFrame.identity, tilt)
		ViewmodelController:setSlide(now.vm, now.slide:step(dt, frame[10] == 1 and not reloading))
		ViewmodelController:pivotTo(now.vm, camera.CFrame * offset * dip * moved)
		if step == "in" then
			now.pos:kick(Vector3.new(0, 1.5, 0))
			now.rot:kick(Vector3.new(45, 0, rng:NextNumber(-20, 20)))
		end
	end

	-- space skips it, after a second
	local startedAt = os.clock()
	local skip = Instance.new("TextLabel")
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.fromScale(0.5, 0.94)
	skip.Size = UDim2.fromOffset(400, 24)
	skip.BackgroundTransparency = 1
	skip.Font = Enum.Font.GothamBold
	skip.TextSize = 16
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.TextTransparency = 0.2
	skip.TextStrokeTransparency = 0.5
	skip.Text = "SPACE to skip"
	skip.Visible = false
	skip.Parent = gui

	local length = -theirs[1][1] -- seconds of it, counted back from the kill
	local clock = -length
	-- everyone else is hidden for the replay: their bodies, and ours lying where it fell
	local hidden: { [Instance]: boolean } = {}
	local function hideOthers()
		for _, model in workspace:GetChildren() do
			if model:IsA("Model") and model.Parent ~= folder and (model:FindFirstChildOfClass("Humanoid") or model.Name == "Body") then
				for _, item in model:GetDescendants() do
					if item:IsA("BasePart") or item:IsA("Decal") then
						hidden[item] = true;
						(item :: any).LocalTransparencyModifier = 1
					end
				end
			end
		end
	end
	local deathAt = if #ours > 0 then math.min(ours[#ours][1], 0) else 0 -- when we went down, counted back from the kill
	do
		local them, us = sample(theirs, deathAt), sample(ours, deathAt)
		if them and us then
			local flat = Vector3.new(us.X - them.X, 0, us.Z - them.Z)
			fallDir = if flat.Magnitude > 0.1 then flat.Unit else nil
		end
	end
	local complained = false
	local respawned: RBXScriptConnection
	local skipping: RBXScriptConnection
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		respawned:Disconnect()
		skipping:Disconnect()
		RunService:UnbindFromRenderStep("KillCam")
		clearGun()
		gui:Destroy()
		folder:Destroy()
		GunHud:hide()
		for item in hidden do
			if item.Parent then
				(item :: any).LocalTransparencyModifier = 0
			end
		end
		-- back to the normal camera, on the new body if there already is one
		local humanoid = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		camera.CameraType = Enum.CameraType.Custom
		if humanoid and humanoid.Health > 0 then
			camera.CameraSubject = humanoid
		end
		KillCamController.active = false
		EffectsController.muted = false
		if self.networker then
			self.networker:fire("done") -- the server was keeping us from respawning
		end
	end
	respawned = Players.LocalPlayer.CharacterAdded:Connect(finish) -- a new life ends it
	skipping = UserInputService.InputBegan:Connect(function(input)
		-- jumping uses space too, so it may count as already handled; only typing matters
		if input.KeyCode == Enum.KeyCode.Space and not UserInputService:GetFocusedTextBox() and os.clock() - startedAt >= SKIP_AFTER then
			finish()
		end
	end)
	RunService:BindToRenderStep("KillCam", Enum.RenderPriority.Camera.Value + 2, function(dt)
		clock += dt * SPEED
		if clock >= deathAt + FALL_TIME + HOLD or not Players.LocalPlayer.Parent then
			finish()
			return
		end
		skip.Visible = os.clock() - startedAt >= SKIP_AFTER
		local position, yaw, pitch, index = sample(theirs, clock)
		if not position then
			return
		end
		hideOthers()
		-- the killer's hitmarkers, when they happened
		while pending[markIndex] and pending[markIndex][1] <= clock do
			local mark = pending[markIndex]
			GunHud:replay(true) -- our own gun going away may have hidden it since
			GunHud:hit(mark[2] == 1, mark[3] == 1)
			flinch:kick(if mark[2] == 1 then 14 else 9) -- the figure jolts with the hit
			markIndex += 1
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.new(position + Vector3.new(0, EYE, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		local gunOk, gunProblem = pcall(stepGun, dt, clock, position, index)
		if not gunOk and not complained then
			complained = true
			warn(`KillCam: the gun failed: {gunProblem}`)
		end
		local at, ourYaw, _, ourIndex = sample(ours, clock)
		if at then
			victim.Parent = folder
			local frame = ours[math.clamp(ourIndex, 1, #ours)]
			local fallen = clock - deathAt
			local down = if fallen > 0 then math.clamp(fallen / FALL_TIME, 0, 1) ^ 2 else 0 -- falls faster as it goes
			local base = CFrame.new(at) * CFrame.Angles(0, ourYaw, 0)
			if fallen > 0 then
				-- knocked to the floor: over backwards, away from the killer, and down to the ground
				local t = math.clamp(fallen / FALL_TIME, 0, 1)
				local away = fallDir or Vector3.new(-base.LookVector.X, 0, -base.LookVector.Z).Unit
				local crouched = frame[11] or 0
				local lowering = Vector3.new(0, -math.max(rootHeight - crouched - 0.6, 0) * down, 0)
				local knock = away * (1.8 * (1 - (1 - t) ^ 2))
				base = CFrame.new(at + knock + lowering) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(away), math.rad(90) * down) * CFrame.Angles(0, ourYaw, 0)
				if playing then
					if tracks[playing] then
						tracks[playing]:Stop(0.1)
					end
					playing = nil
				end
				if steps then
					steps:stop()
				end
			else
				base *= CFrame.Angles(flinch:step(dt), 0, 0)
			end
			place(victim, base)
			if fallen <= 0 then
				-- what it was doing: how fast, up or down, and how far crouched
				local before = sample(ours, clock - 0.15)
				local velocity, rise = Vector3.zero, 0
				if before then
					velocity = Vector3.new(at.X - before.X, 0, at.Z - before.Z) / 0.15
					rise = (at.Y - before.Y) / 0.15
				end
				local airborne = frame[12] == 1 and math.abs(rise) > 1.5
				local want = if airborne then (if rise > 0 then "jump" else "fall")
					elseif velocity.Magnitude >= WALK_SPEED and steps then "walk"
					else "idle"
				if steps then
					if want == "walk" then
						steps:update(velocity, CFrame.Angles(0, ourYaw, 0).LookVector)
					else
						steps:stop()
					end
				end
				if want ~= playing and (tracks[want] or want == "walk") then
					if playing and tracks[playing] then
						tracks[playing]:Stop(0.2)
					end
					if tracks[want] then
						tracks[want]:Play(0.2)
					end
					playing = want
				end
				-- crouched: the hips and knees bend to bring the legs up under the lowered body
				crouchAlpha = approach(crouchAlpha, math.clamp((frame[11] or 0) / CROUCH_DROP, 0, 1), dt, 0.15)
				if crouchAlpha > 0.01 then
					local hip, knee = CFrame.Angles(1.2 * crouchAlpha, 0, 0), CFrame.Angles(-2.2 * crouchAlpha, 0, 0)
					for name, joint in joints do
						joint.Transform = if string.find(name, "Hip") then hip else knee
					end
				end
			end
		else
			victim.Parent = nil
		end
	end)
end

function KillCamController.init(self)
	self.networker = Networker.client.new("ReplayService", self)
end

return KillCamController
