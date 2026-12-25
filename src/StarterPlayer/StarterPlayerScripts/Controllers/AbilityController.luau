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
local GadgetPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GadgetPose"))
local CharacterPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterPose"))
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))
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
local Aim = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AbilityAim"))
local BearTrapController = require(script.Parent.BearTrapController)
local BodyViewController = require(script.Parent.BodyViewController)
local GhostController = require(script.Parent.GhostController)
local PickUpController = require(script.Parent.PickUpController)
local MouseController = require(script.Parent.MouseController)
local RoundController = require(script.Parent.RoundController)
local SpectateController = require(script.Parent.SpectateController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local InventoryHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("InventoryHud"))
local NoiseOverlay = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("NoiseOverlay"))
local ControlHints = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))
local AgentAim = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("AbilityAim"))

-- What the left button does with each gadget: seconds until it is done (the server is told) and until the hands are free
-- again (Shared/GadgetPose has the moves), its sound, and how big the gadget is drawn.
local USES: { [string]: { Scale: number, Sends: number, Ends: number, Sound: string } } = {
	Drone = { Scale = GadgetPose.DroneScale, Sends = GadgetPose.SetDown, Ends = GadgetPose.SetDown + 0.3, Sound = "DroneSet" },
	C4 = { Scale = GadgetPose.C4Scale, Sends = GadgetPose.TossRelease, Ends = GadgetPose.TossTime, Sound = "GrenadeToss" },
	-- (its hands stay on it while it opens; the tool goes then, or it wasn't put down after all)
	-- the button is held until it is down: let go of sooner, it stays in hand (letGo)
	BearTrap = { Scale = GadgetPose.TrapScale, Sends = GadgetPose.TrapDown, Ends = GadgetPose.TrapDown + Config.BearTrap.Open + 1, Sound = "TrapSet" },
	Detonator = { Scale = GadgetPose.DetonatorScale, Sends = 0.05, Ends = GadgetPose.PressTime, Sound = "C4Press" },
}
local REFUSED = 1.2 -- seconds after which one still in hand wasn't used after all
local EYE_LOWEST = 1.6 -- studs above the floor the view stays, bending down
local STEER_EVERY = 0.05
local EYE = 0.5 -- the view, above the drone's middle

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local motion: any = nil -- how the held gadget sways, from ViewmodelMotion

local AbilityController = { networker = nil :: any }

local viewmodel: any = nil -- the gadget in our own hand
local heldTool: Tool? = nil
local kind = "Drone" -- which it is, of USES
-- What the hands are doing with it since the button went down: it is used (`sent`) partway through.
type Use = { kind: string, at: number, sent: boolean, dip: number, ahead: number, turn: number, spot: CFrame?, root: BasePart? }
local using: Use? = nil
local after: { viewmodel: any, motion: any, at: number }? = nil -- the hand lowering a detonator that is no longer ours
local refitted: RBXScriptConnection? = nil -- the C4 in hand becoming its detonator

local craft: BasePart? = nil -- being piloted
local piloting = false -- told to pilot one, even while its part hasn't streamed in yet
local yaw, pitch = 0, 0
local moving = Vector2.zero
local nextSteer = 0
local endsAt = 0
local walkSpeed = 20
local haunting = false -- it is our ghost (AbilityConfig.Experience), not a drone: it heads forward by itself
local heading, turning = Vector3.zAxis, 0 -- which way, and how fast it is coming round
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

local function clearAfter()
	if after then
		ViewmodelController:destroy(after.viewmodel)
		after = nil
	end
end

-- Setting a bear trap: we stay where we are, crouched over it and looking at it (BombController turns the view), until it is
-- open.
local function stoop(root: BasePart, at: Vector3?)
	root:SetAttribute("Busy", if at then true else nil)
	root:SetAttribute("KeepCrouch", if at then true else nil)
	root:SetAttribute("LookAt", at)
end

local function putAway()
	heldTool = nil
	if using and using.root then
		stoop(using.root, nil)
	end
	if using and using.sent and using.kind == "Detonator" and viewmodel then
		clearAfter()
		after = { viewmodel = viewmodel, motion = motion, at = using.at }
		viewmodel = nil
	end
	using = nil
	if refitted then
		refitted:Disconnect()
		refitted = nil
	end
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
end

local function frameOf(what: string, time: number?): GadgetPose.Frame
	if what == "BearTrap" then
		local now = using
		if not time or not now or not now.spot then
			return GadgetPose.trap()
		end
		local seen = camera.CFrame:ToObjectSpace(now.spot * CFrame.new(0, GadgetPose.TrapHinge, 0))
		local floor = GadgetPose.near(seen, GadgetPose.TrapScale, camera.FieldOfView, ViewmodelController.fov())
		return GadgetPose.trap(time, floor, BearTrapController:placedFor(now.at), Config.BearTrap.Open)
	end
	return if what == "Drone" then GadgetPose.drone(time) elseif what == "C4" then GadgetPose.c4(time) else GadgetPose.detonator(time)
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
	local what = tool:GetAttribute("Kind")
	kind = if what == "BearTrap" then "BearTrap" elseif what ~= "C4" then "Drone" elseif tool:GetAttribute(Held.REFITS) then "Detonator" else "C4"
	local first = frameOf(kind, nil)
	viewmodel = ViewmodelController:buildItem(tool, handle, USES[kind].Scale, first.right, first.left)
	motion = ViewmodelMotion.new(GunConfig.Base.Springs)
end

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	putAway()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		putAway()
		clearAfter()
	end)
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
			if not using then -- (or when the arms are done throwing it: update)
				show(child)
			end
		end)
		show(child)
	end)
