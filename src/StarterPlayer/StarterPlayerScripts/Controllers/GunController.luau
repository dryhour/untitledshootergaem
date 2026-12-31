-- Player side of the guns: first-person gun model, firing, recoil and aiming down sights.
-- The server (GunService) decides what actually got hit; this script makes it feel instant.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local Held = require(Shared:WaitForChild("Held"))
local InspectPose = require(Shared:WaitForChild("InspectPose"))
local GunStats = require(Shared:WaitForChild("GunStats"))
local GunSpread = require(Shared:WaitForChild("GunSpread"))
local LauncherRound = require(Shared:WaitForChild("LauncherRound"))
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local StimBoost = require(Shared:WaitForChild("StimBoost"))
local Audio = require(Shared:WaitForChild("Audio"))
local GunSounds = require(Shared:WaitForChild("GunSounds"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local Sensitivity = require(Shared:WaitForChild("Sensitivity"))
local RackPose = require(Shared:WaitForChild("RackPose"))
local GunKick = require(Shared:WaitForChild("GunKick"))
local Slide = require(Shared:WaitForChild("Slide"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local CameraController = require(script.Parent.CameraController)
local GunHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("GunHud"))
local Vignette = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Vignette"))
local EffectsController = require(script.Parent.EffectsController)
local SpectateController = require(script.Parent.SpectateController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local BodyViewController = require(script.Parent.BodyViewController)
local MouseController = require(script.Parent.MouseController)
local MovementController = require(script.Parent.MovementController)
local RoundController = require(script.Parent.RoundController)

-- Gun controls (Input Action System), built here so they travel with this script.
-- The context is only enabled while a gun is out and the mouse is locked.
local context = Instance.new("InputContext")
context.Name = "GunContext"
context.Enabled = false
local function action(name: string, keyboard: string, gamepad: Enum.KeyCode): InputAction
	local a = Instance.new("InputAction")
	a.Name = name
	a.Type = Enum.InputActionType.Bool
	Keybinds.binding(keyboard, a)
	Keybinds.binding(gamepad, a)
	a.Parent = context
	return a
end
local fireAction = action("Fire", "Fire", Enum.KeyCode.ButtonR2)
local aimAction = action("Aim", "Aim", Enum.KeyCode.ButtonL2)
local reloadAction = action("Reload", "Reload", Enum.KeyCode.ButtonX)
local inspectAction = action("Inspect", "Inspect", Enum.KeyCode.DPadLeft)
context.Parent = script

local BASE_FOV = CameraController.BaseFov
local SHELL_TIME = 0.32 -- seconds the left hand takes to go to and from loading shells
local FIRE_VOICES = 8 -- how many shots can ring out over each other
local SCOPE_AT = 0.85 -- how far into aiming (0 to 1) a scope takes over the screen
local rng = Random.new()

-- The gun in hand: { tool, cfg, viewmodel, muzzleFx, fireSounds, sounds, conns, springs, ammo, unsynced, reloading, reloadStart, reloadAnim, drawnAt }
local gun = nil
local awaited: Tool? = nil -- in our hand, but not all of it has reached us yet
local character, humanoid, rootPart = nil, nil, nil

local firing, aiming = false, false
local held, pull, shotsFired = false, 0, 0 -- the trigger is down; how often it was pulled, and every shot so far (see letGo, fireShot)
local sentAim = false -- what the server was last told (so spectators see it)
local nextShot, lastShotTime, shotIndex = 0, 0, 0
local burstLeft = 0 -- rounds still to come of a burst
local aimAlpha = 0
local viewApplied = Vector2.zero -- how far recoil has the camera turned now (degrees: X right, Y up)
local pulled = Vector2.zero -- how far we have turned it back against that ourselves (the same way: down is negative)
local viewLeft: CFrame? = nil -- the camera as the last frame left it, to tell what we turned since
local PULL_AHEAD = 1 -- degrees of pulling that count before the kick they are for

local GunController = { networker = nil :: any }

---------------------------------------------------------------------
-- Equip / unequip
---------------------------------------------------------------------
local function syncAmmo()
	if gun then
		gun.ammo = gun.tool:GetAttribute("Ammo") or gun.cfg.MagSize
	end
end

-- The server is told of every pull of the trigger: it takes no shots without one (Modules/TriggerCheck).
local function pullTrigger()
	firing = true
	if not held then
		held = true
		pull += 1
		GunController.networker:fire("trigger", true, pull)
	end
end

local function letGo()
	firing = false
	if held then
		held = false
		GunController.networker:fire("trigger", false, pull)
	end
end

-- Gun controls only work while a gun is out and the mouse is locked (V unlocks it).
local function refreshInput()
	local free = MouseController.free
	local away = BodyViewController.away -- looking out of a Dropcam or drone, with the gun still in our body's hands
	context.Enabled = gun ~= nil and not free and not away
	UserInputService.MouseIconEnabled = gun == nil or free
	if free or away then
		letGo()
		aiming = false
		burstLeft = 0
	end
end

-- The real tool stays in the character's hand for everyone else; we only see the viewmodel.
local function setToolHidden(tool, hidden)
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- `swapping` is for when the same gun comes right back: the input stays on, as turning it off would let
-- go of the aim button.
local function unequip(swapping: boolean?)
	awaited = nil
	if not gun then
		return
	end
	for _, conn in gun.conns do
		conn:Disconnect()
	end
	for _, voice in gun.fireSounds do
		Audio.finish(voice) -- the last shots ring out, though the gun is put away
	end
	ViewmodelController:destroy(gun.viewmodel)
	setToolHidden(gun.tool, false)
	gun = nil
	letGo()
	aiming = false
	burstLeft = 0
	aimAlpha = 0
	if sentAim then
		sentAim = false
		GunController.networker:fire("aim", false)
	end
	viewApplied, pulled, viewLeft = Vector2.zero, Vector2.zero, nil
	if not swapping then
		refreshInput()
	end
	GunHud:hide()
	CameraController:setFov(BASE_FOV)
	Sensitivity.apply()
end

-- Plays one of the sounds of the gun in hand, from the start.
local function play(kind: string)
	local s = gun and gun.sounds[kind]
	if s then
		Audio.again(s, GunSounds.pitch(gun.cfg, kind))
		ReplayLog.sound(s, camera.CFrame.Position, nil, SoundConfig.Reload.Near, SoundConfig.Reload.Far)
	end
end

-- The springs of firing, aiming and reloading, all at rest (see Springs in GunConfig). ViewmodelMotion has the rest.
local function newSprings(cfg)
	local s = cfg.Springs
	return {
		pos = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping), -- bucking in the hands (studs)
		rot = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping), -- (degrees: pitch, yaw, roll)
		view = Springs.new(Vector2.zero, s.Kick.Speed, s.Kick.Damping), -- the camera recoil (degrees)
		shake = Springs.new(Vector2.zero, 24.5, 0.6), -- small view jolts (degrees)
		reload = Springs.new(0, s.Reload.Speed, s.Reload.Damping),
		aim = Springs.new(0, 5 / cfg.AimTime, s.Aim.Damping), -- 0 hip, 1 sights
	}
end

-- Between the right hand and the middle of the gun, as its rear sight (which places it) sees it.
local function inspectPivot(viewmodel): Vector3
	local body = viewmodel.body
	return body.PivotOffset:PointToObjectSpace(body.RightGrip.Position * 0.6)
end

-- `since` is when it was taken out, if that was before now.
local equip: (Tool, boolean?, number?) -> ()
function equip(tool, swapping, since)
	local drawnAt = if since then since elseif not swapping then os.clock() elseif gun then gun.drawnAt else nil
	unequip(swapping)
	if not ViewmodelController:isReady(tool) then
		-- the rest of it is still on its way: take it out as soon as it is here
		awaited = tool
		task.spawn(function()
			local warnAt = os.clock() + 5
			while awaited == tool and Held.get(player) == tool do
				if ViewmodelController:isReady(tool) then
					equip(tool, false, drawnAt)
					return
				elseif os.clock() > warnAt then
					warnAt = math.huge
					warn(`The parts of {tool.Name} have not arrived`)
				end
				task.wait()
			end
		end)
		return
	end
	local cfg = GunStats.of(tool)
	if not cfg or not tool:FindFirstChild("gun") then
		return
	end
	local viewmodel = ViewmodelController:build(tool, character, cfg.Arms, cfg.ShellTime and cfg.CasingColor)
	if not viewmodel then
		return
	end
	if not viewmodel.muzzle then
		ViewmodelController:destroy(viewmodel)
		return
	end

	local sounds = {}
	for _, kind in { "Reload", "ReloadTactical", "Shell", "Cycle", "Equip", "Rack" } do
		sounds[kind] = GunSounds.own(cfg, kind, viewmodel.muzzleFx)
	end
	local fireSounds = {}
	for _ = 1, FIRE_VOICES do
		local s = GunSounds.own(cfg, "Fire", viewmodel.muzzleFx)
		if s then
			table.insert(fireSounds, s)
		end
	end

	gun = {
		tool = tool,
		cfg = cfg,
		viewmodel = viewmodel,
		muzzleFx = EffectsController:muzzle(viewmodel.muzzleFx),
		springs = newSprings(cfg),
		kick = GunKick.new(tool:GetAttribute("GunType") :: string?, cfg.Recoil.Kick, viewmodel.wrist), -- how it bucks in the hands
		slide = Slide.new(tool:GetAttribute("SlideDelay") :: number?),
		motion = ViewmodelMotion.new(cfg.Springs),
		sounds = sounds,
		fireSounds = fireSounds, -- taken in turn
		nextVoice = 0,
		shellAlpha = 0, -- how far the left hand is into loading shells
		cycleAt = nil, -- when to work the lever
		conns = {},
		ammo = 0,
		unsynced = false, -- fired since we last took the server's ammo count
		reloading = false,
		reloadStart = 0,
		drawnAt = if tool:GetAttribute("RackTime") then drawnAt else nil, -- until its bolt or slide has been pulled back
		racked = false, -- the hand has begun pulling it
		wantsReload = false, -- asked for meanwhile
		turned = cfg.ReloadTilt, -- which way the gun last turned toward the left hand
		inspector = InspectPose.new(if cfg.Slot == "Sidearm" then "Sidearm" else "Gun", tool:GetAttribute("GunType") :: string?),
		inspectPivot = inspectPivot(viewmodel), -- what it turns about meanwhile
	}
	syncAmmo()
	table.insert(gun.conns, tool:GetAttributeChangedSignal("Reloading"):Connect(function()
		if gun and not tool:GetAttribute("Reloading") then
			gun.reloading = false
			syncAmmo()
		end
	end))
	table.insert(gun.conns, tool:GetAttributeChangedSignal("Ammo"):Connect(function()
		-- trust our own count mid-spray; take the server's once things are quiet
		if gun and os.clock() - lastShotTime > 0.5 then
			local before = gun.ammo
			syncAmmo()
			if cfg.ShellTime and gun.ammo > before then
				play("Shell")
			end
		end
	end))

	-- new attachments: the gun is built again (GunBuilder.refit), so take out the new one
	table.insert(gun.conns, tool.ChildAdded:Connect(function(body)
		if body.Name ~= "gun" then
			return
		end
		local deadline = os.clock() + 2
		repeat
			task.wait()
			local parts = 0
			for _, child in tool:GetChildren() do
				parts += if child:IsA("BasePart") then 1 else 0
			end
		until parts >= (body:GetAttribute("Parts") or 0) or os.clock() > deadline
		if gun and gun.tool == tool and body.Parent == tool then
			local wasAiming = aiming
			equip(tool, true)
			aiming = wasAiming
			refreshInput()
		end
	end))

	setToolHidden(tool, true)
	refreshInput()
	GunHud:show(cfg.DisplayName, cfg.Pellets ~= nil)
	play("Equip")
end

---------------------------------------------------------------------
-- Shooting
---------------------------------------------------------------------
local lastAirTime = -math.huge -- os.clock() when last seen off the ground
local AGREE, AGREE_FOR = 4, 0.2 -- studs/second, seconds
local agreedAt = -math.huge -- when the body last went about as fast as our own movement says

-- How fast we are going along the ground. Our movement (Shared/MovementSimulation) knows before the body does, which takes a
-- moment to get to the speed it is given; so it is believed, unless the body hasn't followed for a while: up against a wall, or
-- moved by something else (a zipline, a grapple). The server hears of it later still, and allows for that (SpreadCheck).
local function groundSpeed(now: number): number
	if not rootPart then
		return 0
	end
	local velocity = rootPart.AssemblyLinearVelocity
	local body = Vector3.new(velocity.X, 0, velocity.Z)
	local ours = rootPart:GetAttribute("Velocity")
	if typeof(ours) ~= "Vector3" then
		return body.Magnitude
	end
	if (ours - body).Magnitude < AGREE then
		agreedAt = now
	end
	return if now - agreedAt < AGREE_FOR then ours.Magnitude else body.Magnitude
end

local function currentStance(): GunSpread.Stance
	local now = os.clock()
	-- (Airborne: from the moment we jump, before the body has left the floor)
	if humanoid and humanoid.FloorMaterial == Enum.Material.Air or rootPart and rootPart:GetAttribute("Airborne") then
		lastAirTime = now
	end
	return {
		aim = aimAlpha,
		speed = groundSpeed(now),
		landed = now - lastAirTime,
		bloom = if now - lastShotTime <= gun.cfg.Recoil.ResetTime then shotIndex else 0, -- the bloom of firing wears off
		crouched = MovementController:isCrouching(),
	}
end

local function currentSpread(): number
	return GunSpread.amount(gun.cfg, currentStance())
end

local lastDry = 0
-- The trigger on an empty gun: a click, at most a few times a second.
local function dryFire()
	local now = os.clock()
	if now - lastDry > 0.25 then
		lastDry = now
		GunSounds.playDry()
	end
end

local function requestReload()
	if not gun or gun.reloading then
		return
	end
	if gun.ammo >= gun.cfg.MagSize or (gun.tool:GetAttribute("Reserve") or 0) <= 0 then
		return
	end
	if gun.drawnAt then
		gun.wantsReload = true -- once it is out
		return
	end
	gun.reloading = true
	gun.reloadStart = os.clock()
	if gun.cfg.ShellTime then
		local shells = math.min(gun.cfg.MagSize - gun.ammo, gun.tool:GetAttribute("Reserve"))
		gun.reloadTime = gun.cfg.ShellStart + gun.cfg.ShellTime * shells
	else
		gun.reloadTime = gun.cfg.ReloadTime
		gun.reloadAnim = gun.reloadStart -- when the magazine swap started
	end
	GunController.networker:fire("reload")
	if not gun.cfg.ShellTime then
		play(if gun.ammo > 0 and gun.sounds.ReloadTactical then "ReloadTactical" else "Reload")
	end
end

-- Throws a casing out to the right; it keeps the shooter's momentum.
local function ejectCasing()
	local template = gun.viewmodel.shell
	if not template then
		return
	end
	local cf = camera.CFrame
	local velocity = cf.RightVector * rng:NextNumber(6, 9) + cf.UpVector * rng:NextNumber(3.5, 6) - cf.LookVector * rng:NextNumber(0, 1.5)
	if rootPart then
		velocity += rootPart.AssemblyLinearVelocity
	end
	EffectsController:ejectShell(template, ViewmodelController:toWorld(template.CFrame), velocity, gun.cfg.CasingColor)
end

local function fireShot(now)
	local cfg = gun.cfg
	if now - lastShotTime > cfg.Recoil.ResetTime then
		shotIndex = 0
	end

	-- the server works out the same direction from these, and checks the spread (Modules/SpreadCheck)
	shotsFired += 1
	local origin, aim, spread = camera.CFrame.Position, camera.CFrame.LookVector, currentSpread()
	local direction = GunSpread.direction(aim, spread, player:GetAttribute("SpreadSeed") or 0, shotsFired)

	gun.ammo -= 1
	gun.unsynced = true
	shotIndex += 1
	lastShotTime = now
	GunController.networker:fire("fire", origin, aim, spread, pull, shotsFired)

	-- what we see right away
	local traced = EffectsController:isTracer(cfg, gun.ammo)
	if cfg.Launcher then -- a grenade instead of a bullet; the server sets it off
		LauncherRound.show(origin, direction * cfg.Launcher.Speed, cfg.Launcher.Gravity, gun.viewmodel.anchor.Position, { character :: any })
	end
	for _, pellet in if cfg.Launcher then {} else Ballistics.pellets(direction, cfg) do
		local path = Ballistics.trace(origin, pellet, cfg, { character })
		if traced then
			EffectsController:tracer(gun.viewmodel.anchor.Position, path.finish)
		end
		for _, hit in path.hits do
			EffectsController:impact(hit.result)
		end
		for _, exit in path.exits do
			EffectsController:impact(exit)
		end
	end
	local shell = gun.viewmodel.shell
	EffectsController:muzzleFlash(gun.muzzleFx, cfg, shell and ViewmodelController:toWorld(shell.CFrame).Position)
	EffectsController:kickDust(gun.viewmodel.anchor.Position, cfg, character)
	gun.slide:fire()
	ViewmodelController:shot(gun.viewmodel)
	if cfg.CycleDelay then
		gun.cycleAt = now + cfg.CycleDelay
	elseif not cfg.Launcher then
		ejectCasing()
	end
	if #gun.fireSounds > 0 then
		gun.nextVoice = gun.nextVoice % #gun.fireSounds + 1
		local voice = gun.fireSounds[gun.nextVoice]
		Audio.again(voice, GunSounds.pitch(cfg, "Fire"))
		ReplayLog.sound(voice, origin, nil, SoundConfig.Gunshot.Near, SoundConfig.Gunshot.Far * cfg.Loudness)
	end

	-- recoil: strong first shots that settle, with a side-to-side drift
	local r = cfg.Recoil
	local vertical = math.max(r.VerticalMin, r.Vertical - (shotIndex - 1) * r.VerticalDecay)
	local horizontal = math.sin(shotIndex * r.HorizontalFreq) * r.Horizontal + rng:NextNumber(-r.HorizontalRandom, r.HorizontalRandom)
	local multiplier = r.HipMultiplier + (r.AimMultiplier - r.HipMultiplier) * aimAlpha
	-- the start of a spray is nearly still; not for slow guns, where every shot is the first of a new "spray"
	if shotIndex <= r.EasyShots and cfg.FireInterval < r.ResetTime then
		multiplier *= r.EasyMultiplier
	end
	gun.springs.view.target += Vector2.new(horizontal, vertical) * multiplier

	-- the gun bucks in the hands and the view jolts a little; both settle by themselves
	-- on the sights it mostly comes straight back, so they stay on where the bullets go
	local loose = 1 - 0.5 * aimAlpha
	gun.kick:fire(aimAlpha)
	gun.springs.shake:kick(Vector2.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)) * loose)
