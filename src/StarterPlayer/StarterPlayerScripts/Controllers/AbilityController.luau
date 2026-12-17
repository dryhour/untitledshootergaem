-- The player's side of abilities and gadgets (AbilityService decides everything): Q and E, the left button
-- with a gadget in hand, flying a drone (WASD, space and left control, the mouse to look) and being flashed.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GrenadeFlight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeFlight"))
local MouseController = require(script.Parent.MouseController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local InventoryHud = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("InventoryHud"))
local TowerAim = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("AbilityAim"))

local HELD = CFrame.new(0.45, -0.85, -2) * CFrame.Angles(math.rad(12), math.rad(3), math.rad(-3)) -- a gadget in hand, in camera space
local RIGHT_HAND = ViewmodelController.gripPose(Vector3.new(0.5, 0.05, 0.05), Vector3.new(0.35, -0.6, 0.8), Vector3.new(-0.2, 1, 0.5))
local LEFT_HAND = ViewmodelController.gripPose(Vector3.new(-0.5, 0.05, 0.05), Vector3.new(-0.35, -0.6, 0.8), Vector3.new(0.2, 1, 0.5))
local STEER_EVERY = 0.05
local LOOK_SPEED = 0.004 -- radians per pixel of mouse movement, flying

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local AbilityController = { networker = nil :: any }

local viewmodel: any = nil -- the gadget in our own hand
local heldTool: Tool? = nil

local craft: BasePart? = nil -- being flown
local yaw, pitch = 0, 0
local rose = 0 -- -1 to 1, from space and left control
local moving = Vector2.zero
local nextSteer = 0
local endsAt = 0
local eye = Vector3.zero -- where the view is: moved here at once, so flying answers the keys; the server catches up
local flySpeed = 30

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
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
end

local function watch(character: Model)
	putAway()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(putAway)
	character.ChildAdded:Connect(function(child)
		if humanoid.Health <= 0 or not child:IsA("Tool") or not CollectionService:HasTag(child, "Gadget") then
			return
		end
		putAway()
		heldTool = child
		local handle = child:WaitForChild("Handle", 5) :: BasePart?
		if handle and heldTool == child then
			viewmodel = ViewmodelController:buildItem(child, handle, 0.6, RIGHT_HAND, LEFT_HAND)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child == heldTool then
			putAway()
		end
	end)
end

local function stopFlying()
	if not craft then
		return
	end
	craft = nil
	camera.CameraType = Enum.CameraType.Custom
	local _, _, root = living()
	if root then
		root:SetAttribute("Busy", nil)
	end
end

-- Called by AbilityService: fly this for `seconds`, or with nil stop.
function AbilityController.pilot(_self, part: BasePart?, seconds: number, speed: number?)
	if not part then
		stopFlying()
		return
	end
	local character, _, root = living()
	if not character or not root then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid:UnequipTools()
	root:SetAttribute("Busy", true)
	craft = part
	endsAt = os.clock() + seconds
	flySpeed = speed or 30
	eye = part.Position + Vector3.yAxis * 0.6
	local x, y = part.CFrame:ToEulerAnglesYXZ()
	pitch, yaw = x, y
	camera.CameraType = Enum.CameraType.Scriptable
end

-- Called by AbilityService.
function AbilityController.flashed(_self, seconds: number)
	InventoryHud.flash(seconds)
end

-- Called by AbilityService for the tower abilities (Interface/Game/AbilityAim does them).
function AbilityController.warp(_self, ...)
	TowerAim:warp(...)
end

function AbilityController.dropcam(_self, ...)
	TowerAim:dropcam(...)
end

function AbilityController.scanned(_self, ...)
	TowerAim:scanned(...)
end

function AbilityController.scannedMe(_self, ...)
	TowerAim:scannedMe(...)
end

local function status(): string
	local parts = {}
	for _, key in { "Q", "E" } do
		local name = player:GetAttribute("Ability" .. key) :: string?
		local tower = TowerAim.label(key)
		if tower then
			table.insert(parts, tower)
		elseif name then
			local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
			table.insert(parts, `{key} {string.upper(spaced)} x{player:GetAttribute("Charges" .. key) or 0}`)
		end
	end
	local character = living()
	local shield = character and character:GetAttribute("Shield")
	if type(shield) == "number" and shield > 0 then
		table.insert(parts, `SHIELD {math.ceil(shield)}`)
	end
	return table.concat(parts, "  ")
end

local function update(dt: number)
	InventoryHud.status(if craft then `FLYING  {math.max(math.ceil(endsAt - os.clock()), 0)}s` else status())
	if viewmodel then
		ViewmodelController:pivotTo(viewmodel, camera.CFrame * HELD)
	end
	local part = craft
	if not part then
		return
	end
	if not part.Parent or not living() then
		stopFlying()
		return
	end
	local mouse = if MouseController.free then Vector2.zero else UserInputService:GetMouseDelta()
	yaw -= mouse.X * LOOK_SPEED
	pitch = math.clamp(pitch - mouse.Y * LOOK_SPEED, -1.3, 1.3)
	part.LocalTransparencyModifier = 1 -- we're inside it, so it would fill the view
	local facing = CFrame.fromOrientation(pitch, yaw, 0)
	-- every direction at once: along the view for W and S, across it for A and D, up and down for space and control
	local move = facing.LookVector * moving.Y + facing.RightVector * moving.X + Vector3.yAxis * rose
	if move.Magnitude > 1 then
		move = move.Unit
	end
	local step = move * flySpeed * dt
	if step.Magnitude > 1e-4 then
		local hit = workspace:Spherecast(eye, 0.8, step, GrenadeFlight.params())
		eye += if hit then step.Unit * math.max(hit.Distance - 0.05, 0) else step
	end
	-- the real craft is where the server has it; stay close to it
	local real = part.Position + Vector3.yAxis * 0.6
	if (real - eye).Magnitude > 4 then
		eye = real
	else
		eye = eye:Lerp(real, math.min(dt * 2, 1))
	end
	camera.CFrame = facing + eye
	if os.clock() >= nextSteer then
		nextSteer = os.clock() + STEER_EVERY
		AbilityController.networker:fire("steer", move, facing.LookVector)
	end
end

local function action(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = new
	end
	new.Parent = context
	return new
end

function AbilityController.init(self)
	self.networker = Networker.client.new("AbilityService", self)
	TowerAim.connect(function(...)
		self.networker:fire(...)
	end)
end

function AbilityController.start(_self)
	local context = Instance.new("InputContext")
	context.Name = "AbilityContext"
	-- Q and E take the ability out, like a gadget (Interface/Game/AbilityAim does the rest)
	for key, code in { Q = Enum.KeyCode.Q, E = Enum.KeyCode.E } do
		local input = action(context, if key == "Q" then "Cheap" else "Expensive", { code })
		input.Pressed:Connect(function()
			if not MouseController.free and not TowerAim.press(key) then
				use(key)
			end
		end)
		input.Released:Connect(function()
			TowerAim.release(key)
		end)
	end
	action(context, "Gadget", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }).Pressed:Connect(function()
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
	local up = action(context, "Rise", { Enum.KeyCode.Space })
	local down = action(context, "Sink", { Enum.KeyCode.LeftControl })
	for input, amount in { [up] = 1, [down] = -1 } do
		input.Pressed:Connect(function()
			rose = amount
		end)
		input.Released:Connect(function()
			if rose == amount then
				rose = 0
			end
		end)
	end
	context.Parent = script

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
