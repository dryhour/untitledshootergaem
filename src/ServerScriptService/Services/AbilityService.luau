-- The agents' abilities (Q and E) and gadgets (slot 4), except the grenade and smoke, which are
-- GrenadeService's. Everything happens here; what it makes are parts in Workspace.Abilities, so everyone
-- sees them. AbilityController asks, flies drones and shows the flash. Tuning is in Shared/AbilityConfig.
-- The agent abilities (Voltage Rift, Shock, Flame Armor, Water Wall, Stim Pistol (Soothe), Fire Crackers, Dropcam, Mud
-- Puddle, Scan) are in Modules/AgentAbilities: bought once a round, then used again and again after a cooldown.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Held = require(Shared.Held)
local AbilityAim = require(Shared.AbilityAim)
local Config = require(Shared.AbilityConfig)
local FLAGS = require(Shared.FLAGS)
local GrenadeConfig = require(Shared.GrenadeConfig)
local GrenadeFlight = require(Shared.GrenadeFlight)
local CoverBreak = require(Shared.CoverBreak)
local Bodies = require(Shared.Bodies)
local DroneWalk = require(Shared.DroneWalk)
local GadgetLooks = require(Shared.GadgetLooks)
local Networker = require(ReplicatedStorage.Packages.Networker)

local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)
local AgentAbilities = require(script.Parent.Parent.Modules.AgentAbilities)
local BearTrap = require(script.Parent.Parent.Modules.BearTrap)
local GraverobberAbility = require(script.Parent.Parent.Modules.GraverobberAbility)
local ReaperAbility = require(script.Parent.Parent.Modules.ReaperAbility)
local CoffinWall = require(script.Parent.Parent.Modules.CoffinWall)
local GhostAbility = require(script.Parent.Parent.Modules.GhostAbility)
local PickUps = require(script.Parent.Parent.Modules.PickUps)
local GunConfig = require(Shared.GunConfig)

local MAX_ORIGIN_DISTANCE = 8

type Device = { part: BasePart, owner: Player, health: number, gone: ((shooter: any) -> ())?, sees: boolean, mine: boolean, range: number?, bullets: boolean?, last: any, hurts: boolean? }
type Pilot = {
	part: BasePart,
	move: Vector3, -- flat, the way the pilot wants it to walk
	facing: Vector3, -- flat, the way it looks
	state: DroneWalk.State,
	speed: number,
	ends: number,
	nextJump: number,
	finished: () -> (),
	turning: number?, -- a ghost (haunt): how fast it is coming round, radians a second. `move` is where it heads
	up: number?, -- and how far up it looks, -1 to 1
}

local TUMBLE = math.pi * 1.5 -- radians a second a tossed charge turns over at

local rng = Random.new()
local folder: Folder
local round = 0 -- anything still running from an earlier one stops
local devices: { [BasePart]: Device } = {}
local unsent: Camera -- see bulletTarget
local pilots: { [Player]: Pilot } = {}
local charges: { [Tool]: BasePart } = {} -- C4 that has been thrown, waiting to be set off
local chargeOwners: { [Tool]: Player } = {} -- whose each of them is
local walls: { BasePart } = {}
local owned: { [Player]: { [string]: boolean } } = {} -- agent abilities paid for this round, by key
local revealed: { [Player]: number } = {} -- os.clock() until when the other team sees them

local AbilityService = {}

local function living(player: Player): (Model?, Humanoid?, BasePart?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root or not head then
		return nil
	end
	return character, humanoid, root, head
end

local function part(props: { [string]: any }): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	for key, value in props do
		(new :: any)[key] = value
	end
	if not new.Parent then
		new.Parent = folder
	end
	return new
end

local function sound(at: BasePart, name: string, volume: number?)
	Audio.play("Ability", at, { Sound = name, Volume = volume })
end

local function burst(position: Vector3, color: Color3, radius: number)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * radius * 2, Position = position, Color = color, Transparency = 0.6 })
	task.delay(0.15, ball.Destroy, ball)
end

local function slow(victim: Player, scale: number, seconds: number)
	local _, _, root = living(victim)
	if root then
		root:SetAttribute("SlowScale", scale)
		root:SetAttribute("SlowUntil", workspace:GetServerTimeNow() + seconds)
	end
end

local function sees(from: Vector3, to: Vector3): boolean
	return CoverBreak.raycast(from, to - from, GrenadeFlight.params()) == nil
end

-- Runs `step` every `every` seconds, `times` times, unless the round ends.
local function pulse(times: number, every: number, step: () -> ())
	local this = round
	for _ = 1, times do
		if round ~= this then
			return
		end
		step()
		task.wait(every)
	end
end

---------------------------------------------------------------------
-- Things that can be shot, and flown
---------------------------------------------------------------------
local function device(owner: Player, at: CFrame, size: Vector3, color: Color3, health: number, gone: ((shooter: any) -> ())?): BasePart
	local new = part({ Size = size, CFrame = at, Color = color, Material = Enum.Material.Metal, CanQuery = true })
	CollectionService:AddTag(new, "Device")
	devices[new] = { part = new, owner = owner, health = health, gone = gone, sees = true, mine = false }
	new.Destroying:Once(function()
		devices[new] = nil
	end)
	return new
end