end

-- What counts of `by`, turned by the player on one axis, against a `kick` there: only what goes against it, and hardly
-- more than all of it.
local function against(kick: number, by: number): number
	return if kick >= 0 then math.clamp(by, -kick - PULL_AHEAD, 0) else math.clamp(by, 0, PULL_AHEAD - kick)
end

-- Notes what the player has turned the view since the last frame.
local function notePull(kick: Vector2)
	local turned = if viewLeft then viewLeft:VectorToObjectSpace(camera.CFrame.LookVector) else -Vector3.zAxis
	local right, up = math.deg(math.atan2(turned.X, -turned.Z)), math.deg(math.asin(math.clamp(turned.Y, -1, 1)))
	pulled = Vector2.new(against(kick.X, pulled.X + right), against(kick.Y, pulled.Y + up))
end

-- What the player pulled back stays as it is: the camera only has the rest of the kick to come back from.
local function keepPulled(view: any)
	local kick: Vector2 = view.target
	local kept = Vector2.new(
		math.sign(kick.X) * math.min(math.abs(pulled.X), math.abs(kick.X)),
		math.sign(kick.Y) * math.min(math.abs(pulled.Y), math.abs(kick.Y))
	)
	view.target -= kept
	view.value -= kept
	viewApplied -= kept
	pulled = Vector2.zero
