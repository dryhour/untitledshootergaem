-- The movement rules. Under server authority both the server and the owning client run step(),
-- so everything it remembers lives in attributes on the root part, where rollback can restore it.
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(script.Parent:WaitForChild("MovementConfig"))
local CharacterCollider = require(script.Parent:WaitForChild("CharacterCollider"))
local GunStats = require(script.Parent:WaitForChild("GunStats"))
local Held = require(script.Parent:WaitForChild("Held"))
local StimBoost = require(script.Parent:WaitForChild("StimBoost"))
local Ragdoll = require(script.Parent:WaitForChild("Utils"):WaitForChild("Ragdoll"))

local FEET_REACH = 0.4 -- studs the floor may be below the feet and still be jumped from

local Simulation = {}

Simulation.ContextName = "MovementContext" -- Jump, Walk, Crouch and Aim actions, under each Player

function Simulation.isServerAuthoritative(): boolean
	return workspace.AuthorityMode == Enum.AuthorityMode.Server
end

-- Roblox's own movement actions (and its on-screen jump button)
local function characterContext(player: Player): Instance?
	local contexts = player:FindFirstChild("InputContexts") -- where Roblox puts them under server authority
	if not contexts and RunService:IsClient() then
		local playerModule = StarterPlayer:FindFirstChild("PlayerModule")
		contexts = playerModule and playerModule:FindFirstChild("InputContexts")
	end
	return contexts and contexts:FindFirstChild("CharacterContext")
end
Simulation.characterContext = characterContext

-- Something that moves us in place of all this for a while (GrappleController): called every step with the character,
-- its humanoid, its root part and dt, it returns true while it does.
Simulation.driver = nil :: ((Model, Humanoid, BasePart, number) -> boolean)?

local function moveState(player: Player): Vector2
	local context = characterContext(player)
	local action = context and context:FindFirstChild("MoveAction")
	return if action then (action :: InputAction):GetState() else Vector2.zero
end
Simulation.moveState = moveState

local function held(player: Player, name: string): boolean
	local context = player:FindFirstChild(Simulation.ContextName)
	local action = context and context:FindFirstChild(name)
	return action ~= nil and (action :: InputAction):GetState() == true
end

-- Our own Jump action. Phones have no key for it, so the on-screen jump button counts too.
local function jumpHeld(player: Player): boolean
	local context = characterContext(player)
	local button = context and context:FindFirstChild("JumpAction")
	return held(player, "Jump") or (button ~= nil and (button :: InputAction):GetState() == true)
end

local function cameraCFrame(player: Player): CFrame
	if Simulation.isServerAuthoritative() then
		return player:GetCameraState().CFrame
	end
	return workspace.CurrentCamera.CFrame
end

local function applyFriction(v: Vector3, dt: number): Vector3
	local speed = v.Magnitude
	if speed < 0.05 then
		return Vector3.zero
	end
	local loss = math.max(speed, Config.StopSpeed) * Config.Friction * dt
	return v * (math.max(speed - loss, 0) / speed)
end

-- Push toward direction, only topping up what is missing from targetSpeed along it.
local function accelerate(v: Vector3, direction: Vector3, targetSpeed: number, amount: number): Vector3
	local missing = targetSpeed - v:Dot(direction)
	if missing <= 0 then
		return v
	end
	return v + direction * math.min(amount, missing)
end