-- Something unseen that enemies' bullets hit (the Airstrike's jet): gone after `bullets` of them, whatever they are.
-- What is in a Camera here isn't sent to clients, so it can move every frame for nothing; they make their own.
local function bulletTarget(owner: Player, at: CFrame, size: Vector3, bullets: number, gone: () -> ()): BasePart
	local new = part({ Size = size, CFrame = at, Transparency = 1, Material = Enum.Material.Metal, CanQuery = true, Parent = unsent })
	local mine = owner:GetAttribute("FreeAbilities") == true -- (alone in a test, there is nobody else to shoot it)
	devices[new] = { part = new, owner = owner, health = bullets, gone = gone, sees = false, mine = mine, bullets = true }
	new.Destroying:Once(function()
		devices[new] = nil
	end)
	return new
end

-- Called by GunService for everything a bullet hits. `shot` is the same for all the pellets of one shot. Returns whether
-- it counted against something that takes a number of bullets.
function AbilityService.shot(_self, hit: Instance, damage: number, shooter: Player, shot: any): boolean?
	-- a C4 that is shot goes off where it lies, and the one who threw it gets the kill
	for tool, charge in charges do
		if charge == hit and charge.Parent then
			local owner = chargeOwners[tool] or shooter
			if TeamService:areTeammates(shooter, owner) and shooter ~= owner then
				return -- not a teammate's
			end
			if GrenadeService:isLocked(owner) then
				return -- placed in the buy phase: it doesn't go off in it
			end
			charges[tool] = nil
			chargeOwners[tool] = nil
			GrenadeService:explodeAt(charge.Position, owner, Config.C4.Damage, "C4")
			charge:Destroy()
			tool:Destroy()
			return
		end
	end
	local found = devices[hit :: BasePart]
	if not found then
		return
	end
	-- for the other side to shoot; an armor orb for its owner too
	if if shooter == found.owner then not found.mine else TeamService:areTeammates(shooter, found.owner) then
		return
	end
	if found.hurts then
		-- someone's ghost: they feel it in their own body
		local character, humanoid, root = living(found.owner)
		local gun = Held.get(shooter)
		local config: any = gun and (GunConfig :: any)[gun:GetAttribute("GunType") :: any]
		if character and humanoid and root then
			AgentAbilities.hurt({ character = character, humanoid = humanoid, root = root, player = found.owner }, damage, found.part.Position, shooter, if config then config.DisplayName else "GHOST")
		end
		return true
	end
	if found.bullets then
		if shot ~= nil and found.last == shot then
			return -- another pellet of the same shot
		end
		found.last = shot
		damage = 1
	end
	found.health -= damage
	if found.health <= 0 then
		devices[found.part] = nil
		if found.gone then
			found.gone(shooter)
		end
		found.part:Destroy()
	end
	return found.bullets
end

-- The drone going off: a small blast (at most Blast damage, none past BlastReach) that blows out the cover
-- round it, like a grenade's.
local function droneBlast(player: Player, position: Vector3)
	local info = Config.Drone
	GrenadeService:damage(position, player, info.Blast / GrenadeConfig.Damage, "DRONE", info.BlastReach)
	GrenadeService:breakAt(position, player)
	local flash = part({ Shape = Enum.PartType.Ball, Size = Vector3.one, Position = position, Color = Color3.fromRGB(255, 210, 140) })
	TweenService:Create(flash, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * info.BlastReach * 0.7,
		Transparency = 1,
		Color = Color3.fromRGB(255, 120, 40),
	}):Play()
	task.delay(0.3, flash.Destroy, flash)
	local holder = part({ Size = Vector3.one * 0.2, Position = position, Transparency = 1 })
	local puff = Instance.new("ParticleEmitter")
	puff.Color = ColorSequence.new(Color3.fromRGB(90, 88, 85))
	puff.LightEmission = 0
	puff.Rate = 0
	puff.Speed = NumberRange.new(4, 9)
	puff.SpreadAngle = Vector2.new(180, 180)
	puff.Drag = 3
	puff.Lifetime = NumberRange.new(0.4, 0.9)
	puff.Size = NumberSequence.new(1, 2.6)
	puff.Transparency = NumberSequence.new(0.3, 1)
	puff.Parent = holder
	puff:Emit(16)
	sound(holder, "Explosion", 0.6)
	task.delay(2, holder.Destroy, holder)
end

-- Stops their piloting; with `blow`, the drone goes off where it is.
local function stopPilot(self: any, player: Player, blow: boolean?)
	local pilot = pilots[player]
	if not pilot then
		return
	end
	pilots[player] = nil
	player.ReplicationFocus = nil
	player:SetAttribute("DroneJump", nil)
	self.networker:fire(player, "pilot", nil, 0)
	if blow and pilot.part.Parent then
		droneBlast(player, pilot.part.Position)
	end
	pilot.finished()
end

-- The pilot walks `craft` (Shared/DroneWalk) for `seconds`. It carries their UserId, so their client finds it
-- even if the remote's reference to it arrives before the part has streamed in.
local function fly(self: any, player: Player, craft: BasePart, facing: Vector3, seconds: number)
	local info = Config.Drone
	pilots[player] = {
		part = craft,
		move = Vector3.zero,
		facing = facing,
		state = DroneWalk.new(craft.Position),
		speed = info.Speed,
		ends = os.clock() + seconds,
		nextJump = 0,
		finished = function()
			craft:Destroy()
		end,
	}
	craft:SetAttribute("DroneOwner", player.UserId)
	craft:SetAttribute("MapMark", "Drone")
	player.ReplicationFocus = craft
	self.networker:fire(player, "pilot", craft, seconds, info.Speed)
end