end

---------------------------------------------------------------------
-- Every frame, right after the camera has moved
---------------------------------------------------------------------
local function onRenderStep(dt)
	if not gun then
		return
	end
	if BodyViewController.away then
		viewLeft = nil
		ViewmodelController:setVisible(gun.viewmodel, false)
		return
	end
	local cfg = gun.cfg
	local springs = gun.springs
	local now = os.clock()

	-- a reload the server never answered must not lock the gun
	if gun.reloading and now - gun.reloadStart > gun.reloadTime + 1.5 then
		gun.reloading = false
		syncAmmo()
	end

	-- once a spray is over, take the server's count (it may have refused a shot)
	if gun.unsynced and now - lastShotTime > 0.6 then
		gun.unsynced = false
		syncAmmo()
	end

	-- just drawn: no shooting until the bolt or slide has been pulled back
	local drawing = gun.drawnAt and (now - gun.drawnAt) / gun.tool:GetAttribute("RackTime")
	if drawing and drawing >= 1 then
		gun.drawnAt, drawing = nil, nil
		nextShot = math.max(nextShot, now)
		if gun.wantsReload then
			requestReload()
		end
	elseif drawing and drawing >= RackPose.Pull and not gun.racked and cfg.RackByHand then
		gun.racked = true
		play("Rack")
	end

	-- automatic fire, independent of frame rate. None before a deathmatch begins (Frozen), and the trigger has to be
	-- pulled again once it has.
	if player:GetAttribute("UsingAbility") or (rootPart and rootPart:GetAttribute("Frozen")) then
		letGo()
		burstLeft = 0
	end
	while (firing or burstLeft > 0) and not gun.reloading and not drawing and now >= nextShot do
		if gun.ammo <= 0 then
			burstLeft = 0
			dryFire()
			requestReload()
			break
		end
		fireShot(now)
		local wait = cfg.FireInterval
		if cfg.Burst then -- one burst for each pull of the trigger, which finishes by itself
			if burstLeft == 0 then
				burstLeft = cfg.Burst
				firing = false -- though the trigger is still down
			end
			burstLeft -= 1
			if burstLeft > 0 then
				wait = cfg.BurstInterval
			end
		end
		if aiming then
			wait *= 1.1 -- aiming down the sights fires 10% slower
		end
		wait /= StimBoost.fire(player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?)
		nextShot = math.max(nextShot, now - math.min(dt, 0.1)) + wait -- no catching up after a long freeze
	end

	-- empty: it reloads by itself, for those who want that (Settings)
	if ComfortSettings.autoreload and gun.ammo <= 0 and not gun.reloading and not drawing and now >= nextShot and not player:GetAttribute("UsingAbility") then
		burstLeft = 0
		requestReload()
	end

	-- working the lever: the gun rocks and the spent casing comes out
	if gun.cycleAt and now >= gun.cycleAt then
		gun.cycleAt = nil
		springs.pos:kick(Vector3.new(0, -1.2, 0.8))
		springs.rot:kick(Vector3.new(110, 0, -70))
		ejectCasing()
		play("Cycle")
	end

	-- aim down sights
	local wantAim = aiming and not gun.reloading and not drawing
	if wantAim ~= sentAim then
		sentAim = wantAim
		GunController.networker:fire("aim", wantAim)
	end
	aimAlpha = GunSpread.aiming(aimAlpha, wantAim, dt, cfg)
	CameraController:setFov(BASE_FOV + (cfg.AimFov - BASE_FOV) * aimAlpha)
	Sensitivity.scale = Sensitivity.mouse(cfg.AimSensitivity, aimAlpha)

	-- recoil: the camera springs to where the shots have kicked it, which eases back once firing stops, except for
	-- as much of it as the player has pulled back
	notePull(springs.view.target)
	if now - lastShotTime > cfg.Recoil.RecoverDelay then
		keepPulled(springs.view)
		local left = springs.view.target * math.exp(-dt * cfg.Recoil.RecoverSpeed)
		springs.view.target = if left.Magnitude > 1e-3 then left else Vector2.zero
	end
	-- plus a small jolt from each shot that settles by itself
	local view = springs.view:step(dt) + springs.shake:step(dt)
	local delta = view - viewApplied
	viewApplied = view
	if delta.Magnitude > 1e-5 then
		camera.CFrame *= CFrame.Angles(math.rad(delta.Y), -math.rad(delta.X), 0)
	end
	viewLeft = camera.CFrame

	-- gun model: hip <-> sights, plus how it moves with us, recoil and reload
	springs.aim.target = if wantAim then 1 else 0
	local up = springs.aim:step(dt)
	local offset = cfg.HipOffset:Lerp(cfg.AimOffset, up)
	gun.viewmodel.aim = up
	local lowered, moved = gun.motion:step(dt, rootPart, aimAlpha)
	local gunPos, gunRot = springs.pos:step(dt), springs.rot:step(dt)
	moved *= CFrame.new(gunPos) * CFrame.Angles(math.rad(gunRot.X), math.rad(gunRot.Y), math.rad(gunRot.Z)) * gun.kick:step(dt, up)

	-- reload: the left hand swaps the magazine while the gun turns toward it
	local tilt, reloadStep = 0, nil
	if cfg.ShellTime then
		gun.shellAlpha = math.clamp(gun.shellAlpha + (if gun.reloading then dt else -dt) / SHELL_TIME, 0, 1)
		tilt = gun.shellAlpha
		local loading = math.max(now - gun.reloadStart - cfg.ShellStart, 0)
		ViewmodelController:loadShells(gun.viewmodel, gun.shellAlpha, if gun.reloading then loading / cfg.ShellTime % 1 else nil)
	elseif gun.reloadAnim then
		local progress = (now - gun.reloadAnim) / cfg.ReloadTime
		if progress >= 1 then
			gun.reloadAnim = nil
			ViewmodelController:reload(gun.viewmodel, nil)
		else
			tilt, reloadStep = ViewmodelController:reload(gun.viewmodel, progress, gun.ammo <= 0)
		end
	end
	local pulling = ViewmodelController:pullBack(gun.viewmodel, drawing)
	if drawing then
		tilt, gun.turned = pulling, gun.viewmodel.rackTurn
	elseif gun.reloading then
		gun.turned = cfg.ReloadTilt
	end
	springs.reload.target = tilt
	tilt = springs.reload:step(dt)
	local dip = lowered * CFrame.identity:Lerp(gun.turned, tilt)
	-- looking it over, until it is needed
	if wantAim or drawing or gun.reloading or firing or burstLeft > 0 or player:GetAttribute("UsingAbility") then
		InspectPose.stop(gun.inspector)
	end
	local inspected = InspectPose.step(gun.inspector)
	if inspected then
		dip *= InspectPose.about(inspected, gun.inspectPivot)
	end
	ViewmodelController:letGo(gun.viewmodel, if inspected then inspected[7] else 0)
	ViewmodelController:loosen(gun.viewmodel, InspectPose.arms(gun.inspector))
	ViewmodelController:setIdle(gun.viewmodel, inspected ~= nil)
	ViewmodelController:setSlide(gun.viewmodel, gun.slide:step(dt, gun.viewmodel.staysOpen or (gun.ammo <= 0 and not gun.reloading)))
	ViewmodelController:showReticle(gun.viewmodel, GunHud:reticle(aimAlpha))
	ViewmodelController:pivotTo(gun.viewmodel, camera.CFrame * offset * dip * moved)
	if reloadStep == "out" then
		-- the empty magazine drops out of the hand
		local velocity = camera.CFrame:VectorToWorldSpace(Vector3.new(-0.5, -2, 0))
		if rootPart then
			velocity += rootPart.AssemblyLinearVelocity
		end
		local mag = gun.viewmodel.mag
		EffectsController:dropMagazine(mag, ViewmodelController:toWorld(mag.CFrame), velocity)
	end

	-- snipers: once the gun is up, swap it for the view through the scope
	local scoped = cfg.Scope == true and wantAim and aimAlpha > SCOPE_AT
	ViewmodelController:setVisible(gun.viewmodel, not scoped)
	GunHud:scope(scoped)

	-- HUD
	GunHud:update(
		GunSpread.parts(cfg, currentStance()),
		cfg.PelletSpread or 0,
		aimAlpha,
		gun.ammo,
		gun.tool:GetAttribute("Reserve") or 0,
		gun.ammo <= cfg.MagSize * 0.25,
		if gun.reloading then "RELOADING" else "",
		ViewmodelController:hasReticle(gun.viewmodel)
	)
