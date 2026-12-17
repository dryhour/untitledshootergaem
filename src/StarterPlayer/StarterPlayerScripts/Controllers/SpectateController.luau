-- With FLAGS.TEAMS_ENABLED, what you see from dying until the next round: a moment of your own body
-- (DeathCameraController), then whoever on your team is still alive, through their eyes: where they look,
-- with the gun and arms they hold up, which fire, reload and move as theirs do. Click for the next one,
-- right click for the last. With no teammates left it is anyone alive.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local GunStats = require(Shared:WaitForChild("GunStats"))
local Slide = require(Shared:WaitForChild("Slide"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local EffectsController = require(script.Parent.EffectsController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local DeathCameraController = require(script.Parent.DeathCameraController)
local MouseController = require(script.Parent.MouseController)
local RoundController = require(script.Parent.RoundController)

local SpectateHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("SpectateHud"))

local BODY_TIME = 3 -- seconds spent on our own body first
local TURN_FOLLOW = 30 -- how closely the view follows where they look
local MOVE_FOLLOW = 40 -- and where they are

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local deadSince: number? = nil -- os.clock()
local target: Player? = nil
local eye: Vector3? = nil -- where the view is, once we have seen someone
local looking = Vector3.zAxis -- and which way
local hidden: Model? = nil -- whose body is out of sight, as we are inside it
local view: any = nil -- the gun they hold: { tool, cfg, vm, motion, springs, fx, reloading, ... }
local rng = Random.new()

local context: InputContext

local SpectateController = {}

local function choices(): { Player }
	local team, anyone = {}, {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Alive") then
			table.insert(anyone, other)
			if other.Team == player.Team then
				table.insert(team, other)
			end
		end
	end
	local list = if #team > 0 then team else anyone
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

-- Moves on to the player `step` places along.
local function switch(step: number)
	local list = choices()
	local index = target and table.find(list, target)
	local new = if index then list[(index - 1 + step) % #list + 1] else list[1]
	if new and new ~= target then
		RoundController:watch(new) -- has the server load the map around them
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
local function clearView()
	if view then
		ViewmodelController:destroy(view.vm)
		view = nil
	end
	if hidden then
		for _, d in hidden:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
		hidden = nil
	end
end

local function heldGun(character: Model): Tool?
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and CollectionService:HasTag(child, "Gun") then
			return child
		end
	end
	return nil
end

local function newView(tool: Tool, character: Model)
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
		pos = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping),
		rot = Springs.new(Vector3.zero, s.Recoil.Speed, s.Recoil.Damping),
		tilt = Springs.new(0, s.Reload.Speed, s.Reload.Damping),
		fx = EffectsController:muzzle(vm.muzzleFx),
		reloading = false,
		reloadStart = 0,
		shellAlpha = 0,
		slide = Slide.new(),
	}
end

-- Called by GunController when someone else's gun is heard firing.
function SpectateController.shot(_self, tool: Instance?)
	local now = view
	if not now or now.tool ~= tool then
		return
	end
	local cfg = now.cfg
	EffectsController:muzzleFlash(now.fx, cfg)
	now.slide:fire()
	now.pos:kick(Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0.2, 0.6), rng:NextNumber(3, 4)))
	now.rot:kick(Vector3.new(rng:NextNumber(60, 85), rng:NextNumber(-20, 20), rng:NextNumber(-45, 45)))
	local template = now.vm.shell
	if template and not cfg.CycleDelay then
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
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1 -- the real gun, arms and head: we are looking out of them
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
	local at = eye or goal
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAlong(at, looking)
	camera.Focus = CFrame.new(at + looking * 10)

	local tool = heldGun(character)
	if view and view.tool ~= tool then
		ViewmodelController:destroy(view.vm)
		view = nil
	end
	if tool and not view then
		view = newView(tool, character)
	end
	local now = view
	if not now then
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

	local lowered, moved = now.motion:step(dt, root, 0)
	local rot = now.rot:step(dt)
	moved *= CFrame.new(now.pos:step(dt)) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
	local tilt, step = 0, nil
	if cfg.ShellTime then
		now.shellAlpha = approach(now.shellAlpha, if reloading then 1 else 0, dt, 0.25)
		tilt = now.shellAlpha
		local loading = math.max(os.clock() - now.reloadStart - cfg.ShellStart, 0)
		ViewmodelController:loadShells(now.vm, now.shellAlpha, loading / cfg.ShellTime % 1)
	elseif reloading then
		local progress = (os.clock() - now.reloadStart) / cfg.ReloadTime
		if progress < 1 then
			tilt, step = ViewmodelController:reload(now.vm, progress)
		end
	end
	now.tilt.target = tilt
	tilt = now.tilt:step(dt)
	local dip = lowered * CFrame.identity:Lerp(cfg.ReloadTilt or CFrame.identity, tilt)
	local empty = tool:GetAttribute("Ammo") == 0 and not reloading
	ViewmodelController:setSlide(now.vm, now.slide:step(dt, empty))
	ViewmodelController:pivotTo(now.vm, camera.CFrame * cfg.HipOffset * dip * moved)
	if step == "in" then
		now.pos:kick(Vector3.new(0, 1.5, 0))
		now.rot:kick(Vector3.new(45, 0, rng:NextNumber(-20, 20)))
	end
end

-- Back to our own eyes.
local function stop(humanoid: Humanoid)
	deadSince, target, eye = nil, nil, nil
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
	if os.clock() - since < BODY_TIME then
		return
	end

	local list = choices()
	if not target or not table.find(list, target) then
		switch(1) -- the one we watched died or left, or a teammate has come along
	end
	context.Enabled = #list > 0 and not MouseController.free
	SpectateHud.set(if target then target.DisplayName else nil, #list > 1)

	local character = target and target.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if character and head then
		DeathCameraController:stop()
		camera.CameraSubject = head
		firstPerson(dt, character, head)
	end
end

function SpectateController.init(_self)
	if not FLAGS.TEAMS_ENABLED then
		return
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