-- Are the feet really on something? The humanoid still calls it floor when that is a few studs below us,
-- which would let a press in the air jump again.
local function feetDown(character: Model, humanoid: Humanoid, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = CharacterCollider.Group -- what the collider could stand on: not rubble or bodies
	local width = Config.ColliderRadius * 1.6
	local reach = root.Size.Y / 2 + humanoid.HipHeight + FEET_REACH - 0.1
	return workspace:Blockcast(CFrame.new(root.Position), Vector3.new(width, 0.2, width), Vector3.new(0, -reach, 0), params) ~= nil
end

-- Our own jump instead of the humanoid's: a press is remembered for a moment, so hitting it just before
-- landing hops again straight away.
-- How fast a jump leaves the floor: what it takes to reach JumpHeight against the gravity that holds us.
function Simulation.jumpSpeed(): number
	return math.sqrt(2 * (workspace.Gravity + Config.ExtraGravity) * Config.JumpHeight)
end

local function updateJump(player: Player, humanoid: Humanoid, root: BasePart, grounded: boolean)
	local down = jumpHeld(player) and not root:GetAttribute("Busy") and not root:GetAttribute("Frozen")
	if down and not root:GetAttribute("JumpHeld") then
		root:SetAttribute("JumpQueuedUntil", time() + Config.JumpBuffer)
	end
	root:SetAttribute("JumpHeld", down)
	-- Roblox's jump stays off: its state is only allowed for a moment when we start one
	humanoid.Jump = false
	humanoid.AutoJumpEnabled = false
	if time() >= ((root:GetAttribute("JumpStateUntil") or 0) :: number) then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end

	-- the cooldown starts on touching down, which can't be while a jump is only just leaving the floor
	local velocity = root.AssemblyLinearVelocity
	local leaving = time() < ((root:GetAttribute("JumpStateUntil") or 0) :: number)
	local landed = grounded and not leaving and feetDown(player.Character :: Model, humanoid, root)
	if not grounded then
		root:SetAttribute("Airborne", true)
	elseif landed and root:GetAttribute("Airborne") then
		root:SetAttribute("Airborne", false)
		root:SetAttribute("JumpReadyAt", time() + Config.JumpCooldown)
	end

	if not landed or time() >= ((root:GetAttribute("JumpQueuedUntil") or 0) :: number) then
		return
	end
	if time() < ((root:GetAttribute("JumpReadyAt") or 0) :: number) then
		return
	end
	root:SetAttribute("JumpQueuedUntil", 0)
	root:SetAttribute("Airborne", true) -- from the first step, so even a jump cut short has its cooldown
	root:SetAttribute("JumpStateUntil", time() + 0.1)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, Simulation.jumpSpeed(), velocity.Z)
end

-- Is there room above our head to stand back up?
local function canStand(character: Model, drop: number): boolean
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	return workspace:Raycast(head.Position, Vector3.yAxis * (drop + head.Size.Y / 2), params) == nil
end

-- `upright`: stand, whatever is pressed (flying, where the crouch key goes down)
local function updateCrouch(player: Player, humanoid: Humanoid, root: BasePart, dt: number, upright: boolean?): boolean
	local drop = root:GetAttribute("Drop") or 0
	local keep = root:GetAttribute("KeepCrouch") -- looking out of a Dropcam or drone: the body stays as it was
	local pressed = if upright then false elseif keep ~= nil then keep == true else held(player, "Crouch")
	local crouching = pressed or (drop > 0 and not canStand(player.Character :: Model, drop))
	local goal = if crouching then Config.CrouchDrop else 0
	local step = math.clamp(goal - drop, -Config.CrouchRate * dt, Config.CrouchRate * dt)
	if step ~= 0 then
		root:SetAttribute("Drop", drop + step)
		if humanoid.RigType == Enum.HumanoidRigType.R15 then
			humanoid.HipHeight -= step -- lowers the body, so the hitbox and camera come down too
		end
	end
	root:SetAttribute("Crouching", crouching)
	return crouching
end

-- The knife out, or nothing in hand: quicker on the ground, but slower at bunny hopping.
local function lightHanded(player: Player): boolean
	local tool = Held.get(player)
	return not tool or tool:HasTag("Knife")
end