end

---------------------------------------------------------------------
-- Character lifecycle
---------------------------------------------------------------------
local function isGun(instance)
	return instance:IsA("Tool") and CollectionService:HasTag(instance, "Gun")
end

local function onCharacter(newCharacter)
	unequip()
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid")
	rootPart = newCharacter:WaitForChild("HumanoidRootPart")
	humanoid.Died:Connect(unequip)
	local tool = Held.get(player)
	if tool and isGun(tool) then
		equip(tool)
	end
end

-- What we hold changed (Shared/Held: tools stay in the Backpack, so nothing comes into the body).
local function onHeld(who: any, tool: Tool?, was: Tool?)
	if who ~= player then
		return
	end
	if tool and isGun(tool) then
		if humanoid and humanoid.Health > 0 then
			equip(tool)
		end
	elseif gun and was == gun.tool then
		unequip()
	elseif awaited and awaited == was then
		awaited = nil
	end
end

-- Called by GunService, on every client: a bullet hurt someone there.
function GunController.wound(_self, ref: any, position: any, normal: any)
	local part = Bodies.partFrom(ref) -- on someone's puppet, if it was a body part
	if part and typeof(position) == "Vector3" and typeof(normal) == "Vector3" then
		EffectsController:wound(part, position, normal)
		CharacterPose.flinch(part, position, normal)
	end
