-- Moves bots' bodies with our own code instead of Roblox physics, so a body can later live where there is no physics
-- (the server's Camera, which no client is sent). The root is anchored and the limbs follow it on their joints.
--
-- BotService says how fast it wants to go along the ground (want) and when to jump; every frame each body here walks
-- that way, sliding along walls, walking up ledges and ramps up to STEP_UP, keeping to the floor down slopes and
-- steps up to STEP_DOWN, and falling with gravity off anything higher. The root's AssemblyLinearVelocity is kept to
-- what it really did, for whatever reads it (animations, aim, MotionService). Something that sets that velocity from
-- outside (an ability) is taken up: it is where the next frame starts from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterCollider = require(Shared.CharacterCollider)
local CharacterPose = require(Shared.CharacterPose)
local Config = require(Shared.MovementConfig)
local Simulation = require(Shared.MovementSimulation)

local ServerCover = require(script.Parent.ServerCover)

local STEP_UP = 1.5 -- studs of ledge walked straight up (curbs, ramps)
local STEP_DOWN = 2 -- studs of drop it stays on the floor over, walking down
local HEIGHT = 5.5 -- studs from the feet to the top of the head
local SKIN = 0.05 -- studs kept off walls
local FOOT = Config.ColliderRadius * 1.4 -- the square it stands on
local WIDTH = Config.ColliderRadius * 2
local EASE_OUT = 12 -- studs/second it is moved out of a wall its side has got into
local SIDES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }

