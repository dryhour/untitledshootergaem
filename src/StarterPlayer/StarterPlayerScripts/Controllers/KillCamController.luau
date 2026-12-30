-- The kill cam (FLAGS.KILL_CAM, 1v1s): after you are killed, a replay of the last few seconds through your killer's
-- eyes, with everyone who was alive drawn as plain figures moving, crouching and holding their guns the way they did. ReplayService sends what was recorded.
-- Then the view goes back to the normal one for your body (DeathCameraController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunStats = require(Shared:WaitForChild("GunStats"))
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local Held = require(Shared:WaitForChild("Held"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local KnifeSwing = require(Shared:WaitForChild("KnifeSwing"))
local KnifeConfig = require(Shared:WaitForChild("KnifeConfig"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local Locomotion = require(Shared:WaitForChild("Locomotion"))
local Slide = require(Shared:WaitForChild("Slide"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local Volume = require(Shared:WaitForChild("Volume"))
local Audio = require(Shared:WaitForChild("Audio"))
local RackPose = require(Shared:WaitForChild("RackPose"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local Game = script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game")
local Parts = require(Game.Parent:WaitForChild("Components"):WaitForChild("Parts"))
local GunHud = require(Game:WaitForChild("GunHud"))
local NoiseOverlay = require(Game:WaitForChild("NoiseOverlay"))

local EffectsController = require(script.Parent.EffectsController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local CameraController = require(script.Parent.CameraController)
local GrenadeController = require(script.Parent.GrenadeController)
local KnifeController = require(script.Parent.KnifeController)
local FootstepController = require(script.Parent.FootstepController)
local DeathController = require(script.Parent.DeathController)

local camera = workspace.CurrentCamera
local EYE = 1.6 -- studs above the root's middle (the root sits at about hip height)
local FALL_TIME = 0.6 -- seconds a body takes to be knocked to the floor
local HOLD = 2 -- seconds it stays lying there before the kill cam ends
local VALUES = 13 -- in each frame (ReplayService says which)
local SPEED = 1 -- how fast the replay plays
local SKIP_AFTER = 1 -- seconds before space skips it
local ALIVE_GAP = 0.3 -- seconds without a frame that mean they were dead
local rng = Random.new()

type Frames = { { number } }

-- Roblox's own R15 animations: the replayed figure does what the recording says. Walking and running are
-- Shared/Locomotion's.
local ANIMATIONS = {
	idle = "rbxassetid://507766388",
	jump = "rbxassetid://507765000",
	fall = "rbxassetid://507767968",
	hold = "rbxassetid://507768375", -- an arm out for anything that isn't a gun, as AnimationController's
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
	local size = Parts.pixels()
	Parts.fit().Parent = label
	label.Parent = gui
	local who = label:Clone()
	who.Position = UDim2.fromScale(0.5, 0.12) + UDim2.fromOffset(0, 38 * size)
	who.TextSize = 18
	who.Font = Enum.Font.GothamBold
	who.Text = `killed by {killer}`
	who.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

local function approach(current: number, goal: number, dt: number, seconds: number): number
	return current + math.clamp(goal - current, -dt / seconds, dt / seconds)
end

-- Someone in the replay: the target dummies' model, animated by what was recorded of them.
type Figure = {
	model: Model,
	tracks: { [string]: AnimationTrack },
	playing: string?,
	steps: any, -- from Locomotion, once the model is loaded
	hip: number, -- its HipHeight standing up
	pitch: number, -- how far up it looks
	holding: number, -- the id of what is in its hand, 0 for nothing
	walk: any, -- for its footsteps (FootstepController.replay)
}

-- `agent` is whose looks it has.
local function newFigure(folder: Instance, color: Color3, agent: string?): Figure
	local new: Figure = {
		model = figure(color), -- until the real model is made
		tracks = {},
		playing = nil,
		steps = nil,
		hip = 2,
		pitch = 0,
		holding = 0,
		walk = { agent = agent },
	}
	new.model.Parent = folder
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
		AgentLooks.dress(model, agent)
		model:SetAttribute("Avatar", true)
		local shown = new.model.Parent ~= nil
		new.model:Destroy()
		new.model = model
		model.Parent = folder -- in the world first: animations don't load outside it
		if humanoid then
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = humanoid
			new.steps = Locomotion.new(animator, humanoid)
			for name, id in ANIMATIONS do
				local animation = Instance.new("Animation")
				animation.AnimationId = id
				local loaded, track = pcall(animator.LoadAnimation, animator, animation)
				if loaded and track then
					track.Looped = name ~= "jump"
					track.Priority = if name == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
					new.tracks[name] = track
				end
			end
		end
		-- the arms on the gun, the tilt of the body and the crouched legs, over the animations as on everyone's body
		new.hip = if humanoid then humanoid.HipHeight else new.hip
		CharacterPose.add(model, function()
			return new.pitch
		end)
		if not shown then
			model.Parent = nil
		end
	end)
	return new
end

local function stepSounds(walk: any, at: Vector3, velocity: Vector3, off: boolean, dt: number)
	Volume.inReplay(function()
		FootstepController:replay(walk, at, velocity, off, dt)
	end)
end

-- Puts in its hand what it held in `frame`, doing what it did. `gunOf` finds the copy of it, once that is here.
local function holdFigure(of: Figure, frame: { number }, gunOf: (number) -> Tool?)
	local model = of.model
	if not model:GetAttribute("Avatar") then
		return -- its real model isn't made yet
	end
	local id = frame[7] or 0
	if id ~= of.holding then
		local tool = if id > 0 then gunOf(id) else nil
		if tool or of.holding ~= 0 then
			Held.dress(model, tool)
			of.holding = if tool then id else 0
			local look = Held.look(model)
			local takes = look and look:GetAttribute("RackTime")
			if look and type(takes) == "number" and (frame[13] or 1) < 1 then
				look:SetAttribute("DrawnAt", workspace:GetServerTimeNow() - frame[13] * takes)
			end
			local hold = of.tracks.hold
			if hold then
				if look and not look:GetAttribute("GunType") then
					hold:Play(0.1)
				else
					hold:Stop(0.1)
				end
			end
		end
	end
	model:SetAttribute("Aiming", frame[8] == 1)
	local look = Held.look(model)
	if look and look:GetAttribute("GunType") then
		look:SetAttribute("Ammo", if frame[10] == 1 then 0 else 1) -- (an empty one's slide stays back)
		look:SetAttribute("Reloading", frame[9] == 1)
	end
end

-- What it was doing at `clock`, where it was `at` and frame `index`: how fast, up or down, how far crouched and
-- looking how far up, with what in its hand.
local function animateFigure(of: Figure, frames: Frames, index: number, clock: number, at: Vector3, yaw: number, pitch: number, dt: number, gunOf: (number) -> Tool?)
	local frame = frames[math.clamp(index, 1, #frames)]
	local before = sample(frames, clock - 0.15)
	local velocity, rise = Vector3.zero, 0
	if before then
		velocity = Vector3.new(at.X - before.X, 0, at.Z - before.Z) / 0.15
		rise = (at.Y - before.Y) / 0.15
	end
	stepSounds(of.walk, at, Vector3.new(velocity.X, rise, velocity.Z), frame[12] == 1, dt)
	local steps = of.steps
	local airborne = frame[12] == 1 and math.abs(rise) > 1.5
	local want = if airborne then (if rise > 0 then "jump" else "fall")
		elseif velocity.Magnitude >= WALK_SPEED and steps then "walk"
		else "idle"
	if steps then
		if want == "walk" then
			steps:update(velocity, CFrame.Angles(0, yaw, 0).LookVector)
		else
			steps:stop()
		end
	end
	if want ~= of.playing and (of.tracks[want] or want == "walk") then
		local old = of.playing and of.tracks[of.playing]
		if old then
			old:Stop(0.2)
		end
		if of.tracks[want] then
			of.tracks[want]:Play(0.2)
		end
		of.playing = want
	end
	-- crouched: CharacterPose bends the legs for as far as the body has come down, blended as its height is (sample)
	local drop, after = frame[11] or 0, frames[index + 1]
	if after and after[1] > frame[1] then
		drop += ((after[11] or 0) - drop) * math.clamp((clock - frame[1]) / (after[1] - frame[1]), 0, 1)
	end
	of.pitch = pitch
	local root = of.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = of.model:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		root:SetAttribute("Drop", drop)
		humanoid.HipHeight = of.hip - drop
		root.AssemblyLinearVelocity = velocity -- held in place, but the crouched stance goes by it
	end
	holdFigure(of, frame, gunOf)
end

-- The others' frames come packed (ReplayService.pack).
local function unpackFrames(packed: buffer): Frames
	local frames: Frames = {}
	for at = 0, buffer.len(packed) - VALUES * 4, VALUES * 4 do
		local frame = {}
		for i = 1, VALUES do
			frame[i] = buffer.readf32(packed, at + (i - 1) * 4)
		end
		table.insert(frames, frame)
	end
	return frames
end

-- Whether they were alive at `time`: nothing is recorded of the dead.
local function aliveAt(frames: Frames, index: number, time: number): boolean
	if #frames == 0 or time < frames[1][1] - ALIVE_GAP then
		return false
	end
	local now, after = frames[index], frames[index + 1]
	if after then
		return after[1] - now[1] <= ALIVE_GAP
	end
	return now[1] > -ALIVE_GAP or time - now[1] <= ALIVE_GAP -- (to the end of the replay, if they outlived us)
end

-- Called by ReplayService.
function KillCamController.play(self, killer: string, theirs: Frames, ours: Frames, marks: Frames?, shotList: Frames?, gunsName: string?, account: string?, others: { { name: string, frames: buffer } }?)
	if KillCamController.active or #theirs < 2 then
		self.networker:fire("done") -- nothing to show: the next life can start
		return
	end
	KillCamController.active = true
	EffectsController.muted = true
	local entries = ReplayLog.recent() -- before any waiting: their times count back from now, as everything we were sent does
	local entryIndex = 1
	-- nothing that happens meanwhile is heard or seen
	ReplayLog.active = true
	Volume.setReplay(true)
	GrenadeController:setReplay(true)
	-- the guns come as copies in a folder, which may arrive after this message. What is still missing when the replay
	-- starts is shown as soon as it is here (setGun).
	local guns = if gunsName then ReplicatedStorage:WaitForChild(gunsName, 3) else nil
	local function arrived(id: number): boolean
		local tool = guns and guns:FindFirstChild(tostring(id))
		if not tool then
			return false
		end
		return if tool:GetAttribute("GunType") then ViewmodelController:isReady(tool) else tool:FindFirstChild("Handle") ~= nil
	end
	local function gunOf(id: number): Tool?
		return if guns and arrived(id) then guns:FindFirstChild(tostring(id)) :: Tool else nil
	end
	local waitEnds = os.clock() + 1.5
	for _, frame in theirs do
		while guns and frame[7] and frame[7] > 0 and not arrived(frame[7]) and os.clock() < waitEnds do
			task.wait()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "KillCamFigures"
	folder.Parent = workspace
	local flinch = Springs.new(0, 22, 0.35) -- a jolt backwards when the killer's bullets land
	local ourBody = false -- whether we have gone down
	local victim = newFigure(folder, Color3.fromRGB(70, 130, 255), AgentLooks.agentNamed(Players.LocalPlayer.Name))
	local crowd: { { name: string, figure: Figure, frames: Frames, diedAt: number? } } = {} -- everyone else who was alive
	for _, other in (others or {}) :: { { name: string, frames: buffer } } do
		local figure = newFigure(folder, Color3.fromRGB(200, 200, 205), AgentLooks.agentNamed(other.name))
		table.insert(crowd, { name = other.name, figure = figure, frames = unpackFrames(other.frames) })
	end
	local gui: any = nil
	Volume.inReplay(function() -- (the film grain hisses)
		gui = banner(killer)
	end)
	local markIndex = 1
	local pending: Frames = marks or {}
	local theirWalk = { agent = AgentLooks.agentNamed(account or killer) }
	GunHud:replay(true)

	-- the killer's gun and hands, doing what they did
	local who = Players:FindFirstChild(account or "")
	local body: Model? = if who and who:IsA("Player") then Bodies.of(who) else nil
	for _, bot in Bots.folders() do
		if not who and bot.Name == account then
			body = Bots.characterOf(bot)
		end
	end
	-- whole arms are needed: without them (far away and not streamed in, or blown off) the dummy's are drawn
	for _, name in { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" } do
		if not body or not body:FindFirstChild(name) then
			body = ReplicatedStorage:FindFirstChild("KillCamDummy") :: Model?
			break
		end
	end
	local view: any = nil
	local viewId = 0
	local aimAlpha = 0
	local reloadStart = 0
	local wasReloading = false
	local shotIndex = 1
	local pendingShots: Frames = shotList or {}
	-- a knife or something to throw
	local function newItem(tool: Instance): any
		local knife = tool:GetAttribute("Knife") == true
		local held: any = if knife then KnifeController.Held else GrenadeController:heldAs(tool)
		local left = if knife then held.LeftOf(tool) else held.Left
		local vm = ViewmodelController:buildItem(tool :: Tool, tool:FindFirstChild("Handle") :: BasePart, held.Scale, held.Right, left, body)
		if vm and held.Grips then
			vm.grips = held.Grips
		end
		return vm
			and {
				vm = vm,
				item = held,
				swinger = if knife then KnifeSwing.new(held.SwingOf(KnifeConfig.skin(tool:GetAttribute(KnifeConfig.SkinAttribute)))) else nil,
				motion = ViewmodelMotion.new(GunConfig.Base.Springs),
			}
	end
	local function newView(tool: Instance): any
		if not tool:GetAttribute("GunType") then
			return newItem(tool)
		end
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
			shells = 0, -- put in so far
			cycleAt = nil :: number?, -- when the bolt or pump is heard after a shot
			racked = false,
			turned = cfg.ReloadTilt,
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
	-- the killer's gun is heard from where we are, in their head
	local function gunSound(cfg: any, kind: string)
		Volume.inReplay(function()
			GunSounds.play(cfg, kind, camera.CFrame.Position)
		end)
	end
	local failed: { [number]: boolean } = {}
	local function setGun(id: number)
		if id ~= viewId then
			clearGun()
			viewId = id
			aimAlpha, wasReloading = 0, false
		end
		if view or id == 0 or failed[id] or not guns or not arrived(id) then
			return
		end
		local ok, built = pcall(newView, guns:FindFirstChild(tostring(id)) :: Instance)
		if ok and built then
			view = built
			if built.cfg and (theirs[1][7] or 0) ~= id then -- they took it out while we watch
				gunSound(built.cfg, "Equip")
			end
		else
			failed[id] = true
			warn(`KillCam: could not show gun {id}: {built}`)
		end
	end
	-- Every frame: which gun, its shots, its reloads, the sights and the way it moves with the killer.
	local function stepGun(dt: number, clock: number, position: Vector3, index: number)
		local frame = theirs[math.clamp(index, 1, #theirs)]
		setGun(frame[7] or 0)
		while pendingShots[shotIndex] and pendingShots[shotIndex][1] <= clock do
			local shot = pendingShots[shotIndex]
			shotIndex += 1
			local now = view
			if now and now.swinger and shot[2] == viewId then
				KnifeSwing.swing(now.swinger)
			elseif now and not now.item and shot[2] == viewId then
				if now.fx then
					pcall(EffectsController.muzzleFlash, EffectsController, now.fx, now.cfg, now.vm.shell and ViewmodelController:toWorld(now.vm.shell.CFrame).Position)
				end
				now.slide:fire()
				ViewmodelController:shot(now.vm)
				gunSound(now.cfg, "Fire")
				now.cycleAt = if now.cfg.CycleDelay then clock + now.cfg.CycleDelay else nil
				now.pos:kick(Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0.2, 0.6), rng:NextNumber(4, 5.2)))
				now.rot:kick(Vector3.new(rng:NextNumber(60, 85), rng:NextNumber(-20, 20), rng:NextNumber(-45, 45)))
			end
		end
		local now = view
		if not now then
			return
		end
		-- how they were moving, for the bobbing, leaning and landings
		local earlier = sample(theirs, clock - 0.1)
		local velocity = if earlier then (position - earlier) / 0.1 else Vector3.zero
		local mover: any = { AssemblyLinearVelocity = velocity }
		if now.item then
			local lowered, moved = now.motion:step(dt, mover, 0)
			GunHud:watchScope(false)
			if now.swinger then
				local pose = KnifeSwing.step(now.swinger, false)
				local knife, hand = now.item.Place(pose, now.swinger.style)
				now.item.Arms(now.vm, now.swinger, pose, knife)
				local grip = now.vm.body:FindFirstChild("RightGrip")
				if grip then
					grip.CFrame = hand
				end
				local forward = now.item.Forward
				ViewmodelController:pivotTo(now.vm, camera.CFrame * knife * forward:Inverse() * lowered * moved * forward)
			else
				now.vm.left = now.item.Left
				ViewmodelController:pivotTo(now.vm, camera.CFrame * now.item.Offset * lowered * moved)
			end
			return
		end
		local cfg = now.cfg
		if now.cycleAt and clock >= now.cycleAt then
			now.cycleAt = nil
			gunSound(cfg, "Cycle")
		end
		local reloading = frame[9] == 1
		if reloading and not wasReloading then
			local first = math.clamp(index, 1, #theirs)
			while first > 1 and theirs[first - 1][9] == 1 do
				first -= 1
			end
			reloadStart = theirs[first][1] -- when it began, which may be before we started watching
			now.shells = 0
			if not cfg.ShellTime and first > 1 then
				local tactical = theirs[first][10] ~= 1 and cfg.Sounds.ReloadTactical ~= nil
				gunSound(cfg, if tactical then "ReloadTactical" else "Reload")
			end
		elseif not reloading and wasReloading and not cfg.ShellTime then
			ViewmodelController:reload(now.vm, nil)
		end
		wasReloading = reloading

		local aiming = frame[8] == 1 and not reloading
		aimAlpha = approach(aimAlpha, if aiming then 1 else 0, dt, cfg.AimTime)
		CameraController:setFov(CameraController.BaseFov + (cfg.AimFov - CameraController.BaseFov) * aimAlpha)
		now.aim.target = if aiming then 1 else 0
		local offset = cfg.HipOffset:Lerp(cfg.AimOffset, now.aim:step(dt))
		local scoped = cfg.Scope == true and aimAlpha > 0.85
		ViewmodelController:setVisible(now.vm, not scoped)
		GunHud:watchScope(scoped)
		local lowered, moved = now.motion:step(dt, mover, aimAlpha)
		local rot = now.rot:step(dt)
		moved *= CFrame.new(now.pos:step(dt)) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		local tilt, step = 0, nil
		if cfg.ShellTime then
			now.shellAlpha = approach(now.shellAlpha, if reloading then 1 else 0, dt, 0.25)
			tilt = now.shellAlpha
			local loading = math.max(clock - reloadStart - cfg.ShellStart, 0)
			local shells = if reloading then loading // cfg.ShellTime else 0
			if shells > now.shells then
				now.shells = shells
				gunSound(cfg, "Shell")
			end
			ViewmodelController:loadShells(now.vm, now.shellAlpha, if reloading then loading / cfg.ShellTime % 1 else nil)
		elseif reloading then
			local progress = (clock - reloadStart) / cfg.ReloadTime
			if progress < 1 then
				tilt, step = ViewmodelController:reload(now.vm, progress)
			end
		end
		local drawing = if (frame[13] or 1) < 1 then frame[13] else nil
		local pulling = ViewmodelController:pullBack(now.vm, drawing)
		if drawing then
			tilt, now.turned = pulling, now.vm.rackTurn
			if drawing >= RackPose.Pull and not now.racked then
				now.racked = true
				gunSound(cfg, "Rack")
			end
		elseif reloading then
			now.turned = cfg.ReloadTilt
		end
		now.tilt.target = tilt
		tilt = now.tilt:step(dt)
		local dip = lowered * CFrame.identity:Lerp(now.turned, tilt)
		ViewmodelController:setSlide(now.vm, now.slide:step(dt, frame[10] == 1 and not reloading))
		now.vm.aim = aimAlpha
		ViewmodelController:pivotTo(now.vm, camera.CFrame * offset * dip * moved)
		if step == "in" then
			now.pos:kick(Vector3.new(0, 1, 0))
			now.rot:kick(Vector3.new(28, 0, rng:NextNumber(-12, 12)))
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
	local skips = { Keys = "SPACE to skip", Pad = "A to skip", Touch = "TAP to skip" }
	skip.Text = skips[Keybinds.device()]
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
	-- abilities and dropped guns that come into the world during the replay stay out of sight until it is over
	local put: { [Instance]: (() -> ())? } = {}
	local function hideNew(item: Instance)
		local inside = item:FindFirstAncestorWhichIsA("Tool") ~= nil
		for _, name in { "Abilities", "AbilityFx", "Pickups" } do
			local place = workspace:FindFirstChild(name)
			inside = inside or (place ~= nil and item:IsDescendantOf(place))
		end
		if not inside or put[item] then
			return
		end
		local any = item :: any
		if item:IsA("BasePart") or item:IsA("Decal") or item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
			any.LocalTransparencyModifier = 1
			put[item] = function()
				any.LocalTransparencyModifier = 0
			end
		elseif item:IsA("Light") or item:IsA("Highlight") or item:IsA("LayerCollector") or item:IsA("Fire") or item:IsA("Smoke") then
			local was = any.Enabled
			any.Enabled = false
			put[item] = function()
				any.Enabled = was
			end
		end
	end
	local newThings = workspace.DescendantAdded:Connect(hideNew)
	-- who goes down, falls limp as they did
	local function dies(name: string, death: any, at: number)
		if name == Players.LocalPlayer.Name then
			if not ourBody then
				ourBody = true
				victim.model.Parent = folder
				DeathController:again(victim.model, folder, death)
				victim.model.Parent = nil
			end
			return
		end
		for _, other in crowd do
			if other.name == name and other.figure.model.Parent then
				other.diedAt = at
				DeathController:again(other.figure.model, folder, death)
				other.figure.model.Parent = nil
			end
		end
	end
	-- blood goes on the body nearest to where it was
	local function bodyAt(position: Vector3): BasePart
		local best, nearest = workspace.Terrain :: BasePart, 4
		for _, item in folder:GetDescendants() do
			if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" and not item:FindFirstAncestor(Held.LOOK) then
				local away = (item.Position - position).Magnitude
				if away < nearest then
					best, nearest = item, away
				end
			end
		end
		return best
	end
	-- Something from the log happens again. Inside Volume.inReplay.
	local function happen(entry: ReplayLog.Entry)
		local data = entry.data
		if entry.kind == "sound" then
			-- (the killer's own gun is played as they heard it)
			if entry.by ~= account then
				Audio.replay(entry.sound :: Audio.Memory, entry.position :: Vector3)
			end
		elseif entry.kind == "tracer" then
			local from = data.from
			if entry.by == account then
				local vm = view and view.vm
				from = if vm and vm.model.Parent then vm.anchor.Position else (camera.CFrame * CFrame.new(0, -0.6, -1)).Position
			end
			EffectsController:tracer(from, data.to)
		elseif entry.kind == "wound" then
			EffectsController:wound(bodyAt(data.position), data.position, data.normal, data.metal)
		elseif entry.kind == "died" then
			dies(entry.by or "", data, entry.at)
		else
			GrenadeController:again(entry.kind, data)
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
		newThings:Disconnect()
		skipping:Disconnect()
		RunService:UnbindFromRenderStep("KillCam")
		clearGun()
		CharacterPose.remove(victim.model)
		for _, other in crowd do
			CharacterPose.remove(other.figure.model)
		end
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
		for item, show in put do
			if item.Parent and show then
				show()
			end
		end
		ReplayLog.active = false
		Volume.setReplay(false)
		GrenadeController:setReplay(false)
		if self.networker then
			self.networker:fire("done") -- the server was keeping us from respawning
		end
	end
	respawned = Players.LocalPlayer.CharacterAdded:Connect(finish) -- a new life ends it
	skipping = UserInputService.InputBegan:Connect(function(input)
		-- jumping uses space too, so it may count as already handled; only typing matters
		local wanted = input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA
			or input.UserInputType == Enum.UserInputType.Touch
		if wanted and not UserInputService:GetFocusedTextBox() and os.clock() - startedAt >= SKIP_AFTER then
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
			local struck = sample(ours, clock)
			if mark[2] == 1 and struck then
				Volume.inReplay(function()
					GunSounds.playHeadshot(struck + Vector3.new(0, EYE, 0))
				end)
			end
			markIndex += 1
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.new(position + Vector3.new(0, EYE, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		local earlier = sample(theirs, clock - 0.15)
		if earlier then
			stepSounds(theirWalk, position, (position - earlier) / 0.15, theirs[math.clamp(index, 1, #theirs)][12] == 1, dt)
		end
		local gunOk, gunProblem = pcall(stepGun, dt, clock, position, index)
		if not gunOk and not complained then
			complained = true
			warn(`KillCam: the gun failed: {gunProblem}`)
		end
		local at, ourYaw, ourPitch, ourIndex = sample(ours, clock)
		if at and not ourBody then
			victim.model.Parent = folder
			place(victim.model, CFrame.new(at) * CFrame.Angles(0, ourYaw, 0) * CFrame.Angles(flinch:step(dt), 0, 0))
			animateFigure(victim, ours, ourIndex, clock, at, ourYaw, ourPitch, dt, gunOf)
		else
			victim.model.Parent = nil
		end
		for _, other in crowd do
			local where, facing, up, frameIndex = sample(other.frames, clock)
			-- (down until what was recorded is from their next life)
			local back = not other.diedAt or (other.frames[frameIndex] and other.frames[frameIndex][1] > other.diedAt + ALIVE_GAP)
			if where and back and aliveAt(other.frames, frameIndex, clock) then
				other.figure.model.Parent = folder
				place(other.figure.model, CFrame.new(where) * CFrame.Angles(0, facing, 0))
				animateFigure(other.figure, other.frames, frameIndex, clock, where, facing, up, dt, gunOf)
			else
				other.figure.model.Parent = nil
			end
		end
		while entries[entryIndex] and entries[entryIndex].at <= clock do
			local entry = entries[entryIndex]
			entryIndex += 1
			if clock - entry.at < 0.5 then -- not what was before the replay
				Volume.inReplay(function()
					happen(entry)
				end)
			end
		end
		if not ourBody and clock > deathAt + 0.25 then -- our death isn't in the log
			Volume.inReplay(function()
				dies(Players.LocalPlayer.Name, { velocity = Vector3.zero, knock = camera.CFrame.LookVector * 30 }, clock)
			end)
		end
	end)
end

function KillCamController.init(self)
	self.networker = Networker.client.new("ReplayService", self)
end

return KillCamController