end

-- The drone sees only Vision studs: fog closes in (the sky's haze is put aside meanwhile, as it hides fog).
local function shortSight(on: boolean)
	if on and not saved and not haunting then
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
		droneGui.Enabled = on and not haunting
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
	GhostController:view(nil)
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
	walk = DroneWalk.new(if haunting then part.Position - Vector3.yAxis * (Config.Experience.Up - DroneWalk.HALF) else part.Position)
	local look = part.CFrame.LookVector
	heading, turning = Vector3.new(look.X, 0, look.Z).Unit, 0
	yaw, pitch = math.atan2(-look.X, -look.Z), 0
	camera.CameraType = Enum.CameraType.Scriptable
end

-- Bending down to put the drone on the floor: the view goes down and tips with it. The camera keeps the turns we give
-- it, but not the moves.
local bent, bentBy, bentAhead, bentTurn = 0, 0, 0, 0 -- how far (0 to 1), and all the way: studs down and forward, and radians
local turned = 0 -- how far down it is turned by now

-- As we looked before, at once: something else is about to take the view.
local function straighten()
	if turned ~= 0 then
		camera.CFrame *= CFrame.Angles(turned, 0, 0)
	end
	bent, turned = 0, 0
end

local function bend(dt: number)
	local down = using
	if down and down.kind == "Drone" then
		bent, bentBy, bentAhead, bentTurn = GadgetPose.dip(os.clock() - down.at), down.dip, down.ahead, down.turn
	elseif bent > 0 then
		bent = math.max(bent - dt / GadgetPose.DipBack, 0)
	end
	if bent <= 0 and turned == 0 then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Custom or not living() then
		bent, turned = 0, 0 -- not our eyes any more
		return
	end
	local turn = bentTurn * bent
	local view = camera.CFrame
	local ahead = Vector3.yAxis:Cross(view.RightVector) * bentAhead
	camera.CFrame = view * CFrame.Angles(turned - turn, 0, 0) + (ahead - Vector3.yAxis * bentBy) * bent
	turned = turn
end

-- Whether the buy phase keeps us from using what is in hand. A bear trap can be put down in it already, and defenders can
-- throw their C4, only not set it off (AbilityService).
local function tooEarly(): boolean
	local team = player.Team
	if Config.AnyoneEarly[kind] or (Config.PlacedEarly[kind] and team and team.Name == "Defenders") then
		return false
	end
	return RoundController:refuseThrow()
end

-- Where a bear trap would go: on the floor right under us, facing the way we look.
local function trapFrame(root: BasePart): CFrame?
	local spot, facing = Aim.trapSpot(root.Position, camera.CFrame.LookVector, root.CFrame.LookVector)
	if not spot then
		return nil
	end
	return CFrame.lookAlong(spot.Position, (facing - spot.Normal * facing:Dot(spot.Normal)).Unit, spot.Normal)
end

-- The button is up again, or the right one down, with the bear trap not on the floor yet: it stays in hand.
local function letGo()
	local use = using
	if not use or use.kind ~= "BearTrap" or use.sent then
		return
	end
	if use.root then
		stoop(use.root, nil)
	end
	using = nil
	AbilityController.networker:fire("startGadget", true)
end

-- The button with a gadget in hand: the hands do it, and the server hears of it when they have (step).
local function press()
	if not heldTool or not viewmodel or using or MouseController.free or not living() or tooEarly() then
		return
	end
	local new: Use = { kind = kind, at = os.clock(), sent = false, dip = 0, ahead = 0, turn = 0 }
	if kind == "Drone" then
		local eye = camera.CFrame
		local floor = workspace:Raycast(eye.Position, Vector3.yAxis * -8, GrenadeFlight.params())
		new.dip = math.clamp((if floor then floor.Distance else 8) - EYE_LOWEST, 0, GadgetPose.DipDown)
		local wall = workspace:Raycast(eye.Position, Vector3.yAxis:Cross(eye.RightVector) * 2, GrenadeFlight.params())
		new.ahead = math.clamp((if wall then wall.Distance else 2) - 0.6, 0, GadgetPose.DipAhead)
		local up = math.asin(math.clamp(eye.LookVector.Y, -1, 1))
		new.turn = math.max(up + math.rad(GadgetPose.DipPitch), 0)
	elseif kind == "BearTrap" then
		local _, _, root = living()
		local spot = if root then trapFrame(root) else nil
		if not root or not spot or math.abs(root.AssemblyLinearVelocity.Y) > 6 or root:GetAttribute("Trapped") then
			return -- no floor under us: it stays in hand
		end
		new.spot, new.root = spot, root
		stoop(root, spot.Position + spot.LookVector * 0.6) -- (right under us we would look between our own feet)
	end
	using = new
	AbilityController.networker:fire("startGadget")
end

-- Where the hands are in that by now.
local function step(now: number)
	local use = using
	if not use then
		return
	end
	local info = USES[use.kind]
	local time = now - use.at
	if not use.sent and time >= info.Sends then
		use.sent = true
		Audio.play(info.Sound)
		local from, direction = aim()
		if from then
			AbilityController.networker:fire("gadget", from + Vector3.yAxis * use.dip * bent, direction) -- (from where our eyes were)
		end
	end
	if time < info.Ends then
		return
	end
	local tool = heldTool
	if use.kind == "C4" and tool and tool:GetAttribute(Held.REFITS) then
		using = nil
		task.spawn(show, tool) -- its detonator comes up
	elseif use.kind == "Detonator" or time > REFUSED then -- still in hand
		if use.root then
			stoop(use.root, nil)
		end
		using = nil
		if use.kind == "C4" and tool then
			task.spawn(show, tool)
		end
	end
end

-- Called by AbilityService: someone put their drone down at `at`, or threw their C4.
function AbilityController.handled(_self, id: number, what: string, at: Vector3?)
	if ReplayLog.active then
		return
	elseif what == "C4" then
		CharacterPose.throw(Bodies.of(id), true)
	elseif at then
		CharacterPose.setDown(Bodies.of(id), at)
	end
end

-- Called by AbilityService: pilot this for `seconds`, or with nil stop. `ghost`: it is our own (Experience).
function AbilityController.pilot(_self, part: BasePart?, seconds: number, speed: number?, ghost: boolean?)
	if not part and seconds <= 0 then
		stopFlying()
		return
	end
	local character, _, root = living()
	if not character or not root then
		return
	end
	straighten()
	haunting = ghost == true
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
	if not craft or not state or haunting or os.clock() < nextJump then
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
	showAbilities(if piloting then `{if haunting then "EXPERIENCE" else "DRONE"} {math.ceil(left)}s` else nil)
	local now = os.clock()
	step(now)
	bend(dt)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if MouseController.free then
		letGo()
	end
	-- the bear trap in our hand: where it would go, until it is there
	local trap = kind == "BearTrap" and viewmodel ~= nil and root ~= nil and not piloting and not MouseController.free
	local down = using
	if trap and root and not (down and down.sent) then
		BearTrapController:holding(true, if down then down.spot else trapFrame(root), if down then math.clamp((now - down.at) / USES.BearTrap.Sends, 0, 1) else nil)
	else
		BearTrapController:holding(false)
	end
	if viewmodel then
		local lowered, moved = motion:step(dt, root, 0)
		local use = using
		ViewmodelController:handle(viewmodel, frameOf(kind, if use then now - use.at else nil), lowered * moved)
	end
	if after then
		if piloting or now - after.at >= GadgetPose.PressTime then
			clearAfter()
		else
			local lowered, moved = after.motion:step(dt, root, 0)
			ViewmodelController:handle(after.viewmodel, GadgetPose.detonator(now - after.at, true), lowered * moved)
		end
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
		mouse = Look.delta() * Sensitivity.look() * Sensitivity.PerPixel * (if haunting then Config.Experience.Look else Config.Drone.Look)
	end
	yaw -= mouse.X
	pitch = math.clamp(pitch - mouse.Y, -1.3, 1.3)
	part.LocalTransparencyModifier = 1 -- we're inside it, so it would fill the view
	for _, piece in part:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.LocalTransparencyModifier = 1
		end
	end
	if haunting then
		-- a ghost runs on by itself; it comes round, late, to where the mouse has turned, and our view with it
		local info = Config.Experience
		local ahead = math.atan2(-heading.X, -heading.Z)
		local off = (yaw - ahead + math.pi) % (2 * math.pi) - math.pi
		yaw = ahead + math.clamp(off, -1.5, 1.5) -- (never so far that it would turn the other way)
		local want = CFrame.fromOrientation(0, yaw, 0).LookVector
		heading, turning = DroneWalk.haunt(heading, turning, want, info, dt)
		DroneWalk.step(state, heading, walkSpeed, Config.Drone.Gravity, dt, GrenadeFlight.params())
		local real = part.Position - Vector3.yAxis * (info.Up - DroneWalk.HALF)
		if (real - state.position).Magnitude > 12 then
			state.position, state.fall = real, 0
		else
			state.position = state.position:Lerp(real, math.min(dt, 1))
		end
		camera.CFrame = CFrame.lookAlong(state.position + Vector3.yAxis * (info.Eyes - DroneWalk.HALF), heading) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, turning * 0.05)
		if os.clock() >= nextSteer then
			nextSteer = os.clock() + STEER_EVERY
			AbilityController.networker:fire("steer", heading, want)
		end
		GhostController:view(left)
		return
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
	BearTrapController.connect(function(...)
		self.networker:fire(...)
	end)
	PickUpController.connect(function(...)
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
	action(context, "GadgetCancel", { "Aim", Enum.KeyCode.ButtonL2 }).Pressed:Connect(letGo)
	local gadget = action(context, "Gadget", { "Fire", Enum.KeyCode.ButtonR2 })
	gadget.Released:Connect(letGo)
	gadget.Pressed:Connect(function()
		if piloting then
			AbilityController.networker:fire("blowDrone") -- the same button that sent it out sets it off (and calls our ghost back)
			return
		end
		press()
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