end

-- Called by GunService.
function GunController.hitConfirm(_self, isHead: boolean, killed: boolean, position: Vector3)
	GunHud:hit(isHead, killed)
	if isHead then
		GunSounds.playHeadshot(position)
	end
end

-- Called by GunService: our headshot killed someone, seen or not (hitConfirm is only for the ones we could see).
function GunController.headshotKill(_self)
	Vignette:flash()
end

-- Called by GunService: someone else (by id: Shared/Bodies) fired. What they hold is drawn on their puppet.
function GunController.shotFx(_self, id: number, shots: { { Vector3 } })
	local tool = Held.look(Bodies.of(id))
	EffectsController:otherShot(tool, shots)
	SpectateController:shot(tool)
	Slide.kick(tool)
end

-- Called by GunService: someone else (by id) fired a grenade launcher. It is seen coming out of their gun, if that is.
function GunController.roundFx(_self, id: number, position: Vector3, velocity: Vector3, gravity: number)
	if ReplayLog.ignoring() then
		return -- nothing new shows during the kill cam
	end
	local body = Bodies.of(id)
	local tool = Held.look(body)
	local barrel = tool and tool:FindFirstChild("gun")
	local muzzle = barrel and barrel:FindFirstChild("Muzzle")
	local from = if muzzle and muzzle:IsA("Attachment") then muzzle.WorldPosition else nil
	LauncherRound.show(position, velocity, gravity, from, { body :: any })