local function flat(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 1e-3 then level.Unit else nil
end

-- Ghost's Experience: `player` leaves their body where it stands and goes on from there as a ghost, which is piloted as a drone
-- is, but always runs on ahead and comes round slowly to where they look (DroneWalk.haunt), floating (DroneWalk.float). It is over when its time is up, on
-- the left button, or with their life.
local function haunt(self: any, player: Player, root: BasePart, direction: Vector3)
	local info = Config.Experience
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local start = AbilityAim.feet(root, humanoid) + Vector3.yAxis * DroneWalk.HALF
	local heading = flat(direction) or flat(root.CFrame.LookVector) or Vector3.zAxis
	local ghost = device(player, CFrame.lookAlong(start + Vector3.yAxis * (info.Up - DroneWalk.HALF), heading), info.Size, Color3.new(1, 1, 1), math.huge)
	ghost.Transparency = 1
	local found = devices[ghost]
	if found then
		found.hurts = true
	end
	pilots[player] = {
		part = ghost,
		move = heading,
		facing = heading,
		state = DroneWalk.new(start),
		speed = info.Speed,
		ends = os.clock() + info.Time,
		nextJump = math.huge,
		turning = 0,
		finished = function()
			ghost:Destroy()
		end,
	}
	ghost:SetAttribute("DroneOwner", player.UserId)
	ghost:SetAttribute("MapMark", "Ghost") -- (MinimapService)
	CollectionService:AddTag(ghost, "GhostWalk")
	player.ReplicationFocus = ghost
	self.networker:fire(player, "pilot", ghost, info.Time, info.Speed, true)
end

-- For BotService: the drone someone is driving, if they are.
function AbilityService.droneOf(_self, player: Player): BasePart?
	local pilot = pilots[player]
	return pilot and pilot.part
end

-- For BotService: someone's C4 lying ready to set off, and the tool it goes off with.
function AbilityService.chargeOf(_self, player: Player): (BasePart?, Tool?)
	for tool, owner in chargeOwners do
		local charge = charges[tool]
		if owner == player and charge and charge.Parent then
			return charge, tool
		end
	end
	return nil, nil
end

-- Called by AbilityController while piloting: which way to walk, and which way the view faces.
function AbilityService.steer(_self, player: Player, move: any, look: any)
	local pilot = pilots[player]
	if not pilot or typeof(move) ~= "Vector3" or typeof(look) ~= "Vector3" or not (move.Magnitude < 1.01) then
		return
	end
	if not pilot.turning then -- (a ghost goes where it heads)
		pilot.move = Vector3.new(move.X, 0, move.Z)
	end
	pilot.facing = flat(look) or pilot.facing
	pilot.up = if look.Magnitude > 0.1 and look.Magnitude < 1.01 then look.Unit.Y else 0
end

-- Called by AbilityController: the left button, while piloting. It goes off now.
function AbilityService.blowDrone(self, player: Player)
	local pilot = pilots[player]
	if pilot then
		stopPilot(self, player, not pilot.turning)
	end
end

-- Called by AbilityController: space, while piloting. Once every JumpEvery seconds, off the floor.
function AbilityService.jump(_self, player: Player)
	local pilot = pilots[player]
	if not pilot or os.clock() < pilot.nextJump then
		return
	end
	if DroneWalk.jump(pilot.state, Config.Drone.Jump) then
		pilot.nextJump = os.clock() + Config.Drone.JumpEvery
		player:SetAttribute("DroneJump", workspace:GetServerTimeNow() + Config.Drone.JumpEvery)
	end
end

local function update(self: any, dt: number)
	local params = GrenadeFlight.params()
	for player, pilot in pilots do
		if not pilot.part.Parent or not living(player) then
			stopPilot(self, player) -- shot down, or its pilot died: it just goes
			continue
		end
		if os.clock() >= pilot.ends then
			stopPilot(self, player, not pilot.turning) -- out of time: it goes off (a ghost is only back in its body)
			continue
		end
		if pilot.turning then
			local info = Config.Experience
			pilot.move, pilot.turning = DroneWalk.haunt(pilot.move, pilot.turning, pilot.facing, info, dt)
			DroneWalk.float(pilot.state, pilot.move, pilot.speed, pilot.up or 0, info, dt, params)
			pilot.part.CFrame = CFrame.lookAlong(pilot.state.position + Vector3.yAxis * (info.Up - DroneWalk.HALF), pilot.move)
			continue
		end
		DroneWalk.step(pilot.state, pilot.move, pilot.speed, Config.Drone.Gravity, dt, params)
		pilot.part.CFrame = CFrame.lookAlong(pilot.state.position, pilot.facing)
	end
end

---------------------------------------------------------------------
-- Walls
---------------------------------------------------------------------
-- Whether a wall of flame or water is between two points.
function AbilityService.blocksSight(_self, from: Vector3, to: Vector3): boolean
	for _, segment in walls do
		local a, b = segment.CFrame:PointToObjectSpace(from), segment.CFrame:PointToObjectSpace(to)
		-- where the line crosses the wall's middle, and whether that is within it
		if (a.X > 0) ~= (b.X > 0) then
			local at = a:Lerp(b, a.X / (a.X - b.X))
			if math.abs(at.Y) < segment.Size.Y / 2 and math.abs(at.Z) < segment.Size.Z / 2 then
				return true
			end
		end
	end
	return false
end

-- Every death: a kill can leave a Flame Armor orb (AgentAbilities).
local function onKilled(victim: Player?, killer: Player?, character: Model?)
	AgentAbilities.killed(victim, killer, character)
	GraverobberAbility.died(victim, character)
end

---------------------------------------------------------------------
-- The abilities. Each returns whether it was used up.
---------------------------------------------------------------------
type Cast = { player: Player, root: BasePart, head: BasePart, origin: Vector3, direction: Vector3, self: any }
local abilities: { [string]: (Cast) -> boolean } = {}

-- Tosses `name` (GadgetLooks) underhand, as `info` says (AbilityConfig). It turns over as it flies and stays where it
-- first hits, flat against it; then `done(body)` is called with the part it is, its model over it.
local function lob(cast: Cast, name: string, size: Vector3, info: { Speed: number, Lift: number, Gravity: number, Carry: number }, done: (BasePart) -> ())
	local params = GrenadeFlight.params()
	local state = GrenadeFlight.launch(cast.origin, cast.direction, Vector3.zero, params)
	state.velocity = cast.direction * info.Speed + Vector3.yAxis * info.Lift + cast.root.AssemblyLinearVelocity * info.Carry
	state.gravity = info.Gravity
	local facing = CFrame.Angles(0, math.atan2(-cast.direction.X, -cast.direction.Z), 0)
	local body = part({ Size = size, CFrame = facing + state.position, Color = Color3.fromRGB(88, 92, 50), Material = Enum.Material.Metal })
	if GadgetLooks.fix(body, name) then
		body.Transparency = 1
	end
	local this = round
	task.spawn(function()
		local ends = os.clock() + 5
		local waiting, flown = 0, 0
		local up = Vector3.yAxis -- out of what it is stuck to
		while not state.resting and os.clock() < ends and round == this do
			waiting = math.min(waiting + RunService.Heartbeat:Wait(), 0.25)
			while waiting >= GrenadeFlight.STEP and not state.resting do
				waiting -= GrenadeFlight.STEP
				flown += GrenadeFlight.STEP
				local from, going = state.position, state.velocity
				if GrenadeFlight.step(state, params) then
					local hit = CoverBreak.spherecast(from, 0.5, going * GrenadeFlight.STEP + going.Unit * 0.3, params)
					-- (off the barriers it bounces: nothing sticks to them)
					state.resting = not (hit and AbilityAim.barrier(hit.Instance))
					if hit and state.resting then
						up = hit.Normal
						state.position = hit.Position + up * size.Y / 2
					end
				end
			end
			body.CFrame = facing * CFrame.Angles(-flown * TUMBLE, 0, 0) + state.position
		end
		if round ~= this then
			return
		end
		local along = cast.direction - up * cast.direction:Dot(up)
		if along.Magnitude < 0.1 then
			along = if math.abs(up.Y) < 0.9 then Vector3.yAxis - up * up.Y else facing.LookVector -- straight at a wall, or the ground
		end
		body.CFrame = CFrame.lookAlong(state.position, along.Unit, up)
		done(body)
	end)
end

function abilities.Breach(cast: Cast)
	local info = Config.Breach
	local hit = CoverBreak.raycast(cast.origin, cast.direction * info.Reach, GrenadeFlight.params())
	if not hit or AbilityAim.barrier(hit.Instance) then
		return false
	end
	local mark = part({ Size = Vector3.new(1.4, 1.4, 0.4), CFrame = CFrame.lookAlong(hit.Position, hit.Normal), Color = Color3.fromRGB(110, 200, 255) })
	sound(mark, "BombPlanted", 0.5)
	local this = round
	task.delay(info.Delay, function()
		if round == this then
			GrenadeService:explodeAt(hit.Position - hit.Normal * 0.5, cast.player, info.Damage, "BREACH")
			mark:Destroy()
		end
	end)
	return true
end

---------------------------------------------------------------------
-- Gadgets
---------------------------------------------------------------------
-- Which gadgets are tools of this service's (the grenade and smoke are GrenadeService's).
local GADGETS = { Flash = "Flashbang", Drone = "Drone", C4 = "C4", BearTrap = "Bear Trap" }

