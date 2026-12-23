-- The player's side of abilities and gadgets (AbilityService decides everything): Q and E, the left button
-- with a gadget in hand, piloting a drone (WASD walks it any way, space jumps every few seconds, the mouse
-- looks, the left button sets it off; it only sees so far) and being flashed.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Held = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Held"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GrenadeFlight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeFlight"))
local DroneWalk = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DroneWalk"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AbilityConfig"))
local ReplayLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReplayLog"))
local AbilityFx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AbilityFx"))
local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local Bodies = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bodies"))
local Bots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bots"))
local ViewmodelMotion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ViewmodelMotion"))
local Look = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Look"))
local Simulation = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MovementSimulation"))
local GunConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GunConfig"))
local BodyViewController = require(script.Parent.BodyViewController)
local MouseController = require(script.Parent.MouseController)
local SpectateController = require(script.Parent.SpectateController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local InventoryHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("InventoryHud"))
local NoiseOverlay = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("NoiseOverlay"))
local ControlHints = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))
local AgentAim = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("AbilityAim"))

local HELD = CFrame.new(0.35, -0.8, -2) * CFrame.Angles(math.rad(14), math.rad(3), math.rad(-3)) -- a gadget in hand, in camera space
-- by its sides, a hand on each
local RIGHT_HAND = ViewmodelController.gripPose(Vector3.new(0.42, -0.12, 0.12), Vector3.new(0.45, -0.5, 0.75), Vector3.new(-0.15, 1, 0.35))
local LEFT_HAND = ViewmodelController.gripPose(Vector3.new(-0.42, -0.12, 0.12), Vector3.new(-0.45, -0.5, 0.75), Vector3.new(0.15, 1, 0.35))
-- How each gadget is held: where it sits in camera space, how big it is drawn, and the hands on it.
local HOLD = { At = HELD, Scale = 0.6, Right = RIGHT_HAND, Left = LEFT_HAND :: CFrame? }
-- the C4 lies across both palms, turned so its receiver reads the right way up
local ACROSS = CFrame.Angles(0, math.pi / 2, 0)
local C4_HOLD = {
	At = CFrame.new(0.35, -0.72, -1.9) * CFrame.Angles(math.rad(26), math.rad(3), math.rad(-3)) * ACROSS,
	Scale = 0.65,
	Right = ACROSS:Inverse() * ViewmodelController.gripPose(Vector3.new(0.4, -0.16, 0.12), Vector3.new(0.55, -0.4, 0.75), Vector3.new(-0.35, 0.9, 0.35)),
	Left = ACROSS:Inverse() * ViewmodelController.gripPose(Vector3.new(-0.4, -0.16, 0.12), Vector3.new(-0.55, -0.4, 0.75), Vector3.new(0.35, 0.9, 0.35)) :: CFrame?,
}
-- and once it is thrown, its detonator is in one fist, its button facing us
local FACING = CFrame.Angles(0, math.pi, 0)
local DETONATOR_HOLD = {
	At = CFrame.new(0.42, -0.5, -1.55) * CFrame.Angles(math.rad(16), math.rad(14), math.rad(6)) * FACING,
	Scale = 0.9,
	Right = FACING:Inverse() * ViewmodelController.gripPose(Vector3.new(0, -0.2, 0.06), Vector3.new(0.1456, 0.5446, 0.8259), Vector3.new(-0.0946, 0.8387, -0.5364)),
	Left = nil :: CFrame?,
}
local STEER_EVERY = 0.05
local EYE = 0.5 -- the view, above the drone's middle

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local motion: any = nil -- how the held gadget sways, from ViewmodelMotion

local AbilityController = { networker = nil :: any }

local viewmodel: any = nil -- the gadget in our own hand
local heldTool: Tool? = nil
local hold = HOLD -- how it is held
local refitted: RBXScriptConnection? = nil -- the C4 in hand becoming its detonator

local craft: BasePart? = nil -- being piloted
local piloting = false -- told to pilot one, even while its part hasn't streamed in yet
local yaw, pitch = 0, 0
local moving = Vector2.zero
local nextSteer = 0
local endsAt = 0
local walkSpeed = 20
local walk: DroneWalk.State? = nil -- our own copy of the walk, a little ahead of the server's: the view follows it
local nextJump = 0
local saved: { fogStart: number, fogEnd: number, fogColor: Color3, atmospheres: { Atmosphere } }? = nil
local droneGui: ScreenGui? = nil
local droneHint: any = nil -- ControlHints

