-- Firing the Grapple and being pulled by it. AbilityAim hands over the key (launch, cancel); here is what happens to us:
-- the hook flies out, takes hold, and we are pulled to it (as Simulation.driver, in place of ordinary movement) until
-- we are there, let go (the key again, or jump), or something ends it. Holding left or right on the way swings us round
-- the hook instead, like a weight on a string; letting go of the rope then flings us on. What it looks like is GrappleLooksController's
-- and the arm in front of the camera GrappleArmController's; the server checks it (GrappleAbility).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Grapple
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local Rules = require(Shared:WaitForChild("GrappleRules"))
local Simulation = require(Shared:WaitForChild("MovementSimulation"))

local GrappleArmController = require(script.Parent:WaitForChild("GrappleArmController"))
local GrappleLooksController = require(script.Parent:WaitForChild("GrappleLooksController"))
local GrappleWhipController = require(script.Parent:WaitForChild("GrappleWhipController"))
local GrenadeController = require(script.Parent:WaitForChild("GrenadeController"))

local CHECK_EVERY = 0.15 -- seconds between looking whether it still holds
local STUCK = 0.4 -- seconds of getting no nearer
local CUT = 0.35 -- seconds of something standing between us and the hook
local SWING_EASE = 0.18 -- seconds from being pulled to swinging, and back
local CLEAR = 5 -- studs under our middle that have to be free for our weight to hang on the rope

type Rope = {
	serial: number,
	key: string,
	send: (...any) -> (),
	shot: Rules.Shot,
	character: Model,
	started: number, -- os.clock(), as the rest
	lands: number, -- when the hook gets there
	pulling: number?, -- since when
	goal: Vector3?,
	nearest: number, -- to the goal, so far
	gained: number, -- when we last got nearer
	cutSince: number?,
	swing: number, -- 0 pulled straight in, 1 swinging
	swung: boolean, -- at all, on this rope
	side: Vector3, -- which way right is, round the hook
	nextCheck: number,
}

local player = Players.LocalPlayer

local GrappleController = {}

local rope: Rope? = nil
local missed: string?, missedAt = nil, 0 -- why the last one didn't take hold, for the HUD
local serial = 0
local context: InputContext