function AbilityService.giveGadget(_self, player: Player, item: string)
	if item == "Grenade" or item == "Smoke" or item == "Flash" then
		GrenadeService:giveOne(player, item == "Smoke", item == "Flash")
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local name = GADGETS[item]
	if not backpack or not name then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	local handle = GadgetLooks.part(item) :: BasePart
	handle.Name = "Handle"
	handle.Parent = tool
	tool.Grip = GadgetLooks.Grips[item] or CFrame.identity
	tool:SetAttribute("Kind", item)
	CollectionService:AddTag(tool, "Gadget")
	tool.Parent = backpack
end

-- Assets.Effects.Blinded, on the head of whoever is blinded for as long as they are.
local function blind(head: BasePart, seconds: number)
	local effects = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Effects")
	local source = effects and effects:FindFirstChild("Blinded")
	if not source then
		return
	end
	local old = head:FindFirstChild("Blinded")
	if old then
		old:Destroy()
	end
	local copy = source:Clone()
	copy.Name = "Blinded"
	local longest = 0
	for _, item in copy:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = true
			longest = math.max(longest, item.Lifetime.Max)
		end
	end
	copy.Parent = head
	task.delay(seconds, function()
		for _, item in copy:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item.Enabled = false
			end
		end
		task.delay(longest, copy.Destroy, copy)
	end)
end

local function flash(self: any, thrower: Player, position: Vector3)
	local info = Config.Flash
	burst(position, Color3.new(1, 1, 1), 4)
	self.networker:fireAll("fx", "sound", position, "Flashbang", 1, 1, 260)
	for _, player in Roster.all() do
		local _, _, root, head = living(player)
		if not root or not head or TeamService:areTeammates(thrower, player) then
			continue
		end
		local to = position - head.Position
		if to.Magnitude > info.Reach or not sees(head.Position, position) then
			continue
		end
		-- only if it is in front of them: looking away, it doesn't blind at all
		if root.CFrame.LookVector:Dot(to.Unit) > info.FacingDot then
			if Roster.isBot(player) then
				player:SetAttribute("BlindUntil", os.clock() + info.Facing) -- BotService: it can't see a thing
			end
			self.networker:fire(player, "flashed", info.Facing)
			blind(head, info.Facing)
		end
	end