end

-- Called by GunService: someone we aren't shown fired; we only hear it.
function GunController.heardShot(_self, from: Vector3, attrs: { [string]: any })
	EffectsController:heardShot(from, attrs)
end

function GunController.init(self)
	self.networker = Networker.client.new("GunService", self)
end

function GunController.start(_self)
	fireAction.Pressed:Connect(function()
		-- not while an ability is out or in use (Interface/Game/AbilityAim)
		if not gun or MouseController.free or player:GetAttribute("UsingAbility") then
			return
		end
		if gun.reloading and gun.cfg.ShellTime and gun.ammo > 0 then
			gun.reloading = false -- stop loading shells and shoot
		end
		if gun.cfg.Launcher and RoundController:refuseThrow() then
			return -- like any grenade, not in the buy phase
		end
		pullTrigger()
		nextShot = math.max(nextShot, os.clock())
		if gun.ammo <= 0 and not gun.drawnAt then
			dryFire()
			requestReload()
		end
	end)
	fireAction.Released:Connect(letGo)
	aimAction.Pressed:Connect(function()
		aiming = not MouseController.free
	end)
	aimAction.Released:Connect(function()
		aiming = false
	end)
	reloadAction.Pressed:Connect(requestReload)
	inspectAction.Pressed:Connect(function()
		if gun and not aiming and not gun.reloading and not gun.drawnAt and not gun.cycleAt then
			InspectPose.start(gun.inspector)
		end
	end)
	MouseController:onChanged(refreshInput)
	BodyViewController:onChanged(function(away)
		refreshInput()
		if not gun then
			return
		elseif away then
			if sentAim then
				sentAim = false
				GunController.networker:fire("aim", false)
			end
			aimAlpha = 0
			CameraController:setFov(BASE_FOV)
			Sensitivity.apply()
			GunHud:hide()
		else
			setToolHidden(gun.tool, true)
			GunHud:show(gun.cfg.DisplayName, gun.cfg.Pellets ~= nil)
		end
	end)

	-- after SensitivityController (Camera + 1), so recoil isn't made bigger or smaller by the sensitivity
	RunService:BindToRenderStep("GunController", Enum.RenderPriority.Camera.Value + 2, onRenderStep)

	Held.onChanged(onHeld)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

return GunController