local function living(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return character, humanoid, root
end

-- What the HUD says about it, if anything.
function GrappleController.status(_self): string?
	if rope and rope.pulling then
		return "MOVE LEFT OR RIGHT TO SWING, JUMP TO LET GO"
	elseif missed and os.clock() - missedAt < 1.2 then
		return missed
	end
	return nil
end

-- The end of it, however that came: `velocity` is what we go on with, if we were being pulled.
local function finish(velocity: Vector3?)
	local was = rope
	if not was then
		return
	end
	rope = nil
	context.Enabled = false
	was.send("cast", was.key, "release", was.serial)
	GrappleLooksController:release(player.UserId)
	GrappleArmController:release()
	GrappleWhipController:stop()
	local _, _, root = living()
	if was.pulling and root then
		local v = velocity or root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = v
		root:SetAttribute("Velocity", Vector3.new(v.X, 0, v.Z)) -- ordinary movement goes on from here
		root:SetAttribute("Airborne", true)
		root:SetAttribute("CarryUntil", time() + Config.Tail)
	end
end

-- Lets go before getting there. Returns whether there was anything to let go of.
function GrappleController.cancel(_self): boolean
	if not rope then
		return false
	end
	local _, _, root = living()
	if root and rope.pulling then
		local v = root.AssemblyLinearVelocity
		finish(Vector3.new(v.X, math.clamp(v.Y, -30, Config.HopMost), v.Z))
	else
		finish()
	end
	return true
end

-- Fires it from `origin` along `direction`. It leaves the hand at once; the server is told and may call it back.
function GrappleController.launch(_self, key: string, origin: Vector3, direction: Vector3, send: (...any) -> ())
	local character, _, root = living()
	if not character or not root or rope or root:GetAttribute("Busy") then
		return
	end
	serial += 1
	local shot = Rules.trace(origin, direction, character)
	local start = os.clock()
	rope = {
		serial = serial,
		key = key,
		send = send,
		shot = shot,
		character = character,
		started = start,
		lands = start + Rules.flight(shot),
		pulling = nil,
		goal = nil,
		nearest = math.huge,
		gained = start,
		cutSince = nil,
		swing = 0,
		swung = false,
		side = Vector3.zero,
		nextCheck = 0,
	}
	context.Enabled = true
	send("cast", key, "use", origin, direction, serial)
	GrappleArmController:launch(shot.at)
	GrappleLooksController:launch(player.UserId, shot)
end

-- It has hold: up off the floor if it is above us, and away.
local function takeHold(current: Rope, humanoid: Humanoid, root: BasePart)
	local now = os.clock()
	local goal = Rules.goal(current.shot.at, current.shot.normal :: Vector3)
	current.pulling, current.goal, current.gained = now, goal, now
	current.nearest = (goal - root.Position).Magnitude
	if humanoid.FloorMaterial ~= Enum.Material.Air and goal.Y > root.Position.Y + 1 then
		root:SetAttribute("JumpStateUntil", time() + 0.1) -- (MovementSimulation takes the state away again)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	GrenadeController:rumble(0.35) -- the rope snapping tight
	GrappleWhipController:snap(goal - root.Position)
	GrappleArmController:snap()
end

-- Whether something ended it on the way.
local function interrupted(current: Rope, root: BasePart, left: number): boolean
	local now = os.clock()
	if left < current.nearest - 0.5 then
		current.nearest, current.gained = left, now
	elseif now - current.gained > STUCK then
		return true -- against something
	end
	if now - (current.pulling :: number) > Rules.longest((current.shot.at - current.shot.from).Magnitude) then
		return true
	end
	if now < current.nextCheck then
		return false
	end
	current.nextCheck = now + CHECK_EVERY
	local at, normal = current.shot.at, current.shot.normal :: Vector3
	if not Rules.stillHolds(at, normal) then
		return true -- what it held on to is gone
	end
	local across = at + normal * 0.5 - root.Position
	if workspace:Raycast(root.Position, across, GrenadeFlight.params()) then
		current.cutSince = current.cutSince or now
		return now - (current.cutSince :: number) > CUT
	end
	current.cutSince = nil
	return false
end

-- What the rope makes of our `velocity` while we swing: `out` is the way to the hook, `left` studs off.
local function swung(current: Rope, root: BasePart, velocity: Vector3, out: Vector3, left: number, pull: number, steer: number, dt: number): Vector3
	-- right is the camera's, along the circle round the hook; looking along that circle, it stays what it was
	local right = workspace.CurrentCamera.CFrame.RightVector
	local side = right - out * right:Dot(out)
	if side.Magnitude < 0.35 and current.side.Magnitude > 0 then
		side = current.side - out * current.side:Dot(out)
	end
	if side.Magnitude > 0.01 then
		current.side = side.Unit
	end

	local inward = velocity:Dot(out)
	local around = velocity - out * inward
	if steer ~= 0 then
		local most = math.min(Config.SwingSpeed, 10 + left * 3) -- (not spinning round it, close up)
		local missing = most - around:Dot(current.side * math.sign(steer))
		if missing > 0 then
			around += current.side * math.sign(steer) * math.min(Config.SwingPush * math.abs(steer) * dt, missing)
		end
		if workspace:Raycast(root.Position, -Vector3.yAxis * CLEAR, GrenadeFlight.params()) then
			around += Vector3.yAxis * math.max(-around.Y, 0) -- skimming the floor, not dragged over it
		else
			local weight = -Vector3.yAxis * workspace.Gravity * Config.SwingWeight
			around += (weight - out * weight:Dot(out)) * dt
		end
	else
		around *= math.exp(-Config.SwingFade * dt)
	end
	inward += (pull + (Config.Reel - pull) * current.swing - inward) * (1 - math.exp(-Config.Response * dt))
	inward += around:Dot(around) / math.max(left, 4) * dt -- what keeps us on the circle
	local now = out * inward + around
	return if now.Magnitude > Config.Pull * 1.15 then now.Unit * Config.Pull * 1.15 else now -- (what the server lets us do)
end

-- MovementSimulation asks this every step; true while it is the rope that moves us.
local function drive(character: Model, humanoid: Humanoid, root: BasePart, dt: number): boolean
	local current = rope
	local since = current and current.pulling
	if not current or not since or current.character ~= character then
		return false
	end
	if root:GetAttribute("Busy") or character:GetAttribute("Rifting") or character:GetAttribute("Phased") then
		finish()
		return false
	end
	local way = (current.goal :: Vector3) - root.Position
	local left = way.Magnitude
	local velocity = root.AssemblyLinearVelocity
	local steer = Simulation.moveState(player).X
	if math.abs(steer) < 0.2 then
		steer = 0
	end
	current.swing = math.clamp(current.swing + (if steer ~= 0 then dt else -dt) / SWING_EASE, 0, 1)
	if steer ~= 0 then
		current.swung = true
		current.nearest, current.gained = left, os.clock() -- getting no nearer is what it is for
	end
	local passed = steer == 0 and left < 8 and os.clock() - since > 0.2 and velocity:Dot(way) < 0
	if left <= Config.Arrive or passed then
		-- there: what speed went into the wall is gone (it would hold us against it), and a little hop leaves time to do something
		local normal = current.shot.normal :: Vector3
		local kept = velocity - normal * math.min(velocity:Dot(normal), 0)
		local hop = if normal.Y > 0.6 then 0 else Config.Hop
		finish(Vector3.new(kept.X, 0, kept.Z) * 0.35 + Vector3.yAxis * hop)
		return false
	end
	if interrupted(current, root, left) then
		finish()
		return false
	end
	-- it takes up speed smoothly, holds it however far it is, and eases off over the last few studs
	local ramp = math.min((os.clock() - since) / Config.PullEase, 1)
	ramp = ramp * ramp * (3 - 2 * ramp)
	local speed = math.min(8 + (Config.Pull - 8) * ramp, Config.ArriveSpeed + left * 6)
	if current.swung then
		velocity = swung(current, root, velocity, way.Unit, left, speed, steer, dt)
	else
		velocity = velocity:Lerp(way.Unit * speed, 1 - math.exp(-Config.Response * dt))
	end
	root.AssemblyLinearVelocity = velocity + Vector3.yAxis * workspace.Gravity * dt -- (the rope takes our weight)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	root:SetAttribute("Velocity", flat)
	root:SetAttribute("Airborne", true)
	humanoid.WalkSpeed = flat.Magnitude
	humanoid:Move(if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero, false)
	return true
end

local function update()
	local current = rope
	if not current then
		return
	end
	local character, humanoid, root = living()
	if not character or not humanoid or not root or character ~= current.character then
		finish() -- dead, or in a new body
		return
	end
	if current.pulling or os.clock() < current.lands then
		return
	end
	if current.shot.holds then
		takeHold(current, humanoid, root)
	else
		missed, missedAt = current.shot.why, os.clock()
		finish() -- missed, or nothing it can hold: it comes back
	end
end

function GrappleController.init(_self)
	Simulation.driver = drive
	local fx = AbilityFx :: any
	-- The server's word on a shot. Ours is already under way: only a different answer matters.
	fx.grapple = function(id: number, number_: number, shot: Rules.Shot)
		if id ~= player.UserId then
			GrappleLooksController:launch(id, shot)
		elseif rope and rope.serial == number_ and rope.shot.holds and not shot.holds then
			finish()
		end
	end
	fx.grappleOff = function(id: number, number_: number)
		if id ~= player.UserId then
			GrappleLooksController:release(id)
		elseif rope and rope.serial == number_ then
			finish()
		end
	end
end

function GrappleController.start(self)
	context = Instance.new("InputContext")
	context.Name = "GrappleOut"
	context.Enabled = false
	local letGo = Instance.new("InputAction")
	letGo.Name = "LetGo"
	for _, code in { "Jump", Enum.KeyCode.ButtonA } :: { any } do
		Keybinds.binding(code, letGo)
	end
	letGo.Parent = context
	letGo.Pressed:Connect(function()
		if rope and rope.pulling then
			self:cancel()
		end
	end)
	context.Parent = script
	RunService:BindToRenderStep("Grapple", Enum.RenderPriority.Input.Value, update) -- before movement (MovementController)
end

return GrappleController