end

-- Whether the buy phase keeps them from using `name`. Some things may be put down in it already (AbilityConfig.AnyoneEarly, and
-- PlacedEarly by defenders), that do nothing until it is over.
local function heldBack(player: Player, name: any): boolean
	if not GrenadeService:isLocked(player) then
		return false
	end
	if type(name) ~= "string" then
		return true
	end
	return not (Config.AnyoneEarly[name] or (Config.PlacedEarly[name] and TeamService:isOn(player, "Defenders")))
end

-- The same for the gadget in their hand: its C4 thrown, it is only the detonator, which has to wait.
local function gadgetHeldBack(player: Player, tool: Instance): boolean
	return heldBack(player, if tool:GetAttribute("Thrown") then nil else tool:GetAttribute("Kind"))
end

local function aim(self: any, player: Player, origin: any, direction: any): Cast?
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or not (math.abs(direction.Magnitude - 1) < 0.01) then
		return nil
	end
	local _, _, root, head = living(player)
	if not root or not head or not ((origin - head.Position).Magnitude < MAX_ORIGIN_DISTANCE) then
		return nil
	end
	return { player = player, root = root, head = head, origin = origin, direction = direction, self = self }
end

local SET_DOWN_REACH = 7 -- studs below the head a drone is still put on the floor

-- Called by AbilityController: the left button has gone down with a gadget in hand, which `gadget` follows when the hands
-- have done it. Only for whoever watches them through their eyes to see (SpectateItemController). `stopped`: a bear trap's was
-- let go of too soon, and it stays in hand.
function AbilityService.startGadget(_self, player: Player, stopped: any)
	local tool = Held.get(player)
	if not living(player) or not tool or not CollectionService:HasTag(tool, "Gadget") then
		return
	end
	if stopped == true then
		tool:SetAttribute("Using", nil)
		return
	end
	if tool:GetAttribute("Using") or gadgetHeldBack(player, tool) then
		return
	end
	tool:SetAttribute("Using", true)
	task.delay(1.2, tool.SetAttribute, tool, "Using", nil)
end