type Body = {
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	params: RaycastParams,
	cover: number, -- the ServerCover.version its params are for
	want: Vector3, -- along the ground, studs/second
	jump: boolean,
	push: Vector3?, -- the way it keeps going through the air after a jump over something
	grounded: boolean,
	held: boolean, -- moved by someone else for now (a Rift trip)
	drop: number, -- how far crouching over the bomb has lowered it, studs (their other crouching doesn't)
	sent: Vector3, -- the velocity written last frame, to spot one set from outside
}

local bodies: { [Model]: Body } = {}

local BotMover = {}

local function standHeight(body: Body): number
	return body.root.Size.Y / 2 + body.humanoid.HipHeight - body.drop
end

-- Takes `character` over: from now on only this moves it.
function BotMover.attach(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = CharacterCollider.Group
	root.Anchored = true
	bodies[character] = {
		character = character,
		root = root,
		humanoid = humanoid,
		params = params,
		cover = -1,
		want = Vector3.zero,
		jump = false,
		grounded = false,
		held = false,
		drop = 0,
		sent = Vector3.zero,
	}
	character.Destroying:Connect(function()
		bodies[character] = nil
	end)
end

-- How fast it wants to go along the ground (studs/second); the up and down of it is ignored.
function BotMover.want(character: Model, velocity: Vector3)
	local body = bodies[character]
	if body then
		body.want = Vector3.new(velocity.X, 0, velocity.Z)
	end
end

-- Jumps, if it stands on something. With `push` (studs/second along the ground) it keeps going that way until it lands:
-- against a ledge its own speed is gone, and it would only go up and come down on the same spot.
function BotMover.jump(character: Model, push: Vector3?)
	local body = bodies[character]
	if body and body.grounded then
		body.jump = true
		body.push = push
	end
end

-- What is right in front of it going along `way` (a direction along the ground), and whether a jump gets it over that.
function BotMover.inWay(character: Model, way: Vector3): (Instance?, boolean)
	local body = bodies[character]
	if not body then
		return nil, false
	end
	local position = body.root.Position
	local feet = position.Y - standHeight(body)
	local function cast(from: number, reach: number): RaycastResult?
		local tall = HEIGHT - 0.4
		local size = Vector3.new(WIDTH, tall, WIDTH)
		return workspace:Blockcast(CFrame.new(position.X, feet + from + tall / 2, position.Z), size, way * reach, body.params)
	end
	local hit = cast(0.4, 1.5)
	return hit and hit.Instance, hit ~= nil and cast(Config.JumpHeight - 0.2, 2.5) == nil
end

-- Puts it down standing at `spot` on the floor.
function BotMover.place(character: Model, spot: Vector3)
	local body = bodies[character]
	if body then
		body.root.CFrame = CFrame.new(spot + Vector3.yAxis * standHeight(body)) * body.root.CFrame.Rotation
		body.push = nil
	end
end

-- Whether it stands on something (in place of Humanoid.FloorMaterial, which an anchored body never updates).
function BotMover.grounded(character: Model): boolean
	local body = bodies[character]
	return body ~= nil and body.grounded
end

-- While `on`, it is left where whoever moves it puts it, and doesn't fall.
function BotMover.hold(character: Model, on: boolean)
	local body = bodies[character]
	if body then
		body.held = on
		body.grounded = false
		body.sent = Vector3.zero
		body.root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- What `move` runs into, how far off that is and which way it faces.
-- A cast doesn't see anything its box is in already, and a wall it doesn't see is one it walks through. So the box
-- never turns with the way it goes (a corner of it would swing into the wall beside it), and rays from its middle
-- stop it at any wall it has got its side into some other way.
local function ahead(body: Body, position: Vector3, feet: number, move: Vector3): (number?, Vector3)
	local size = Vector3.new(WIDTH, HEIGHT - STEP_UP, WIDTH)
	local middle = feet + STEP_UP + size.Y / 2
	local distance: number?, normal = nil, Vector3.zero
	local hit = workspace:Blockcast(CFrame.new(position.X, middle, position.Z), size, move, body.params)
	if hit then
		distance, normal = hit.Distance, hit.Normal
	end
	local way = move.Unit
	for i = 1, 2 do
		local height = if i == 1 then feet + STEP_UP + 0.2 else middle
		local ray = workspace:Raycast(Vector3.new(position.X, height, position.Z), way * (move.Magnitude + WIDTH / 2), body.params)
		if ray and ray.Distance - WIDTH / 2 < (distance or math.huge) then
			distance, normal = ray.Distance - WIDTH / 2, ray.Normal
		end
	end
	return distance, normal
end

-- Moves `position` by `move` along the ground, sliding along whatever is in the way. Returns where it got to and
-- the part of `velocity` that wasn't into a wall.
local function slide(body: Body, position: Vector3, feet: number, move: Vector3, velocity: Vector3): (Vector3, Vector3)
	for _ = 1, 3 do
		if move.Magnitude < 1e-4 then
			break
		end
		local distance, facing = ahead(body, position, feet, move)
		if not distance then
			position += move
			break
		end
		-- SKIN is kept straight out from the wall, however much along it this goes
		local free = math.max(distance - SKIN / math.max(-facing:Dot(move.Unit), 0.05), 0)
		position += move.Unit * free
		local left = move - move.Unit * free
		local normal = Vector3.new(facing.X, 0, facing.Z)
		if normal.Magnitude < 1e-3 then
			break
		end
		normal = normal.Unit
		move = left - normal * left:Dot(normal)
		local into = velocity:Dot(normal)
		if into < 0 then
			velocity -= normal * into
		end
	end
	return position, velocity
end

-- Falling past the edge of something, being put somewhere or a wall going up can leave its side in a wall: which way
-- is out, and how far.
local function wayOut(body: Body, position: Vector3, feet: number): Vector3
	local from = Vector3.new(position.X, feet + STEP_UP + 0.2, position.Z)
	local out = Vector3.zero
	for _, side in SIDES do
		local hit = workspace:Raycast(from, side * WIDTH / 2, body.params)
		if hit and hit.Instance.Name ~= "Collider" then -- (not people: they may stand close)
			out -= side * (WIDTH / 2 + SKIN - hit.Distance)
		end
	end
	return out
end

local function step(body: Body, dt: number)
	local root, humanoid = body.root, body.humanoid
	if body.cover ~= ServerCover.version then -- broken cover: what is left of it is in the way, not the whole block
		body.cover = ServerCover.version
		local through = ServerCover.forBots()
		table.insert(through, body.character)
		body.params.FilterDescendantsInstances = through
	end
	if root:GetAttribute("Frozen") then -- before a deathmatch begins
		body.want, body.jump, body.push = Vector3.zero, false, nil
	end
	local position = root.Position
	local feet = position.Y - standHeight(body)
	-- down over the bomb and up again, its feet staying where they are: clients crouch it by how low its body is
	local low = if body.character:GetAttribute(CharacterPose.BombCrouchAttribute) then Config.CrouchDrop else 0
	body.drop += math.clamp(low - body.drop, -Config.CrouchRate * dt, Config.CrouchRate * dt)
	local stand = standHeight(body)
	position = Vector3.new(position.X, feet + stand, position.Z)

	-- a velocity set from outside since last frame is where this one starts
	local actual = root.AssemblyLinearVelocity
	local outside = (actual - body.sent).Magnitude > 0.01
	local vy = actual.Y
	local along = if outside then Vector3.new(actual.X, 0, actual.Z) else body.want
	if not body.grounded and not outside then
		along = body.push or Vector3.new(actual.X, 0, actual.Z):Lerp(body.want, math.min(dt * 2, 1)) -- a little steering in the air
	end

	local out = wayOut(body, position, feet)
	if out.Magnitude > 1e-3 then
		position = slide(body, position, feet, out.Unit * math.min(out.Magnitude, EASE_OUT * dt), Vector3.zero)
	end
	position, along = slide(body, position, feet, along * dt, along)

	if body.jump and body.grounded then
		vy = Simulation.jumpSpeed()
		body.grounded = false
	end
	body.jump = false

	-- the floor: anything from STEP_UP above the feet down to STEP_DOWN below them (only falling distance in the air)
	local reach = if body.grounded and vy <= 0 then STEP_DOWN else math.max(-vy * dt, 0)
	local probe = CFrame.new(position.X, feet + STEP_UP + 0.1, position.Z)
	local floor = if vy <= 0
		then workspace:Blockcast(probe, Vector3.new(FOOT, 0.1, FOOT), Vector3.new(0, -(STEP_UP + 0.1 + reach), 0), body.params)
		else nil
	if floor then
		position = Vector3.new(position.X, floor.Position.Y + stand, position.Z)
		vy = 0
		body.grounded = true
		body.push = nil
	else
		body.grounded = false
		vy -= (workspace.Gravity + Config.ExtraGravity) * dt
		local rise = vy * dt
		if rise > 0 then
			local head = CFrame.new(position.X, feet + HEIGHT - 0.1, position.Z)
			local ceiling = workspace:Blockcast(head, Vector3.new(FOOT, 0.1, FOOT), Vector3.new(0, rise, 0), body.params)
			if ceiling then
				rise = math.max(ceiling.Distance - SKIN, 0)
				vy = 0
			end
		end
		position += Vector3.new(0, rise, 0)
	end

	if position.Y < workspace.FallenPartsDestroyHeight then
		humanoid.Health = 0 -- fell out of the world
		return
	end
	local moved = position - root.Position
	if moved ~= Vector3.zero then
		root.CFrame += moved
	end
	local velocity = Vector3.new(along.X, vy, along.Z)
	root.AssemblyLinearVelocity = velocity
	body.sent = velocity
end

RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for character, body in bodies do
		if body.held or body.humanoid.Health <= 0 or not character:IsDescendantOf(workspace) then
			continue
		end
		step(body, dt)
	end
end)

return BotMover