local function living(): (Model?, BasePart?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character, character:FindFirstChild("Head") :: BasePart?, character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Where an ability starts from, and which way.
local function aim(): (Vector3?, Vector3?)
	local _, head = living()
	if not head then
		return nil
	end
	local from = camera.CFrame.Position
	if (from - head.Position).Magnitude > 6 then
		from = head.Position
	end
	return from, camera.CFrame.LookVector
end

local function use(key: string)
	local from, direction = aim()
	-- while flying, E still works: it blows the camera drone up
	if from and not MouseController.free then
		AbilityController.networker:fire("use", key, from, direction)
	end
end

local function putAway()
	heldTool = nil
	if refitted then
		refitted:Disconnect()
		refitted = nil
	end
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
end

-- Puts the gadget in hand on screen, as it is now.
local function show(tool: Tool)
	local handle = tool:WaitForChild("Handle", 5) :: BasePart?
	if not handle or heldTool ~= tool then
		return
	end
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
	end
	hold = if tool:GetAttribute("Kind") ~= "C4" then HOLD elseif tool:GetAttribute(Held.REFITS) then DETONATOR_HOLD else C4_HOLD
	viewmodel = ViewmodelController:buildItem(tool, handle, hold.Scale, hold.Right, hold.Left)
	motion = ViewmodelMotion.new(GunConfig.Base.Springs)
end

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	putAway()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(putAway)
	if stopHeld then
		stopHeld()
	end
	-- what we hold (Shared/Held): tools stay in the Backpack
	stopHeld = Held.onChanged(function(who, child, was)
		if who ~= player or player.Character ~= character then
			return
		end
		if was and was == heldTool then
			putAway()
		end
		if not child or humanoid.Health <= 0 or not CollectionService:HasTag(child, "Gadget") then
			return
		end
		putAway()
		heldTool = child
		refitted = child:GetAttributeChangedSignal(Held.REFITS):Connect(function()
			show(child)
		end)
		show(child)
	end)
end

-- The drone sees only Vision studs: fog closes in (the sky's haze is put aside meanwhile, as it hides fog).
local function shortSight(on: boolean)
	if on and not saved then
		local atmospheres = {}
		for _, child in Lighting:GetChildren() do
			if child:IsA("Atmosphere") then
				table.insert(atmospheres, child)
				child.Parent = nil
			end
		end
		saved = { fogStart = Lighting.FogStart, fogEnd = Lighting.FogEnd, fogColor = Lighting.FogColor, atmospheres = atmospheres }
		local vision = Config.Drone.Vision
		Lighting.FogStart = vision * 0.35
		Lighting.FogEnd = vision
		Lighting.FogColor = Color3.fromRGB(14, 26, 20)
	elseif not on and saved then
		Lighting.FogStart = saved.fogStart
		Lighting.FogEnd = saved.fogEnd
		Lighting.FogColor = saved.fogColor
		for _, atmosphere in saved.atmospheres do
			atmosphere.Parent = Lighting
		end
		saved = nil
	end
	if droneGui then
		droneGui.Enabled = on
	end
end

-- A green tint and a frame round the screen, and its keys, with the time left, over the ability bar.
local function buildDroneGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DroneFeed"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Enabled = false
	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromScale(1, 1)
	tint.BackgroundColor3 = Color3.fromRGB(40, 255, 140)
	tint.BackgroundTransparency = 0.93
	tint.BorderSizePixel = 0
	tint.Parent = gui
	NoiseOverlay.add(gui)
	local border = Instance.new("Frame")
	border.Size = UDim2.new(1, -16, 1, -16)
	border.Position = UDim2.fromOffset(8, 8)
	border.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(60, 220, 140)
	stroke.Thickness = 4
	stroke.Parent = border
	border.Parent = gui
	droneHint = ControlHints.new(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	droneGui = gui
end

local function stopFlying()
	local was = piloting or craft ~= nil
	piloting = false
	walk = nil
	shortSight(false)
	if not was then
		return
	end
	if craft then
		camera.CameraType = Enum.CameraType.Custom
	end
	craft = nil
	BodyViewController:leave("Drone")
	local _, _, root = living()
	if root then
		root:SetAttribute("Busy", nil)
	end
end

-- Our drone, by the tag the server puts on it.
local function findDrone(): BasePart?
	local folder = workspace:FindFirstChild("Abilities")
	if not folder then
		return nil
	end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("DroneOwner") == player.UserId then
			return child
		end
	end
	return nil
end

local function takeControl(part: BasePart)
	craft = part
	walk = DroneWalk.new(part.Position)
	local look = part.CFrame.LookVector
	yaw, pitch = math.atan2(-look.X, -look.Z), 0
	camera.CameraType = Enum.CameraType.Scriptable
end

-- Called by AbilityService: pilot this for `seconds`, or with nil stop.
function AbilityController.pilot(_self, part: BasePart?, seconds: number, speed: number?)
	if not part and seconds <= 0 then
		stopFlying()
		return
	end
	local character, _, root = living()
	if not character or not root then
		return
	end
	BodyViewController:enter("Drone")
	root:SetAttribute("Busy", true)
	piloting = true
	endsAt = os.clock() + seconds
	walkSpeed = speed or Config.Drone.Speed
	nextJump = 0
	shortSight(true)
	part = part or findDrone()
	if part then
		takeControl(part)
	end
end

local function jump()
	local state = walk
	if not craft or not state or os.clock() < nextJump then
		return
	end
	if DroneWalk.jump(state, Config.Drone.Jump) then
		nextJump = os.clock() + Config.Drone.JumpEvery
		AbilityController.networker:fire("jump")
	end
end

-- Called by AbilityService.
function AbilityController.flashed(_self, seconds: number)
	if not ReplayLog.active then
		InventoryHud.flash(seconds)
	end
end

-- Called by AbilityService for the agent abilities (Interface/Game/AbilityAim does them).
function AbilityController.warp(_self, ...)
	AgentAim:warp(...)
end

function AbilityController.riftDenied(_self)
	AgentAim:riftDenied()
end

function AbilityController.dropcam(_self, ...)
	AgentAim:dropcam(...)
end

function AbilityController.scanned(_self, ...)
	AgentAim:scanned(...)
end

function AbilityController.scannedMe(_self, ...)
	AgentAim:scannedMe(...)
end

-- A teammate's ability on that key: we are told which it is and whether they have a use of it.
local function theirs(source: Instance, key: string): any
	local name = source:GetAttribute("Ability" .. key) :: string?
	if not name then
		return nil
	end
	local ready = ((source:GetAttribute("Charges" .. key) or 0) :: number) > 0
	return { item = name, name = string.gsub(name, "(%l)(%u)", "%1 %2"), key = key, ready = ready }
end

-- The ability bar, and the lines above it: the shield and what an ability in use is doing, and the health under them.
local function showAbilities(flying: string?)
	-- watching a teammate: their abilities and shield, not ours
	local watching = SpectateController:watching()
	local states, words = {}, { flying }
	for _, key in { "Q", "E" } do
		local state, doing
		if watching then
			state = theirs(watching, key)
		else
			state, doing = AgentAim.state(key)
			state = state or theirs(player, key)
		end
		states[key] = state
		table.insert(words, doing)
	end
	local character = if watching then Bodies.of(watching) else living()
	local shield = character and character:GetAttribute("Shield")
	if type(shield) == "number" and shield > 0 then
		table.insert(words, `SHIELD {math.ceil(shield)}`)
	end
	local text = table.concat(words, "  ·  ")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		text ..= `{if text ~= "" then "\n" else ""}HEALTH {math.ceil(humanoid.Health)}`
	end
	InventoryHud.abilities(states.Q, states.E, text)
end

local function update(dt: number)
	local left = math.max(endsAt - os.clock(), 0)
	showAbilities(if piloting then `DRONE {math.ceil(left)}s` else nil)
	if viewmodel then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lowered, moved = motion:step(dt, root, 0)
		ViewmodelController:pivotTo(viewmodel, camera.CFrame * hold.At * lowered * moved)
	end
	if piloting and not craft then
		-- it hasn't streamed in yet
		local found = findDrone()
		if found then
			takeControl(found)
		elseif os.clock() > endsAt or not living() then
			stopFlying()
		end
		return
	end
	local part = craft
	local state = walk
	if not part or not state then
		return
	end
	if not part.Parent or not living() then
		stopFlying()
		return
	end
	-- the mouse turns the view, and the drone with it: it has to stay locked to the middle for that, as
	-- nothing else locks it while the camera is ours
	local mouse = Vector2.zero
	if not MouseController.free then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		mouse = Look.delta() * Sensitivity.look() * Sensitivity.PerPixel * Config.Drone.Look
	end
	yaw -= mouse.X
	pitch = math.clamp(pitch - mouse.Y, -1.3, 1.3)
	part.LocalTransparencyModifier = 1 -- we're inside it, so it would fill the view
	for _, piece in part:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.LocalTransparencyModifier = 1
		end
	end
	local facing = CFrame.fromOrientation(pitch, yaw, 0)
	-- along the floor, any way: W and S along where we look, A and D across it
	local level = CFrame.fromOrientation(0, yaw, 0)
	local stick = Simulation.moveState(player) -- (a controller's, or the thumbstick on the screen)
	local way = if stick.Magnitude > moving.Magnitude then stick else moving
	local move = level.LookVector * way.Y + level.RightVector * way.X
	if move.Magnitude > 1 then
		move = move.Unit
	end
	DroneWalk.step(state, move, walkSpeed, Config.Drone.Gravity, dt, GrenadeFlight.params())
	-- the real drone is where the server has it; stay close to it
	local real = part.Position
	if (real - state.position).Magnitude > 4 then
		state.position = real
		state.fall = 0
	else
		state.position = state.position:Lerp(real, math.min(dt * 1.5, 1))
	end
	camera.CFrame = facing + state.position + Vector3.yAxis * EYE
	if os.clock() >= nextSteer then
		nextSteer = os.clock() + STEER_EVERY
		AbilityController.networker:fire("steer", move, facing.LookVector)
	end
	if droneHint then
		local jumpIn = nextJump - os.clock()
		local jumps = if jumpIn > 0 then `JUMP IN {math.ceil(jumpIn)}` else "JUMP"
		droneHint.set({ { "WASD", "DRIVE" }, { "SPACE", jumps }, { "LMB", "DETONATE" } }, string.format("DRONE  %.1f", left))
	end
end

local function action(context: InputContext, name: string, keys: { string | Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	for _, key in keys do
		Keybinds.binding(key, new)
	end
	new.Parent = context
	return new
end

-- The server says what to show (Shared/AbilityFx); each screen makes it.
function AbilityController.fx(_self, name: string, ...)
	local make = (AbilityFx :: any)[name]
	if make and not ReplayLog.active then -- (not during a kill cam)
		make(...)
	end
end

function AbilityController.init(self)
	self.networker = Networker.client.new("AbilityService", self)
	AgentAim.connect(function(...)
		self.networker:fire(...)
	end)
end

function AbilityController.start(_self)
	local context = Instance.new("InputContext")
	context.Name = "AbilityContext"
	-- Q and E take the ability out, like a gadget (Interface/Game/AbilityAim does the rest)
	for key, id in { Q = "AbilityQ", E = "AbilityE" } do
		local input = action(context, if key == "Q" then "Cheap" else "Expensive", { id, Keybinds.Pad[id] })
		input.Pressed:Connect(function()
			local character = living()
			if character and character:GetAttribute("Rifting") then
				return -- the rift is playing
			end
			if not MouseController.free and not AgentAim.press(key) then
				use(key)
			end
		end)
		input.Released:Connect(function()
			AgentAim.release(key)
		end)
	end
	action(context, "Gadget", { "Fire", Enum.KeyCode.ButtonR2 }).Pressed:Connect(function()
		if piloting then
			AbilityController.networker:fire("blowDrone") -- the same button that sent it out sets it off
			return
		end
		local from, direction = aim()
		if heldTool and from and not MouseController.free then
			AbilityController.networker:fire("gadget", from, direction)
		end
	end)

	local fly = Instance.new("InputAction")
	fly.Name = "Fly"
	fly.Type = Enum.InputActionType.Direction2D
	local keys = Instance.new("InputBinding")
	keys.Name = "Keys"
	keys.Up, keys.Down, keys.Left, keys.Right = Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.A, Enum.KeyCode.D
	keys.Parent = fly
	fly.Parent = context
	fly.StateChanged:Connect(function(value: Vector2)
		moving = value
	end)
	action(context, "DroneJump", { "Jump", Enum.KeyCode.ButtonA }).Pressed:Connect(jump)
	context.Parent = script
	buildDroneGui()

	player.CharacterAdded:Connect(function(character)
		stopFlying()
		watch(character)
	end)
	if player.Character then
		watch(player.Character)
	end
	RunService:BindToRenderStep("AbilityController", Enum.RenderPriority.Camera.Value + 40, update)
end

return AbilityController