-- Called by AbilityController: the left button with a gadget in hand (once the arm has put it down or thrown it).
function AbilityService.gadget(self, player: Player, origin: any, direction: any)
	local from = aim(self, player, origin, direction)
	local tool = Held.get(player)
	if not from or not tool or not CollectionService:HasTag(tool, "Gadget") or gadgetHeldBack(player, tool) then
		return
	end
	local kind = tool:GetAttribute("Kind")
	if kind == "Drone" then
		if pilots[player] then
			return
		end
		local info = Config.Drone
		-- set down on the floor just ahead (not through a wall), facing the way they look; over a drop, it falls
		local facing = flat(from.direction) or from.root.CFrame.LookVector
		local ahead = CoverBreak.raycast(from.head.Position, facing * 3, GrenadeFlight.params())
		local at = from.head.Position + facing * (if ahead then math.max(ahead.Distance - 1, 0) else 2)
		local floor = CoverBreak.raycast(at, Vector3.yAxis * -SET_DOWN_REACH, GrenadeFlight.params())
		if floor and floor.Normal.Y > 0.5 then
			at = floor.Position + Vector3.yAxis * DroneWalk.HALF
		end
		local drone = device(player, CFrame.lookAlong(at, facing), Vector3.new(1.4, 0.6, 1.6), Color3.fromRGB(60, 175, 120), info.Health)
		local seen = devices[drone]
		if seen then
			seen.range = info.Vision -- on the minimap too it only sees so far
		end
		-- its model, over the plain part that is shot at; without one, a lens at the front and four wheels
		local shell = GadgetLooks.fix(drone, "Drone")
		if shell then
			drone.Transparency = 1
		end
		for _, look in if shell then {} else {
			{ Vector3.new(0.5, 0.3, 0.2), CFrame.new(0, 0.05, -0.82), Color3.fromRGB(150, 255, 200), Enum.PartType.Block },
			{ Vector3.new(0.3, 0.4, 0.4), CFrame.new(-0.75, -0.2, -0.5), Color3.fromRGB(30, 30, 35), Enum.PartType.Cylinder },
			{ Vector3.new(0.3, 0.4, 0.4), CFrame.new(0.75, -0.2, -0.5), Color3.fromRGB(30, 30, 35), Enum.PartType.Cylinder },
			{ Vector3.new(0.3, 0.4, 0.4), CFrame.new(-0.75, -0.2, 0.5), Color3.fromRGB(30, 30, 35), Enum.PartType.Cylinder },
			{ Vector3.new(0.3, 0.4, 0.4), CFrame.new(0.75, -0.2, 0.5), Color3.fromRGB(30, 30, 35), Enum.PartType.Cylinder },
		} do
			local piece = part({ Size = look[1], CFrame = drone.CFrame * look[2], Color = look[3], Shape = look[4] })
			piece.Material = if look[4] == Enum.PartType.Block then Enum.Material.Neon else Enum.Material.SmoothPlastic
			piece.Anchored = false
			piece.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = drone, piece
			weld.Parent = piece
			if look[4] == Enum.PartType.Cylinder then
				GadgetLooks.axle(drone, piece)
			end
			piece.Parent = drone
		end
		tool:Destroy()
		self.networker:fireAll("handled", Bodies.idOf(player), "Drone", at)
		fly(self, player, drone, facing, info.Time)
	elseif kind == "BearTrap" then
		-- it leaves the hand, but the tool stays until the jaws are open: their hands are on it that long
		if not tool:GetAttribute("Thrown") and BearTrap.place(player, from.root, from.direction) then
			tool:SetAttribute("Thrown", true)
			task.delay(Config.BearTrap.Open, tool.Destroy, tool)
		end
	elseif kind == "C4" then
		local placed = charges[tool :: Tool]
		if placed and placed.Parent then
			charges[tool :: Tool] = nil
			chargeOwners[tool :: Tool] = nil
			GrenadeService:explodeAt(placed.Position, player, Config.C4.Damage, "C4")
			placed:Destroy()
			tool:Destroy()
		elseif not tool:GetAttribute("Thrown") then
			tool:SetAttribute("Thrown", true)
			tool:SetAttribute("Using", nil) -- (its detonator isn't)
			self.networker:fireAll("handled", Bodies.idOf(player), "C4")
			lob(from, "C4", Vector3.new(0.9, 0.5, 1.2), Config.C4, function(body)
				body.CanQuery = true -- so bullets hit it (shot)
				charges[tool :: Tool] = body
				chargeOwners[tool :: Tool] = player
				PickUps.add(body, player, "C4", nil, function()
					charges[tool :: Tool] = nil
					chargeOwners[tool :: Tool] = nil
					body:Destroy()
					tool:Destroy() -- (its detonator: there is a whole one again)
				end)
			end)
			-- what is left in the hand is its detonator
			local trigger = GadgetLooks.model("C4Detonator")
			local handle = tool:FindFirstChild("Handle")
			if trigger and handle then
				handle:Destroy()
				trigger.Name = "Handle"
				trigger.Parent = tool
				tool.Grip = GadgetLooks.Grips.C4Detonator
				tool:SetAttribute(Held.REFITS, ((tool:GetAttribute(Held.REFITS) or 0) :: number) + 1)
			end
		end
	end
end

-- For testing (the agent, ability and freeabilities commands, [): whose abilities are free, and the
-- abilities put on their keys, kept there when a match hands out its agent's.
local free: { [Player]: boolean } = {}
local chosen: { [Player]: { [string]: string } } = {}

-- Called by AbilityController: Q or E.
function AbilityService.use(self, player: Player, key: any, origin: any, direction: any)
	if key ~= "Q" and key ~= "E" then
		return
	end
	local name = player:GetAttribute("Ability" .. key) :: string?
	if name and AgentAbilities.handlers[name] then
		return -- those come through cast()
	end
	local current = player.Character
	if current and current:GetAttribute("Rifting") then
		return -- in the middle of a rift
	end
	local from = aim(self, player, origin, direction)
	local ability = if name then abilities[name] else nil
	local left = (player:GetAttribute("Charges" .. key) or 0) :: number
	if not from or not ability or pilots[player] or (not free[player] and (left <= 0 or GrenadeService:isLocked(player))) then
		return
	end
	if ability(from) and not free[player] then
		player:SetAttribute("Charges" .. key, left - 1)
	end
end

-- An agent ability may be used when it was bought (a charge left, or paid for already this round), its
-- cooldown is over and the round isn't in its buy phase. Free ones only wait for the buy phase and a Dropcam.
-- `opening`: only taking it out, which in the buy phase those placed from a map may be too, to look and mark.
local OPENS_EARLY: { [string]: boolean } = { Crackers = true, Airstrike = true, Shroud = true }
local function ready(player: Player, key: string, opening: boolean?): boolean
	-- the buy phase locks every ability but the Dropcam's mounting, free ones too: it can be put up and looked
	-- through (dropping and blowing it are held back in AgentAbilities)
	local name = player:GetAttribute("Ability" .. key)
	local locked = heldBack(player, name) and name ~= "Dropcam" and not (opening and OPENS_EARLY[name])
	if locked or pilots[player] or GraverobberAbility.used(player, key) then
		return false
	end
	if free[player] then
		return true
	end
	local paid = ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0 or (owned[player] and owned[player][key]) == true
	return paid and workspace:GetServerTimeNow() >= ((player:GetAttribute("Cooldown" .. key) or 0) :: number)
end

-- Each use takes a charge, except a Signature ability's (AbilityConfig): its first use in a round takes the
-- charge, and after that it only waits out its cooldown.
-- One with Shots (the Stim Pistol) is the same until `last`, its last shot: then it is used up.
local function spend(player: Player, key: string, cooldown: number?, last: boolean?)
	if GraverobberAbility.spend(player, key, last) then
		return -- (what is paid for on that key is Graverob, which comes back)
	end
	if free[player] then
		return
	end
	local name = player:GetAttribute("Ability" .. key)
	local info = if type(name) == "string" then (Config :: any)[name] else nil
	if not (type(info) == "table" and (info.Signature or info.Shots)) then
		player:SetAttribute("Charges" .. key, math.max(((player:GetAttribute("Charges" .. key) or 0) :: number) - 1, 0))
	elseif not (owned[player] and owned[player][key]) then
		owned[player] = owned[player] or {}
		owned[player][key] = true
		player:SetAttribute("Owned" .. key, true)
		player:SetAttribute("Charges" .. key, math.max(((player:GetAttribute("Charges" .. key) or 0) :: number) - 1, 0))
	end
	if last and owned[player] then
		owned[player][key] = nil
		player:SetAttribute("Owned" .. key, nil)
	end
	if cooldown then
		player:SetAttribute("Cooldown" .. key, workspace:GetServerTimeNow() + cooldown)
	end
end

local PHASES = { equip = true, cancel = true, use = true, toggle = true, drop = true, blow = true, release = true }

-- Called by AbilityController for every ability: Q or E taking it out ("equip", an orb in hand), the left
-- button using it ("use", with what they aimed at), putting it away ("cancel"), and for one already out
-- "toggle" (Water Wall), "drop" and "blow" (Dropcam), and "release" (letting go of a Flame Wall). See AgentAbilities.
function AbilityService.cast(self, player: Player, key: any, phase: any, a: any, b: any, c: any)
	if (key ~= "Q" and key ~= "E") or type(phase) ~= "string" or not PHASES[phase] then
		return
	end
	local name = player:GetAttribute("Ability" .. key) :: string?
	local _, _, root, head = living(player)
	if not name or not root or not head then
		return
	end
	local body = player.Character
	if body and body:GetAttribute("Rifting") and phase ~= "cancel" then
		return -- in the middle of a rift
	end
	if root:GetAttribute("Trapped") and name == "Rift" and phase == "use" then
		self.networker:fire(player, "riftDenied")
		return -- in a bear trap: this doesn't get them out of it (nor does the Grapple: GrappleAbility)
	end
	if phase == "equip" then
		if not ready(player, key, true) then
			return
		end
		AgentAbilities.hold(player, name)
	end
	local handler = AgentAbilities.handlers[name]
	local stays = false -- still in hand after being used (the Stim Pistol)
	if handler then
		stays = handler(phase, {
			player = player,
			key = key,
			root = root,
			head = head,
			a = a,
			b = b,
			c = c,
			ready = function()
				return ready(player, key)
			end,
			spend = function(cooldown: number?, last: boolean?)
				spend(player, key, cooldown, last)
			end,
		}) == true
	elseif phase == "use" then
		AbilityService.use(self, player, key, a, b) -- the older ones, one use a charge
	end
	if (phase == "use" and not stays) or phase == "cancel" then
		AgentAbilities.hold(player, nil)
	end
end

-- Called by BearTrapController: they hold the Use key to pull a bear trap off their leg, or have let go of it.
function AbilityService.pry(_self, player: Player, on: any)
	BearTrap.pry(player, on == true)
end

-- Called by AbilityController while driving a Dropcam or steering a Flame Wall: the yaw they are looking along.
function AbilityService.drive(_self, player: Player, yaw: any)
	if type(yaw) == "number" and yaw == yaw then
		AgentAbilities.drive(player, yaw)
	end
end

-- For MinimapService: what each side's drones and cameras can see from, and how far each of those sees when
-- it is short-sighted (by index; the rest see as far as anyone).
function AbilityService.observers(_self, team: Team?): ({ CFrame }, { [number]: number })
	local list, reach = {}, {}
	for _, found in devices do
		if found.sees and found.owner.Team == team then
			table.insert(list, found.part.CFrame)
			if found.range then
				reach[#list] = found.range
			end
		end
	end
	return list, reach
end

-- For MinimapService: the drones, cameras and charges that are out, as { kind, position, team, owner }, and the
-- abilities and smoke clouds that cover ground for a while (with an id, and a radius or a line of points).
function AbilityService.markers(_self): { { kind: string, position: Vector3, team: Team?, owner: any } }
	local list = {}
	for part, found in devices do
		local kind = part:GetAttribute("MapMark")
		if kind and part.Parent then
			table.insert(list, { kind = kind, position = part.Position, team = found.owner.Team, owner = found.owner })
		end
	end
	for tool, placed in charges do
		local owner = chargeOwners[tool]
		if owner and placed.Parent then
			table.insert(list, { kind = "C4", position = placed.Position, team = owner.Team, owner = owner })
		end
	end
	local marks = AgentAbilities.mapMarks()
	ReaperAbility.mapMarks(marks)
	GhostAbility.mapMarks(marks)
	CoffinWall.mapMarks(marks)
	for _, found in marks do
		local owner = found.owner
		table.insert(list, { id = found.id, kind = found.kind, position = found.position, team = owner.Team, owner = owner, radius = found.radius, points = found.points })
	end
	for _, smoke in GrenadeService:smokeSpots() do
		table.insert(list, { id = "smoke" .. tostring(smoke.id), kind = "Smoke", position = smoke.position, team = smoke.owner.Team, owner = smoke.owner, radius = smoke.radius })
	end
	return list
end

-- Whether a scan has them showing to the other side right now.
function AbilityService.isRevealed(_self, player: Player): boolean
	return (revealed[player] or 0) > os.clock()
end

-- For testing: with `on`, their abilities have no charges or cooldowns and work in the buy phase too. Off,
-- everything counts again and a match's agent gets its own abilities back from the next spawn.
function AbilityService.setFree(_self, player: Player, on: boolean)
	free[player] = on or nil
	player:SetAttribute("FreeAbilities", on or nil)
	if on then
		player:SetAttribute("CooldownQ", nil)
		player:SetAttribute("CooldownE", nil)
	else
		chosen[player] = nil
	end
end

-- For testing: puts the ability called `name` (as in Agents, e.g. "Rift") on Q or E.
function AbilityService.setAbility(_self, player: Player, key: string, name: string)
	if not chosen[player] then
		chosen[player] = {}
		player.AttributeChanged:Connect(function(attribute)
			local want = chosen[player] and chosen[player][string.sub(attribute, -1)]
			if string.sub(attribute, 1, 7) == "Ability" and want and player:GetAttribute(attribute) ~= want then
				player:SetAttribute(attribute, want) -- a match handing out its agent's: put ours back
			end
		end)
	end
	AgentAbilities.hold(player, nil)
	chosen[player][key] = name
	player:SetAttribute("Ability" .. key, name)
end

-- Called by PickUpController: they take back what they had put down.
function AbilityService.takeBack(_self, player: Player, part: any)
	if not pilots[player] then
		PickUps.take(player, part)
	end
end

-- Called by the AbilityTest screen, in Studio's test mode (FLAGS.ABILITY_TEST_MODE): puts `name` on Q or E.
function AbilityService.pick(self, player: Player, key: any, name: any)
	if not player:GetAttribute("AbilityTest") or (key ~= "Q" and key ~= "E") or type(name) ~= "string" then
		return
	end
	if AgentAbilities.handlers[name] or abilities[name] then
		self:setAbility(player, key, name)
	end
end

local TEST_GADGETS = { Drone = true, C4 = true, BearTrap = true, Flash = true, Grenade = true, Smoke = true }

-- Called by the AbilityTest screen: a gadget, in their hand at once.
function AbilityService.testGadget(self, player: Player, item: any)
	if not player:GetAttribute("AbilityTest") or type(item) ~= "string" or not TEST_GADGETS[item] or pilots[player] then
		return
	end
	local _, humanoid = living(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not humanoid or not backpack then
		return
	end
	local before = {}
	for _, tool in backpack:GetChildren() do
		before[tool] = true
	end
	self:giveGadget(player, item)
	for _, tool in backpack:GetChildren() do
		if not before[tool] and tool:IsA("Tool") then
			Held.equip(player, tool)
			break
		end
	end
end

-- A new round: everything they made goes.
function AbilityService.reset(self)
	round += 1
	for player in table.clone(pilots) do
		pilots[player] = nil
		player.ReplicationFocus = nil
		player:SetAttribute("DroneJump", nil)
		self.networker:fire(player, "pilot", nil, 0)
	end
	table.clear(charges)
	table.clear(walls)
	for player in owned do
		for _, key in { "Q", "E" } do
			player:SetAttribute("Owned" .. key, nil)
		end
	end
	table.clear(owned)
	for _, player in Roster.all() do
		player:SetAttribute("CooldownQ", nil)
		player:SetAttribute("CooldownE", nil)
	end
	AgentAbilities.reset()
	BearTrap.reset()
	CoffinWall.reset()
	GhostAbility.reset()
	ReaperAbility.reset()
	GraverobberAbility.reset()
	table.clear(revealed)
	folder:ClearAllChildren()
	table.clear(devices)
end

function AbilityService.init(self)
	folder = Instance.new("Folder")
	folder.Name = "Abilities"
	folder.Parent = workspace
	unsent = Instance.new("Camera")
	unsent.Name = "Unsent"
	unsent.Parent = workspace
	self.networker = Networker.server.new("AbilityService", self, { self.use, self.gadget, self.steer, self.cast, self.drive, self.pick, self.jump, self.testGadget, self.blowDrone, self.startGadget, self.pry, self.takeBack })
	-- pressing Play in Studio: every ability free, any of them on Q or E (the AbilityTest screen)
	local function testing(player: Player)
		if not FLAGS.testing() then
			return
		end
		player:SetAttribute("AbilityTest", true)
		self:setFree(player, true)
		if not player:GetAttribute("AbilityQ") then -- something to start with
			player:SetAttribute("AbilityQ", "Shock")
			player:SetAttribute("AbilityE", "Rift")
		end
	end
	Players.PlayerAdded:Connect(testing)
	for _, player in Players:GetPlayers() do
		task.spawn(testing, player)
	end
	local kit: AgentAbilities.Kit = {
		folder = function()
			return folder
		end,
		device = device,
		target = bulletTarget,
		devices = devices,
		walls = walls,
		networker = self.networker,
		cooldown = function(player: Player, key: string, seconds: number)
			if not free[player] and not GraverobberAbility.owns(player, key) then
				player:SetAttribute("Cooldown" .. key, workspace:GetServerTimeNow() + seconds)
			end
		end,
		reveal = function(player: Player, seconds: number)
			revealed[player] = os.clock() + seconds
		end,
		pickUp = PickUps.add,
		pickable = PickUps.set,
		blocksSight = function(from: Vector3, to: Vector3): boolean
			return self:blocksSight(from, to)
		end,
		haunt = function(player: any, root: BasePart, direction: Vector3)
			haunt(self, player, root, direction)
		end,
	}
	AgentAbilities.init(kit)
	BearTrap.init(kit)
	CoffinWall.init(kit)
	GhostAbility.init(kit)
	PickUps.init(self.networker, function(player: any, item: string)
		self:giveGadget(player, item)
	end)
	ReaperAbility.init(kit)
	GraverobberAbility.init(self.networker, function(player: any, key: string, name: string)
		if chosen[player] and chosen[player][key] then
			chosen[player][key] = name
		end
		player:SetAttribute("Ability" .. key, name)
	end, function(bot: any, key: string, phase: string)
		self:cast(bot, key, phase)
	end)
	GrenadeService.flashed = function(position, thrower)
		flash(self, thrower, position)
	end
	KillFeedService:onKilled(onKilled)
	RunService.Heartbeat:Connect(function(dt)
		update(self, dt)
		AgentAbilities.update(dt)
		BearTrap.update()
		ReaperAbility.update(dt)
		GraverobberAbility.update()
	end)
	Players.PlayerRemoving:Connect(function(player)
		pilots[player] = nil
		owned[player] = nil
		free[player] = nil
		chosen[player] = nil
		AgentAbilities.forget(player)
		BearTrap.forget(player)
		CoffinWall.forget(player)
		ReaperAbility.forget(player)
		GraverobberAbility.forget(player)
		revealed[player] = nil
	end)
end

return AbilityService