-- Also returns whether crouching or aiming is what limits it.
local function maxSpeed(player: Player, root: BasePart, crouching: boolean): (number, boolean)
	local slowed = crouching
	local sneaking = held(player, "Walk")
	local speed = if crouching then Config.CrouchSpeed elseif sneaking then Config.WalkSpeed else Config.RunSpeed
	if not crouching and not sneaking and lightHanded(player) then
		speed = Config.EmptyHandsSpeed
	end

	if held(player, "Aim") then
		local tool = Held.get(player)
		local gun = tool and GunStats.of(tool)
		if gun and not tool:GetAttribute("Reloading") then
			-- sneaking slows aimed walking by as much as it slows running, so it stays silent
			local aimed = gun.AimWalkSpeed * (if sneaking then Config.WalkSpeed / Config.RunSpeed else 1)
			slowed = slowed or aimed < speed
			speed = math.min(speed, aimed)
		end
	end

	local now = time() -- in step on server and client, and rewinds with a rollback
	if workspace:GetServerTimeNow() < ((root:GetAttribute("SlowUntil") or 0) :: number) then
		speed *= (root:GetAttribute("SlowScale") or 1) :: number -- mud, shocks (AbilityService)
	end
	if now < (root:GetAttribute("HitUntil") or 0) then
		speed *= Config.HitSlow
	end
	speed *= StimBoost.speed(root)
	return speed, slowed
end

-- Flying (FlyService sets Flying on the root): where the camera looks, up with jump and down with crouch, slower with
-- the walk key. Walls and floors still stop us, but not the invisible barriers over the roofs.
local function fly(player: Player, humanoid: Humanoid, root: BasePart, grounded: boolean, dt: number)
	updateCrouch(player, humanoid, root, dt, true)
	local camera = cameraCFrame(player)
	local wish = Vector3.zero
	-- not while busy, held still, or looking out of a Dropcam or drone
	if not root:GetAttribute("Busy") and not root:GetAttribute("Frozen") and root:GetAttribute("KeepCrouch") == nil then
		local input = moveState(player)
		local lift = (if jumpHeld(player) then 1 else 0) - (if held(player, "Crouch") then 1 else 0)
		wish = camera:VectorToWorldSpace(Vector3.new(input.X, 0, -input.Y)) + Vector3.yAxis * lift
		if wish.Magnitude > 1 then
			wish = wish.Unit
		end
	end
	if grounded and wish.Y > 0.1 then -- off the floor, which the humanoid would hold us to
		root:SetAttribute("JumpStateUntil", time() + 0.1)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	local goal = wish * (if held(player, "Walk") then Config.FlySlowSpeed else Config.FlySpeed)
	local velocity = root.AssemblyLinearVelocity:Lerp(goal, 1 - math.exp(-Config.FlyResponse * dt))
	root.AssemblyLinearVelocity = velocity + Vector3.yAxis * workspace.Gravity * dt -- (weightless)

	-- what ordinary movement goes on from
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local _, yaw = camera:ToOrientation()
	root:SetAttribute("Velocity", flat)
	root:SetAttribute("LastYaw", yaw)
	root:SetAttribute("Airborne", true)
	root:SetAttribute("JumpHeld", jumpHeld(player)) -- a press now goes up, and is no jump
	root:SetAttribute("JumpQueuedUntil", 0)
	root:SetAttribute("Flew", true)
	humanoid.Jump = false
	humanoid.WalkSpeed = flat.Magnitude
	humanoid:Move(if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero, false)
end

