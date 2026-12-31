-- With FLAGS.TEAMS_ENABLED, what you see from dying until the next round: a moment of your own body
-- (DeathCameraController), then whoever on your team is still alive, through their eyes: where they look,
-- with the gun and arms they hold up, which fire, reload and move as theirs do (what isn't a gun: SpectateItemController). Click for the next one,
-- right click for the last. With no teammates left it stays on your own body (DeathCameraController), unless you are
-- attacking and the bomb is planted: then, a moment later, it looks down on the bomb until the next round.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Held = require(Shared:WaitForChild("Held"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local GunSpread = require(Shared:WaitForChild("GunSpread"))
local GunStats = require(Shared:WaitForChild("GunStats"))
local CrosshairSettings = require(Shared:WaitForChild("CrosshairSettings"))
local RackPose = require(Shared:WaitForChild("RackPose"))
local GunKick = require(Shared:WaitForChild("GunKick"))
local Slide = require(Shared:WaitForChild("Slide"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local Bots = require(Shared:WaitForChild("Bots"))
local BombController = require(script.Parent.BombController)
local CameraController = require(script.Parent.CameraController)
local EffectsController = require(script.Parent.EffectsController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local SpectateItemController = require(script.Parent.SpectateItemController)
local DeathCameraController = require(script.Parent.DeathCameraController)
local MouseController = require(script.Parent.MouseController)
local SmokeController = require(script.Parent.SmokeController)
local RoundController = require(script.Parent.RoundController)

local GunHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("GunHud"))
local KillFeed = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("KillFeed"))
local SpectateHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("SpectateHud"))

local BODY_TIME = 3 -- seconds spent on our own body first
local TURN_FOLLOW = 30 -- how closely the view follows where they look
local MOVE_FOLLOW = 40 -- and where they are
local AIR_SPEED = 8 -- studs a second up or down that mean they are off the ground (their crosshair opens up)
local BOMB_WAIT = 2 -- seconds from the last attacker dying to looking at the bomb
local BOMB_HEIGHT = 24 -- studs above it, or less under a ceiling
local BOMB_LEAN = 0.35 -- how far to the side the view is from straight above, for each stud up
local BOMB_TURN = 0.12 -- radians a second it goes round

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local watched = false -- we have been through someone's eyes since dying
local deadSince: number? = nil -- os.clock()
local target: Instance? = nil -- a teammate: a Player, or a bot's folder (Shared/Bots)
local eye: Vector3? = nil -- where the view is, once we have seen someone
local looking = Vector3.zAxis -- and which way
local hidden: Model? = nil -- whose body is out of sight, as we are inside it
local view: any = nil -- the gun they hold: { tool, cfg, vm, motion, springs, fx, reloading, ... }
local rng = Random.new()

local aloneSince: number? = nil -- os.clock() when the last of the team (or we) died
local bombView: { position: Vector3, angle: number }? = nil -- looking down on the planted bomb
local bombOver = false -- the round has ended: it is not looked at again until we are alive

local context: InputContext

local SpectateController = {}

local function idOf(other: Instance): number
	return if other:IsA("Player") then other.UserId else (other:GetAttribute("UserId") or 0) :: number
end

local function nameOf(other: Instance): string
	return if other:IsA("Player") then other.DisplayName else other.Name
end

local function bodyOf(other: Instance): Model?
	return Bodies.of(other)
end

-- Living teammates to watch: players first, then bots.
local function choices(): { Instance }
	local list: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Alive") and other.Team == player.Team then
			table.insert(list, other)
		end
	end
	local team = player.Team and player.Team.Name
	for _, folder in Bots.folders() do
		if team and folder:GetAttribute("Alive") and folder:GetAttribute("Team") == team then
			table.insert(list, folder)
		end
	end
	table.sort(list, function(a, b)
		return idOf(a) > 0 and idOf(b) < 0 or (idOf(a) > 0) == (idOf(b) > 0) and math.abs(idOf(a)) < math.abs(idOf(b))
	end)
	return list
end

-- Moves on to the player `step` places along.
local function switch(step: number)
	local list = choices()
	local index = target and table.find(list, target)
	local new = if index then list[(index - 1 + step) % #list + 1] else list[1]
	if new and new ~= target then
		RoundController:watch(new :: any) -- has the server load the map around them
	end
	target = new
end

-- Our own humanoid, once we have a living body again.
local function living(): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function approach(current: number, goal: number, dt: number, seconds: number): number
	return current + math.clamp(goal - current, -dt / seconds, dt / seconds)
end

-- Puts away the gun we were drawing, and shows the body again.
local crosshairShown = false -- the crosshair (or scope) of the one we are watching is on our screen

local function clearView()
	SpectateItemController:clear()
	BombController.watched = nil
	if crosshairShown then
		crosshairShown = false
		GunHud:hide()
	end
	if view then
		ViewmodelController:destroy(view.vm)
		view = nil
		CameraController:setFov(CameraController.BaseFov) -- out of their sights
	end
	if hidden then
		for _, d in hidden:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 0
			end
		end
		hidden = nil
	end
end

-- The copy of the gun in their hand (Shared/Held), which has the gun's parts and attributes.
local function heldGun(character: Model): Model?
	local look = Held.look(character)
	return if look and look:GetAttribute("GunType") then look else nil
end

local function newView(tool: any, character: Model)
	local cfg = GunStats.of(tool)
	if not cfg then
		return nil
	end
	local vm = ViewmodelController:build(tool, character, cfg.Arms, cfg.ShellTime and cfg.CasingColor)
	if not vm then
		return nil
	end
	if not vm.muzzle then
		ViewmodelController:destroy(vm)
		return nil
	end
	local s = cfg.Springs
	return {
		tool = tool,
		cfg = cfg,
		vm = vm,
		motion = ViewmodelMotion.new(s),
		aim = Springs.new(0, 5 / cfg.AimTime, s.Aim.Damping), -- 0 hip, 1 sights, as in GunController
		aimAlpha = 0,
		kick = GunKick.new(tool:GetAttribute("GunType") :: string?, cfg.Recoil.Kick, vm.wrist),
		tilt = Springs.new(0, s.Reload.Speed, s.Reload.Damping),
		fx = EffectsController:muzzle(vm.muzzleFx),
		reloading = false,
		reloadStart = 0,
		shellAlpha = 0,
		turned = cfg.ReloadTilt,
		slide = Slide.new(tool:GetAttribute("SlideDelay") :: number?),
		shots = 0, -- in this spray
		shotAt = -math.huge, -- os.clock()
		airAt = -math.huge, -- when they were last off the ground
	}
end

-- Called by GunController when someone else's gun is heard firing.
function SpectateController.shot(_self, tool: Instance?)
	local now = view
	if not now or now.tool ~= tool then
		return
	end
	local cfg = now.cfg
	local clock = os.clock()
	now.shots = if clock - now.shotAt <= cfg.Recoil.ResetTime then now.shots + 1 else 1
	now.shotAt = clock
	local shell = now.vm.shell
	EffectsController:muzzleFlash(now.fx, cfg, shell and ViewmodelController:toWorld(shell.CFrame).Position)
	now.slide:fire()
	ViewmodelController:shot(now.vm)
	now.kick:fire(now.aimAlpha)
	local template = now.vm.shell
	if template and not cfg.CycleDelay and not cfg.Launcher then
		local cf = camera.CFrame
		local velocity = cf.RightVector * rng:NextNumber(6, 9) + cf.UpVector * rng:NextNumber(3.5, 6)
		EffectsController:ejectShell(template, ViewmodelController:toWorld(template.CFrame), velocity, cfg.CasingColor)
	end
end

-- Their eyes: the camera goes where they look, and their gun and hands are drawn in front of it.
local function firstPerson(dt: number, character: Model, head: BasePart)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	if hidden ~= character then
		clearView()
		hidden = character
	end
	BombController.watched = character -- their defuse kit
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 1 -- the real gun, arms and head: we are looking out of them
		end
	end

	local pitch = (character:GetAttribute(CharacterPose.Attribute) or 0) :: number
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local yaw = if flat.Magnitude > 1e-3 then math.atan2(-flat.X, -flat.Z) else 0
	local aim = CFrame.fromOrientation(pitch, yaw, 0).LookVector
	local goal = head.Position + Vector3.new(0, 0.2, 0)
	local from = eye
	if from and (from - goal).Magnitude < 20 then
		eye = from:Lerp(goal, 1 - math.exp(-MOVE_FOLLOW * dt))
		looking = looking:Lerp(aim, 1 - math.exp(-TURN_FOLLOW * dt))
		looking = if looking.Magnitude > 1e-3 then looking.Unit else aim
	else
		eye, looking = goal, aim
	end
	local at = (eye or goal) - Vector3.yAxis * SpectateItemController.lowered
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAlong(at, looking)
	camera.Focus = CFrame.new(at + looking * 10)

	SpectateItemController:step(dt, character, root)

	local tool = heldGun(character)
	if view and view.tool ~= tool then
		ViewmodelController:destroy(view.vm)
		view = nil
	end
	if tool and not view and ViewmodelController:isReady(tool) then
		view = newView(tool, character)
	end
	local now = view
	if not now then -- a knife, a gadget or nothing: the crosshair stays, at rest, as it does for them
		crosshairShown = true
		GunHud:watch(target and target:GetAttribute(CrosshairSettings.Attribute), nil, 0, nil, false, false)
		return
	end
	local cfg = now.cfg
	local reloading = tool:GetAttribute("Reloading") == true
	if reloading and not now.reloading then
		now.reloadStart = os.clock()
	elseif not reloading and now.reloading and not cfg.ShellTime then
		ViewmodelController:reload(now.vm, nil)
	end
	now.reloading = reloading

	-- they are aiming down sights: so are we, through their eyes
	local aiming = character:GetAttribute("Aiming") == true and not reloading
	now.aimAlpha = approach(now.aimAlpha, if aiming then 1 else 0, dt, cfg.AimTime)
	CameraController:setFov(CameraController.BaseFov + (cfg.AimFov - CameraController.BaseFov) * now.aimAlpha)
	now.aim.target = if aiming then 1 else 0
	local offset = cfg.HipOffset:Lerp(cfg.AimOffset, now.aim:step(dt))
	-- a sniper: through the scope, as they see it
	local scoped = cfg.Scope == true and now.aimAlpha > 0.85
	ViewmodelController:setVisible(now.vm, not scoped)
	-- and with their crosshair, opening up as theirs does
	local velocity = root.AssemblyLinearVelocity
	local clock = os.clock()
	if math.abs(velocity.Y) > AIR_SPEED then
		now.airAt = clock
	end
	crosshairShown = true
	GunHud:watch(
		target and target:GetAttribute(CrosshairSettings.Attribute),
		GunSpread.parts(cfg, {
			aim = now.aimAlpha,
			speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude,
			landed = clock - now.airAt,
			bloom = if clock - now.shotAt <= cfg.Recoil.ResetTime then now.shots else 0,
			crouched = character:GetAttribute(CharacterPose.CrouchAttribute) == true,
		}),
		now.aimAlpha,
		if cfg.Pellets then cfg.PelletSpread or 0 else nil,
		scoped,
		ViewmodelController:hasReticle(now.vm)
	)
	ViewmodelController:showReticle(now.vm, GunHud:reticle(now.aimAlpha, true, target and target:GetAttribute(CrosshairSettings.Attribute)))
	local lowered, moved = now.motion:step(dt, root, now.aimAlpha)
	moved *= now.kick:step(dt, now.aimAlpha)
	local tilt = 0
	if cfg.ShellTime then
		now.shellAlpha = approach(now.shellAlpha, if reloading then 1 else 0, dt, 0.25)
		tilt = now.shellAlpha
		local loading = math.max(os.clock() - now.reloadStart - cfg.ShellStart, 0)
		ViewmodelController:loadShells(now.vm, now.shellAlpha, if reloading then loading / cfg.ShellTime % 1 else nil)
	elseif reloading then
		local progress = (os.clock() - now.reloadStart) / cfg.ReloadTime
		if progress < 1 then
			tilt = ViewmodelController:reload(now.vm, progress, tool:GetAttribute("Ammo") == 0)
		end
	end
	local drawing = RackPose.progress(tool)
	local pulling = ViewmodelController:pullBack(now.vm, drawing)
	if drawing then
		tilt, now.turned = pulling, now.vm.rackTurn
	elseif reloading then
		now.turned = cfg.ReloadTilt
	end
	now.tilt.target = tilt
	tilt = now.tilt:step(dt)
	local dip = lowered * CFrame.identity:Lerp(now.turned, tilt)
	local empty = tool:GetAttribute("Ammo") == 0 and not reloading
	ViewmodelController:setSlide(now.vm, now.slide:step(dt, now.vm.staysOpen or empty))
	now.vm.aim = now.aimAlpha
	ViewmodelController:pivotTo(now.vm, camera.CFrame * offset * dip * moved)
end

-- Down on the bomb, going slowly round it.
local function fromAbove(dt: number, now: { position: Vector3, angle: number })
	now.angle += BOMB_TURN * dt
	local from = now.position + Vector3.yAxis
	local way = Vector3.new(math.cos(now.angle) * BOMB_LEAN, 1, math.sin(now.angle) * BOMB_LEAN) * BOMB_HEIGHT
	local ceiling = workspace:Spherecast(from, 0.4, way, GrenadeFlight.params())
	local at = from + (if ceiling then way.Unit * math.max(ceiling.Distance - 0.2, 1) else way)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(at, now.position)
	camera.Focus = CFrame.new(now.position)
end

-- Attacking with the whole team dead and the bomb planted: whether the view is the bomb's, or about to be.
local function watchBomb(dt: number, list: { Instance }): boolean
	if bombOver then
		return false
	end
	if bombView then
		fromAbove(dt, bombView) -- to the end of the round, whatever becomes of it
		return true
	end
	if #list > 0 then
		aloneSince = nil
		return false
	end
	local since = aloneSince or os.clock()
	aloneSince = since
	local position = BombController:plantedAt()
	if not position or not player.Team or player.Team.Name ~= "Attackers" then
		return false
	end
	if os.clock() - since < BOMB_WAIT then
		-- stays where it is meanwhile: on our body, or where the last teammate died
		if watched then
			clearView()
			SpectateHud.set(nil)
			context.Enabled = false
		end
		return true
	end
	clearView()
	DeathCameraController:stop()
	CameraController:setFov(CameraController.BaseFov)
	context.Enabled = false
	target, eye, watched = nil, nil, false
	SpectateHud.set("THE BOMB", false)
	RoundController:watchBomb()
	bombView = { position = position, angle = rng:NextNumber(0, math.pi * 2) }
	fromAbove(dt, bombView :: any)
	return true
end

-- Back to our own eyes.
local function stop(humanoid: Humanoid)
	deadSince, target, eye, watched = nil, nil, nil, false
	aloneSince, bombView, bombOver = nil, nil, false
	clearView()
	camera.CameraType = Enum.CameraType.Custom
	context.Enabled = false
	SpectateHud.set(nil)
	DeathCameraController:stop()
	camera.CameraSubject = humanoid
	local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, flat.Unit) -- not looking down at the floor
	end
end

local function update(dt: number)
	-- The body comes a little before the Alive attribute does, so go by the body, or we would turn the
	-- new one's camera back to whoever we were watching.
	local humanoid = living()
	if humanoid then
		if deadSince then
			stop(humanoid)
		end
		return
	elseif player:GetAttribute("Alive") then
		return
	end
	local since = deadSince or os.clock()
	deadSince = since
	local list = choices()
	if watchBomb(dt, list) then
		return
	end
	if os.clock() - since < BODY_TIME then
		return
	end

	if not target or not table.find(list, target) then
		switch(1) -- the one we watched died or left, or a teammate has come along
		if not target and watched then
			-- nobody left on the team: our own body again
			watched = false
			clearView()
			SpectateHud.set(nil)
			DeathCameraController:resume()
		end
	end
	context.Enabled = #list > 0 and not MouseController.free
	SpectateHud.set(if target then nameOf(target) else nil, #list > 1)

	local character = target and bodyOf(target)
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if character and head then
		DeathCameraController:stop()
		watched = true
		camera.CameraSubject = head
		firstPerson(dt, character, head)
	end
end

-- Whoever we are watching through their eyes (a Player, or a bot's folder), or nil.
function SpectateController.watching(_self): Instance?
	return if watched then target else nil
end

function SpectateController.init(_self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	SmokeController.eyes = function()
		return SpectateController:watching() or player
	end
	KillFeed.watching = function() -- their kills are shown to us as they are to them
		local who = SpectateController:watching()
		return if who then idOf(who) else nil
	end
	-- the round is over (or the half, or the game): the bomb is not watched any more
	RoundController.onEnded = function()
		bombOver = true
		aloneSince = nil
		if bombView then
			bombView = nil
			clearView()
			SpectateHud.set(nil)
			DeathCameraController:resume()
		end
	end
	context = Instance.new("InputContext")
	context.Name = "SpectateContext"
	context.Enabled = false
	for name, entry in
		{
			Next = { keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR1 }, step = 1 },
			Previous = { keys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL1 }, step = -1 },
		}
	do
		local action = Instance.new("InputAction")
		action.Name = name
		for _, key in entry.keys do
			local binding = Instance.new("InputBinding")
			binding.Name = key.Name
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Parent = context
		Keybinds.register("Spectate" .. name, action)
		action.Pressed:Connect(function()
			switch(entry.step)
		end)
	end
	context.Parent = script
end

function SpectateController.start(_self)
	if FLAGS.TEAMS_ENABLED then
		-- with DeathCameraController, right after Roblox's camera
		RunService:BindToRenderStep("SpectateController", Enum.RenderPriority.Camera.Value + 1, update)
	end
end

return SpectateController