function Simulation.step(player: Player, dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	if humanoid.Health <= 0 or humanoid.Sit or Ragdoll.isRagdolled(character :: Model) then
		root:SetAttribute("Velocity", Vector3.zero)
		return
	end

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if humanoid.Health < (root:GetAttribute("LastHealth") or humanoid.Health) then
		root:SetAttribute("HitUntil", time() + Config.HitSlowTime)
	end
	root:SetAttribute("LastHealth", humanoid.Health)

	local driver = Simulation.driver
	if driver and driver(character :: Model, humanoid, root, dt) then
		local _, facing = cameraCFrame(player):ToOrientation()
		root:SetAttribute("LastYaw", facing)
		root:SetAttribute("JumpHeld", jumpHeld(player)) -- a press now is the driver's, not a jump
		humanoid.Jump = false
		return
	end

	-- through the barriers over the roofs, until back on the ground (FallService ends SoftLanding)
	CharacterCollider.passBarriers(character :: Model, (root:GetAttribute("Flying") or root:GetAttribute("SoftLanding")) == true)
	if root:GetAttribute("Flying") then
		fly(player, humanoid, root, grounded, dt)
		return
	elseif root:GetAttribute("Flew") then -- just stopped: straight down from here, not on upward
		root:SetAttribute("Flew", nil)
		local last = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(last.X, math.min(last.Y, 0), last.Z)
	end

	updateJump(player, humanoid, root, grounded)
	-- A jump counts as in the air until the feet are down again, and so does waiting out the cooldown
	-- with the next jump already pressed, so hopping on doesn't lose speed to the ground
	local hopping = time() < ((root:GetAttribute("JumpQueuedUntil") or 0) :: number)
	local inAir = not grounded or root:GetAttribute("Airborne") == true or hopping
	local crouching = updateCrouch(player, humanoid, root, dt)

	-- where the player wants to go, turned to face the way the camera does
	-- X right, Y forward; BombController keeps us still while planting or defusing, DeathmatchService before the start
	local input = if root:GetAttribute("Busy") or root:GetAttribute("Frozen") then Vector2.zero else moveState(player)
	local _, yaw = cameraCFrame(player):ToOrientation()
	local wish = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(Vector3.new(input.X, 0, -input.Y))
	if wish.Magnitude > 1 then
		wish = wish.Unit
	end

	local velocity: Vector3 = root:GetAttribute("Velocity") or Vector3.zero
	local pushing = wish.Magnitude >= 0.05

	-- In the air, any direction key pushes you that way (W, A, S, D and the diagonals alike); turning the camera
	-- toward it is what builds speed, as in Source. AirFollow can also turn momentum with the camera on its own.
	local turned = yaw - ((root:GetAttribute("LastYaw") or yaw) :: number)
	root:SetAttribute("LastYaw", yaw)
	if inAir and Config.AirFollow > 0 then
		velocity = CFrame.Angles(0, turned * Config.AirFollow, 0):VectorToWorldSpace(velocity)
	end
	if not inAir then
		velocity = applyFriction(velocity, dt)
		if pushing then
			local limit, slowed = maxSpeed(player, root, crouching)
			local target = limit * wish.Magnitude
			-- friction is as strong as at StopSpeed below it, so this push doesn't weaken there either
			local push = if slowed
				then Config.SlowAccelerate * math.max(target, Config.StopSpeed)
				else Config.Accelerate * target
			velocity = accelerate(velocity, wish.Unit, target, push * dt)
		end
	else
		-- air strafing: push toward the held direction, whichever it is, up to AirCap that way
		local limit = Config.MaxAirSpeed
		if lightHanded(player) then
			-- eased down to, for who was going faster with a gun a moment ago
			limit = math.clamp(velocity.Magnitude - Config.AirBrake * dt, Config.KnifeAirSpeed, limit)
		end
		if time() < ((root:GetAttribute("CarryUntil") or 0) :: number) then
			limit = math.max(limit, velocity.Magnitude - Config.CarryBrake * dt) -- flung by a Grapple
		end
		if pushing then
			velocity = accelerate(velocity, wish.Unit, Config.AirCap, Config.AirAcceleration * dt)
		end
		if velocity.Magnitude > limit then
			velocity = velocity.Unit * limit
		end
	end
	root:SetAttribute("Velocity", velocity)

	-- weight: pulled down harder than the world's gravity does, more still on the way down
	if not grounded then
		local rising = root.AssemblyLinearVelocity.Y
		local pull = Config.ExtraGravity + (if rising < 0 then (Config.FallWeight - 1) * (workspace.Gravity + Config.ExtraGravity) else 0)
		root.AssemblyLinearVelocity -= Vector3.yAxis * pull * dt
	end

	local speed = velocity.Magnitude
	humanoid.WalkSpeed = speed
	humanoid:Move(if speed > 0.05 then velocity.Unit else Vector3.zero, false)
end

-- Run step() on the fixed simulation, after Roblox's own control script (priority 2000).
function Simulation.bind(callback: (number) -> ())
	RunService:BindToSimulation(callback, Enum.StepFrequency.Hz60, 2100)
end

return Simulation
