-- With FLAGS.AI_ENABLED (and TEAMS_ENABLED), bots fill every slot people haven't taken: five a side, made as a
-- match starts and gone when it ends (or, without matches, from the first player on). To the other services a
-- bot is a player (Modules/Roster): it spawns, buys, carries the bomb, takes damage and earns credits the same way.
-- Here it is given a body and a mind. FLAGS.AI_DIFFICULTY (1 easy, 2 normal, 3 hard) sets how quickly it reacts,
-- how well it aims, how it moves in a fight and how much it uses its abilities (LEVELS).
--
-- What a bot does, each round:
--   buy phase: buys for the team's economy (MatchService.botBuy), then waits behind the walls
--   attacking: the team picks a site. The carrier takes the bomb there and plants it; the rest gather at a
--     staging point on the way, go in together (with walls, smokes and the like) and stay by the carrier.
--     A dropped bomb is picked up by the nearest attacker. Sometimes one lurks at the other site. Once planted,
--     they hold spots watching the bomb, and throw what they have at anyone defusing it.
--   defending: spread over the sites, each holds an angle on the way attackers come in. When attackers are seen
--     or heard at another site, the others rotate there. Some (more on hard, and the last one alive) hide in a
--     corner instead (rat tactics), or go round through another site to come up behind the attackers (a flank).
--     Once the bomb is down they retake and defuse, or run if there isn't time.
--   a teammate's ping (PingService): on cover, the nearest bot to them shoots that spot; on a site while a bot has
--     the bomb, it goes and plants there.
--   always: fights whoever it sees (not through smoke, not while flashed), turns to what shoots or hurts it,
--     reloads, swaps to its sidearm when out of ammo and picks up a better gun than its own off the ground nearby.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared.Agents)
local Bomb = require(Shared.Bomb)
local CoverBreak = require(Shared.CoverBreak)
local CurrentMap = require(Shared.CurrentMap)
local Locomotion = require(Shared.Locomotion)
local BombConfig = require(Shared.BombConfig)
local CharacterCollider = require(Shared.CharacterCollider)
local CharacterPose = require(Shared.CharacterPose)
local FLAGS = require(Shared.FLAGS)
local GunConfig = require(Shared.GunConfig)
local GunStats = require(Shared.GunStats)
local Aim = require(Shared.AbilityAim)
local AbilityConfig = require(Shared.AbilityConfig)
local MovementConfig = require(Shared.MovementConfig)
local GrenadeConfig = require(Shared.GrenadeConfig)

local Modules = script.Parent.Parent.Modules
local AgentAbilities = require(Modules.AgentAbilities)
local BotSpots = require(Modules.BotSpots)
local Roster = require(Modules.Roster)

local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local DamageService = require(script.Parent.DamageService)
local GrenadeService = require(script.Parent.GrenadeService)
local GunService = require(script.Parent.GunService)
local InventoryService = require(script.Parent.InventoryService)
local MatchService = require(script.Parent.MatchService)
local PingService = require(script.Parent.PingService)
local TeamService = require(script.Parent.TeamService)

-- Times in seconds, angles in degrees unless said otherwise.
local LEVELS = {
	{ -- easy
		reaction = 0.65, -- from seeing someone to the first shot
		aimError = 4, -- the cone every shot is off by, at most
		spray = 1.5, -- how far off a long burst goes, compared with normal
		burst = 3, -- shots in a burst at range, before a pause
		headChance = 0.12, -- of going for the head in a fight
		aimTime = 0.38, -- seconds its aim takes to settle onto someone; more is smoother and slower
		turnSpeed = 170, -- degrees a second it turns onto them, at most
		tracking = 0.5, -- how well its aim keeps up with someone moving (1 = doesn't trail behind)
		fireCone = 10, -- shoots once turned this close to them
		trackLag = 0.25, -- aims where a moving target was this long ago
		vision = 150, -- studs
		fov = 55, -- half the cone it notices people in
		memory = 1.5, -- how long it keeps aiming where someone was last seen
		counterStrafe = false, -- stops to shoot
		strafe = false, -- steps side to side between bursts
		crouchSpray = false,
		ratChance = 0.05,
		lastRat = 0.3, -- the last one alive hides
		lurkChance = 0.1,
		flankChance = 0.15, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.3, -- how readily it uses abilities and gadgets
		rotateDelay = 7, -- before rotating to the site where attackers were seen
		executeDelay = NumberRange.new(14, 28), -- attackers wait this long at the staging point, at most
		reposition = false, -- moves to another angle after a long quiet hold
		crouchHold = false,
	},
	{ -- normal
		reaction = 0.38,
		aimError = 2,
		spray = 1,
		burst = 4,
		headChance = 0.3,
		aimTime = 0.26,
		turnSpeed = 260,
		tracking = 0.75,
		fireCone = 7,
		trackLag = 0.12,
		vision = 210,
		fov = 65,
		memory = 2.5,
		counterStrafe = true,
		strafe = false,
		crouchSpray = false,
		ratChance = 0.12,
		lastRat = 0.5,
		lurkChance = 0.3,
		flankChance = 0.35, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.65,
		rotateDelay = 4,
		executeDelay = NumberRange.new(10, 22),
		reposition = true,
		crouchHold = false,
	},
	{ -- hard
		reaction = 0.2,
		aimError = 0.9,
		spray = 0.6,
		burst = 5,
		headChance = 0.55,
		aimTime = 0.17,
		turnSpeed = 420,
		tracking = 0.95,
		fireCone = 5,
		trackLag = 0.04,
		vision = 280,
		fov = 75,
		memory = 3.5,
		counterStrafe = true,
		strafe = true,
		crouchSpray = true,
		ratChance = 0.2,
		lastRat = 0.75,
		lurkChance = 0.45,
		flankChance = 0.5, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.9,
		rotateDelay = 2,
		executeDelay = NumberRange.new(6, 18),
		reposition = true,
		crouchHold = true,
	},
}

local NAMES = {
	"Ace", "Blitz", "Cipher", "Drift", "Echo", "Flint", "Ghost", "Havoc", "Ion", "Jinx",
	"Kilo", "Lynx", "Moss", "Nova", "Onyx", "Pike", "Quill", "Rook", "Sable", "Talon",
}

-- Roblox's own R15 animations, played on the server so everyone sees them. Walking is Shared/Locomotion's.
local ANIMATIONS = {
	idle = "rbxassetid://507766388",
	fall = "rbxassetid://507767968",
}

-- What each agent ability is good for (see AgentAbilities): "fight" in a gunfight, "heal" when hurt, and
-- "area", "wall" and "info" thrown at where enemies come from or are. The Rift and the Dropcam aren't used.
local ABILITY_USE = {
	Shock = "fight",
	FlameArmor = "fight",
	Soothe = "heal",
	Mud = "area",
	Crackers = "area",
	FlameWall = "wall",
	WaterWall = "wall",
	Scan = "info",
	Breach = "area",
}

local TICK = NumberRange.new(0.1, 0.15) -- between decisions
local HEARING = 90 -- studs a shot is heard from
local BANG_HEARING = 170 -- studs an explosion is heard from
local CURIOSITY = { 0.4, 0.6, 0.85 } -- by difficulty: how often a bot goes to look at a noise it hears
local LEAD_TIME = 7 -- seconds a bot keeps going toward a noise before giving up
local TEAM_SIZE = #Agents.Order
local ENTRY_LEAD = 4 -- seconds the entry is on the site before the planter follows

local rng = Random.new()

local PRACTICE_BOTS = 7 -- how many bots there are in practice
local RESPAWN_TIME = 3 -- seconds a bot is out after dying, in practice

local BotService = {}

type Brain = { [string]: any }
local brains: { [any]: Brain } = {}
local intel: { [string]: { [string]: any } } = {}
local liveAt = 0 -- os.clock() the walls dropped this round
local wasLocked = false
local made = 0

local function newIntel(): { [string]: any }
	return {
		seen = {} :: { [Model]: { position: Vector3, time: number } },
		plan = nil,
		claims = {} :: { [any]: any }, -- spots taken, so two don't stand in the same one
		assigned = 0,
		offset = rng:NextInteger(0, 3),
	}
end
intel.Attackers = newIntel()
intel.Defenders = newIntel()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function difficulty(): any
	local level = math.clamp(math.round(tonumber(FLAGS.AI_DIFFICULTY) or 2), 1, 3)
	return LEVELS[level]
end

-- Practice (no teams, no matches): every bot plays for itself, against everyone, and comes back after dying.
local function isFfa(): boolean
	return FLAGS.AI_ENABLED and not FLAGS.TEAMS_ENABLED and not FLAGS.MATCHES_ENABLED and not FLAGS.testing()
end

-- Who someone is against: their team, or in practice just themselves.
local function sideOf(who: any): string?
	if who and who.Team then
		return who.Team.Name
	end
	return if who and isFfa() then who.Name else nil
end

local function intelOf(side: string): { [string]: any }
	local found = intel[side]
	if not found then
		found = newIntel()
		intel[side] = found
	end
	return found
end

-- A body's humanoid, root and head while it is alive.
local function living(who: any): (Model?, Humanoid?, BasePart?, BasePart?)
	local character = who and who.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not character or not humanoid or humanoid.Health <= 0 or not root or not head or not character:IsDescendantOf(workspace) then
		return nil
	end
	return character, humanoid, root, head
end

-- A random direction up to `angle` (radians) off `direction`.
local function cone(direction: Vector3, angle: number): Vector3
	if angle <= 0 then
		return direction
	end
	local frame = CFrame.lookAlong(Vector3.zero, direction)
	local r = angle * math.sqrt(rng:NextNumber())
	local t = rng:NextNumber(0, math.pi * 2)
	return (frame * CFrame.Angles(r * math.cos(t), r * math.sin(t), 0)).LookVector
end

---------------------------------------------------------------------
-- Bodies
---------------------------------------------------------------------
local function loadTracks(humanoid: Humanoid): { [string]: AnimationTrack }
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		local new = Instance.new("Animator")
		new.Parent = humanoid
		animator = new
	end
	local tracks = {}
	for name, id in ANIMATIONS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall((animator :: Animator).LoadAnimation, animator, animation)
		if ok and track then
			track.Looped = true
			-- idle sits under the rest, so walking and falling take the body over from it outright
			-- instead of the two poses (both at Core) being mixed while one fades out
			track.Priority = if name == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			tracks[name] = track
		end
	end
	return tracks
end

-- A bot leaves the game for good (its member of the match too).
local function removeBot(bot: any)
	MatchService:removeMember(bot)
	brains[bot] = nil
	Roster.remove(bot)
end

-- Roster.spawn: a bot's LoadCharacterAsync. Its body is a copy of the StarterCharacter everyone gets.
local function spawnBot(bot: any)
	if brains[bot] and brains[bot].leaving then
		removeBot(bot) -- it gave its place to someone who joined: it goes instead of coming back
		return
	end
	local source = StarterPlayer:FindFirstChild("StarterCharacter") :: Model?
	if not source then
		warn("BotService: no StarterPlayer.StarterCharacter to make a bot's body from")
		return
	end
	if bot.Character then
		bot.Character:Destroy()
		bot.Character = nil
	end
	Roster.newBackpack(bot)
	local character = source:Clone()
	character.Name = bot.Name
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = MovementConfig.JumpHeight
	humanoid.WalkSpeed = MovementConfig.RunSpeed
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	bot.Character = character -- tags it, and gives it its team
	local layout = BotSpots.get()
	if layout then -- somewhere sensible until SpawnService puts it on its pad
		local at = if sideOf(bot) == "Attackers" then layout.attackerSpawn else layout.defenderSpawn -- (SpawnService moves it)
		character:PivotTo(CFrame.new(at + Vector3.yAxis * 3))
	end
	character.Parent = workspace
	pcall(root.SetNetworkOwner, root, nil) -- the server moves it
	CharacterCollider.fit(character)
	local brain = brains[bot]
	if brain then
		brain.character = nil -- binds to the new body on the next step
	end
	bot.CharacterAdded:Fire(character)
end

local function newBrain(bot: any, slot: number): Brain
	return {
		bot = bot,
		slot = slot, -- spreads them out a little where they gather
		level = difficulty(),
		path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5.5, AgentCanJump = false, WaypointSpacing = 4 }),
		nextThink = 0,
		character = nil,
	}
end

-- Takes every bot away.
local function clear()
	for bot in brains do
		Roster.remove(bot)
	end
	table.clear(brains)
end

local function makeBot(team: Team?): any
	made += 1
	local name = `BOT {NAMES[(made - 1) % #NAMES + 1]}`
	local bot = Roster.new(name, made)
	bot.Neutral = false
	bot.Team = team
	brains[bot] = newBrain(bot, made)
	Roster.add(bot)
	return bot
end

-- How many on a team are staying (not bots on their way out).
local function staying(team: Team): number
	local count = 0
	for _, who in TeamService:members(team) do
		if not (brains[who] and brains[who].leaving) then
			count += 1
		end
	end
	return count
end

-- Fills each team up to TEAM_SIZE with bots.
local function fill()
	if isFfa() then
		clear()
		BotSpots.get()
		for _ = 1, PRACTICE_BOTS do
			task.spawn(function()
				local bot = makeBot(nil)
				bot:LoadCharacterAsync()
			end)
		end
		return
	end
	if not FLAGS.AI_ENABLED or not FLAGS.TEAMS_ENABLED then
		return
	end
	clear()
	BotSpots.get() -- start reading the map now, so it is ready when the walls drop
	for _, side in { "Attackers", "Defenders" } do
		local team = Teams:FindFirstChild(side) :: Team?
		if not team then
			continue
		end
		for _ = #TeamService:members(team) + 1, TEAM_SIZE do
			makeBot(team)
		end
	end
end

-- Someone joined a match going on: a bot on their team gives up its place. A dead one goes at once; a living
-- one plays out the round and doesn't come back for the next.
local function makeRoom(player: Player)
	local team = player.Team
	if not team or staying(team) <= TEAM_SIZE then
		return
	end
	local pick = nil
	for _, who in TeamService:members(team) do
		local brain = brains[who]
		if brain and not brain.leaving then
			pick = pick or who
			if not living(who) then
				pick = who
				break
			end
		end
	end
	if not pick then
		return
	end
	if living(pick) then
		brains[pick].leaving = true
	else
		removeBot(pick)
	end
end

-- Someone left a match going on: a bot takes their place, from the next round.
local function replace(_player: Player, team: Team?)
	if not FLAGS.AI_ENABLED or not team or not MatchService:isPlaying() or staying(team) >= TEAM_SIZE then
		return
	end
	-- a bot still on its way out stays instead
	for _, who in TeamService:members(team) do
		local brain = brains[who]
		if brain and brain.leaving then
			brain.leaving = false
			return
		end
	end
	MatchService:addMember(makeBot(team))
end

---------------------------------------------------------------------
-- Seeing and hearing
---------------------------------------------------------------------
local function bind(brain: Brain, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	brain.character = character
	brain.humanoid = humanoid
	brain.root = root
	brain.velocity, brain.lastHealth, brain.hitUntil = Vector3.zero, nil, nil -- a new body starts still
	brain.head = character:FindFirstChild("Head")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	brain.params = params
	local _, yaw = root.CFrame:ToOrientation()
	brain.yaw = yaw
	brain.pitch = 0
	brain.aimPitch, brain.aimVelYaw, brain.aimVelPitch, brain.sweepOf = 0, 0, 0, nil
	brain.facedFrom, brain.foughtAt = nil, nil
	brain.goal, brain.pathGoal, brain.waypoints = nil, nil, nil
	brain.target, brain.lastSeen = nil, nil
	brain.tracks = loadTracks(humanoid)
	brain.steps = Locomotion.new(humanoid:FindFirstChildOfClass("Animator") :: Animator, humanoid, true)
	brain.anim = nil
	brain.crouched = false
	brain.stuckFrom, brain.stuckCheck = root.Position, os.clock() + 1.2
	brain.nextShot, brain.burst, brain.lastShot = 0, 0, 0
	brain.busyUntil = 0
	brain.abilityAt = 0
	brain.lookAwayUntil = 0
	brain.bomber = nil -- a new body isn't charging anyone
end

-- Whether `point` on `target` can be seen from `from`: nothing solid in the way, and no smoke.
local function canSee(brain: Brain, from: Vector3, target: Model, point: Vector3): boolean
	local hit = workspace:Raycast(from, point - from, brain.params)
	if hit and not hit.Instance:IsDescendantOf(target) then
		return false
	end
	return not GrenadeService:smokeBetween(from, point)
end

-- Looks for enemies; the nearest one in sight becomes its target (the one it already had, if still in sight).
local function perceive(brain: Brain, now: number)
	local bot, level = brain.bot, brain.level
	local side = sideOf(bot)
	local head, root = brain.head, brain.root
	if ((bot:GetAttribute("BlindUntil") or 0) :: number) > now then
		brain.target = nil
		return
	end
	local facing = Vector3.new(-math.sin(brain.yaw), 0, -math.cos(brain.yaw))
	local cosFov = math.cos(math.rad(level.fov))
	local hurt = brain.hurtAt and now - brain.hurtAt < 1.5
	local best, bestDistance = nil, math.huge
	for _, other in Roster.all() do
		if sideOf(other) == side or not sideOf(other) then
			continue
		end
		local character, _, otherRoot, otherHead = living(other)
		if not character or not otherRoot or not otherHead then
			continue
		end
		local offset = otherHead.Position - head.Position
		local distance = offset.Magnitude
		if distance > level.vision then
			continue
		end
		local way = flat(offset)
		local inView = distance < 10 or hurt or (way.Magnitude > 0 and facing:Dot(way.Unit) >= cosFov)
		if not inView then
			continue
		end
		local seen = canSee(brain, head.Position, character, otherHead.Position)
			or canSee(brain, head.Position, character, otherRoot.Position)
		if not seen then
			continue
		end
		intelOf(side :: string).seen[character] = { position = otherRoot.Position, time = now }
		local score = distance - (if brain.target and brain.target.character == character then 25 else 0)
		if score < bestDistance then
			best, bestDistance = { who = other, character = character, root = otherRoot, head = otherHead }, score
		end
	end
	if best then
		if not brain.target or brain.target.character ~= best.character then
			brain.reactAt = now + level.reaction * rng:NextNumber(0.8, 1.3)
			brain.headAim = rng:NextNumber() < level.headChance
			brain.burst = 0
		end
		brain.lastSawEnemy = now
		brain.lastSeen = { position = best.root.Position, time = now }
	end
	brain.target = best
end

---------------------------------------------------------------------
-- Moving
---------------------------------------------------------------------
local function requestPath(brain: Brain, goal: Vector3)
	if brain.pathing then
		return
	end
	brain.pathing = true
	brain.pathGoal = goal
	brain.repathAt = os.clock() + 4
	local character = brain.character
	local from = brain.root.Position
	task.spawn(function()
		local path = brain.path :: Path
		local ok = pcall(path.ComputeAsync, path, from, goal)
		brain.pathing = false
		if brain.character ~= character then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			brain.waypoints = path:GetWaypoints()
			brain.waypoint = 2
		else
			brain.waypoints = { { Position = goal, Action = Enum.PathWaypointAction.Walk } }
			brain.waypoint = 1
		end
	end)
end

-- Heads for `goal`, stopping within `tolerance`. Nil stands still.
local function go(brain: Brain, goal: Vector3?, tolerance: number?)
	brain.goal = goal
	brain.tolerance = tolerance or 2.5
	if not goal then
		return
	end
	local stale = not brain.pathGoal or (brain.pathGoal - goal).Magnitude > 4 or os.clock() >= (brain.repathAt or 0)
	if stale then
		requestPath(brain, goal)
	end
	brain.arrived = flat(goal - brain.root.Position).Magnitude <= brain.tolerance
end

-- Moves the way a player does (Shared/MovementSimulation): on the ground friction always drags and the wish
-- pushes up to the top speed (run, walk or crouch, slowed by hits, mud and shocks), so it takes a moment to get
-- going and glides a little when it stops, instead of the humanoid's instant full speed.
local function drive(brain: Brain, wish: Vector3, dt: number, brake: boolean?)
	local humanoid, root = brain.humanoid, brain.root
	local Config = MovementConfig
	local now = os.clock()
	if humanoid.Health < (brain.lastHealth or humanoid.Health) then
		brain.hitUntil = now + Config.HitSlowTime
	end
	brain.lastHealth = humanoid.Health
	if wish.Magnitude > 1 then
		wish = wish.Unit
	end
	local velocity: Vector3 = brain.velocity or Vector3.zero
	if humanoid.FloorMaterial == Enum.Material.Air then
		local moving = root.AssemblyLinearVelocity
		velocity = Vector3.new(moving.X, 0, moving.Z) -- in the air it keeps what it had
	else
		local speed = velocity.Magnitude
		if speed < 0.05 then
			velocity = Vector3.zero
		else
			local loss = math.max(speed, Config.StopSpeed) * Config.Friction * dt
			velocity *= math.max(speed - loss, 0) / speed
		end
		local braking = false
		if brake and wish.Magnitude < 0.05 and velocity.Magnitude > 1.5 then
			wish = -velocity.Unit -- a counter-strafe: tapping the opposite key stops it far quicker than letting go
			braking = true
		end
		local before = velocity
		if wish.Magnitude >= 0.05 then
			local limit = if brain.crouch then Config.CrouchSpeed elseif brain.walk then Config.WalkSpeed else Config.RunSpeed
			if brain.aim then
				limit = math.min(limit, brain.aimWalk or limit) -- aiming slows it like anyone
			end
			if workspace:GetServerTimeNow() < ((root:GetAttribute("SlowUntil") or 0) :: number) then
				limit *= (root:GetAttribute("SlowScale") or 1) :: number
			end
			if now < (brain.hitUntil or 0) then
				limit *= Config.HitSlow
			end
			local target = limit * wish.Magnitude
			local push = if brain.crouch then Config.SlowAccelerate * math.max(target, Config.StopSpeed) else Config.Accelerate * target
			local direction = wish.Unit
			local missing = target - velocity:Dot(direction)
			if missing > 0 then
				velocity += direction * math.min(push * dt, missing)
			end
			-- sideways speed is steered out, or a bot going at something only swings past it and circles
			local along = direction * velocity:Dot(direction)
			velocity = along + (velocity - along) * math.max(1 - dt * 10, 0)
		end
		if braking and velocity:Dot(before) <= 0 then
			velocity = Vector3.zero -- stopped: the tap ends here, or it would speed off the other way
		end
	end
	brain.velocity = velocity
	local speed = velocity.Magnitude
	humanoid.WalkSpeed = speed
	humanoid:Move(if speed > 0.05 then velocity.Unit else Vector3.zero, false)
end

local function move(brain: Brain, dt: number)
	local humanoid, root = brain.humanoid, brain.root
	brain.moveDir = nil
	if brain.strafe and not brain.halt then
		drive(brain, brain.strafe, dt)
		brain.moveDir = nil
		return
	end
	local goal = brain.goal
	if brain.halt or brain.stopped or not goal or brain.arrived then
		drive(brain, Vector3.zero, dt, brain.halt)
		return
	end
	-- there, as of now, not as of the last decision (it would run past and come back, round and round)
	local distance = flat(goal - root.Position).Magnitude
	if distance <= brain.tolerance then
		brain.arrived = true
		drive(brain, Vector3.zero, dt)
		return
	end
	-- not getting any closer, whatever it is doing: a new path, and near enough counts as there
	local clock = os.clock()
	if not brain.progressAt or brain.progressGoal ~= goal then
		brain.progressAt, brain.progressBest, brain.progressGoal = clock + 3, distance, goal
	elseif distance < brain.progressBest - 2 then
		brain.progressAt, brain.progressBest = clock + 3, distance
	elseif clock >= brain.progressAt then
		brain.progressAt, brain.progressBest = clock + 3, distance
		if distance < brain.tolerance + 6 then
			brain.arrived = true
			drive(brain, Vector3.zero, dt)
			return
		end
		brain.repathAt = 0
		requestPath(brain, goal)
	end
	local target = goal
	local waypoints = brain.waypoints
	if waypoints then
		local waypoint = waypoints[brain.waypoint]
		-- a waypoint counts as reached from further away the faster it goes: it can't turn on the spot
		local reach = math.max(2.4, (brain.velocity or Vector3.zero).Magnitude * 0.2)
		while waypoint and flat(waypoint.Position - root.Position).Magnitude < reach do
			brain.waypoint += 1
			waypoint = waypoints[brain.waypoint]
		end
		if waypoint then
			target = waypoint.Position
			-- everyone is sent the same way, so each keeps to its own lane beside the path rather than
			-- all treading in one line; only where there is room, and never at the very end
			local lane = brain.lane or 0
			local left = flat(goal - root.Position).Magnitude
			if lane ~= 0 and left > 10 and waypoint.Action ~= Enum.PathWaypointAction.Jump then
				local along = flat(target - root.Position)
				if along.Magnitude > 1 then
					local side = Vector3.new(-along.Unit.Z, 0, along.Unit.X)
					local scale = math.min(1, left / 25) -- closing in on the goal, back to the middle
					local shifted = target + side * lane * scale
					local params = brain.params
					local eye = root.Position + Vector3.yAxis
					if
						not workspace:Raycast(eye, shifted + Vector3.yAxis - eye, params)
						and workspace:Raycast(shifted + Vector3.yAxis * 2, Vector3.new(0, -6, 0), params)
					then
						target = shifted
					end
				end
			end
		end
	end
	local way = flat(target - root.Position)
	if way.Magnitude < 0.2 then
		drive(brain, Vector3.zero, dt)
		return
	end
	drive(brain, way.Unit, dt)
	brain.moveDir = way.Unit
	local now = os.clock()
	if now >= brain.stuckCheck then
		if (root.Position - brain.stuckFrom).Magnitude < 1.5 then
			humanoid.Jump = true -- over whatever it is caught on, then a new path
			brain.repathAt = 0
			requestPath(brain, goal)
		end
		brain.stuckFrom = root.Position
		brain.stuckCheck = now + 1.2
	end
end

---------------------------------------------------------------------
-- Weapons
---------------------------------------------------------------------
local function toolsOf(bot: any): { Tool }
	local list = {}
	for _, place in { bot:FindFirstChildOfClass("Backpack"), bot.Character } do
		for _, tool in if place then place:GetChildren() else {} do
			if tool:IsA("Tool") then
				table.insert(list, tool)
			end
		end
	end
	return list
end

local function gunsOf(bot: any): (Tool?, Tool?)
	local main, sidearm = nil, nil
	for _, tool in toolsOf(bot) do
		local cfg = CollectionService:HasTag(tool, "Gun") and GunStats.of(tool)
		if cfg then
			if cfg.Slot == "Sidearm" then
				sidearm = tool
			else
				main = tool
			end
		end
	end
	return main, sidearm
end

local function rounds(tool: Tool): number
	return ((tool:GetAttribute("Ammo") or 0) :: number) + ((tool:GetAttribute("Reserve") or 0) :: number)
end

local function equipBest(brain: Brain)
	local now = os.clock()
	if now < brain.busyUntil or now < (brain.equipAt or 0) then
		return
	end
	local main, sidearm = gunsOf(brain.bot)
	local want = if main and rounds(main) > 0 then main else sidearm or main
	local held = brain.character:FindFirstChildOfClass("Tool")
	if want and held ~= want then
		if held and held:GetAttribute("Reloading") then
			return -- not in the middle of a reload
		end
		brain.humanoid:EquipTool(want)
		brain.equipAt = now + 1 -- never more than one switch a second, whatever is asking
	end
end

local function heldGun(brain: Brain): (Tool?, any)
	local tool = brain.character and brain.character:FindFirstChildOfClass("Tool")
	local cfg = tool and CollectionService:HasTag(tool, "Gun") and GunStats.of(tool)
	if not tool or not cfg then
		return nil, nil
	end
	return tool, cfg
end

local function weapons(brain: Brain, now: number)
	equipBest(brain)
	local tool, cfg = heldGun(brain)
	if not tool or tool:GetAttribute("Reloading") then
		return
	end
	local ammo = (tool:GetAttribute("Ammo") or 0) :: number
	local reserve = (tool:GetAttribute("Reserve") or 0) :: number
	local quiet = not brain.target and not brain.spray and now - (brain.lastSawEnemy or 0) > 1.5
	if reserve > 0 and (ammo <= 0 or (quiet and ammo < cfg.MagSize * 0.5)) then
		GunService:reload(brain.bot)
	end
end

-- One shot along `direction`, unless a teammate other than `target` is in the way. Whether it was fired.
local function pull(brain: Brain, cfg: any, origin: Vector3, direction: Vector3, distance: number, now: number, target: any): boolean
	local hit = workspace:Raycast(origin, direction * math.min(distance + 5, 600), brain.params)
	local blocker = hit and Roster.fromCharacter(hit.Instance:FindFirstAncestorOfClass("Model"))
	if blocker and blocker ~= target and TeamService:areTeammates(brain.bot, blocker) then
		return false
	end
	GunService:fire(brain.bot, origin, direction)
	brain.burst += 1
	brain.lastShot = now
	local burst = cfg.Burst or 1
	local each = (cfg.FireInterval + (burst - 1) * (cfg.BurstInterval or 0)) / burst
	brain.nextShot = now + each * 1.02
	return true
end

-- Fires at its target when it has reacted, is turned onto them and has a gun ready.
local function shoot(brain: Brain, now: number)
	local target, level = brain.target, brain.level
	if not target or not brain.aimPoint or now < (brain.reactAt or 0) or now < brain.nextShot or now < brain.busyUntil then
		return
	end
	if brain.holdFire or (brain.aimOff or 0) > math.rad(level.fireCone) then
		return
	end
	local tool, cfg = heldGun(brain)
	if not tool or tool:GetAttribute("Reloading") or ((tool:GetAttribute("Ammo") or 0) :: number) <= 0 then
		return
	end
	-- the ones that counter-strafe wait until they have stopped: shots on the move go wide
	if level.counterStrafe and flat(brain.root.AssemblyLinearVelocity).Magnitude > MovementConfig.RunSpeed * 0.28 then
		return
	end
	local origin = brain.head.Position
	local toTarget = brain.aimPoint - origin
	local distance = toTarget.Magnitude
	if now - brain.lastShot > 0.45 then
		brain.burst = 0 -- the spray has settled
	end
	local speed = flat(brain.root.AssemblyLinearVelocity).Magnitude
	local error = level.aimError * 0.5 + (if brain.aiming and now - (brain.aimingSince or now) > 0.25 then cfg.AimSpread or 0 else cfg.HipSpread or 0) + math.min(brain.burst, 8) * 0.35 * level.spray
	if speed > MovementConfig.RunSpeed * 0.3 then
		error += (cfg.MoveSpread or 3) * speed / MovementConfig.RunSpeed
	end
	if brain.humanoid.FloorMaterial == Enum.Material.Air then
		error += (cfg.JumpSpread or 10) * 0.5
	end
	-- shots go where the crosshair is, which only comes onto them after it has swung round
	local aimPitch = brain.aimPitch or 0
	local looking = Vector3.new(-math.sin(brain.yaw) * math.cos(aimPitch), math.sin(aimPitch), -math.cos(brain.yaw) * math.cos(aimPitch))
	local direction = cone(looking, math.rad(error))
	if not pull(brain, cfg, origin, direction, distance, now, target.who) then
		return -- never into a teammate's back
	end
	-- at range it taps and bursts rather than holding the trigger down
	if distance > 45 and brain.burst >= level.burst then
		brain.nextShot = now + rng:NextNumber(0.3, 0.5)
	end
end

-- A teammate pinged some cover: shoots that spot for a while, first going to where it can see it if it can't.
-- Whether it is busy with that. An enemy in sight comes first, and ends it.
local SPRAY_TIME = 3 -- seconds of shooting
local SPRAY_WAIT = 8 -- and at most this long to get to where it can
local function spray(brain: Brain, now: number): boolean
	local order = brain.spray
	if not order then
		return false
	end
	if brain.target or now > (if order.started then order.started + SPRAY_TIME else order.expires) then
		brain.spray = nil
		return false
	end
	local from = brain.head.Position
	local hit = CoverBreak.raycast(from, order.position - from, brain.params) -- through holes already made too
	if order.started or not hit or (hit.Position - order.position).Magnitude < 3 then
		go(brain, nil)
		brain.stopped = true
		brain.look = order.position
		order.ready = true
	else
		go(brain, order.position, 4)
		order.ready = false
	end
	return true
end

-- Every frame: the shooting part of that.
local function sprayShots(brain: Brain, now: number)
	local order = brain.spray
	if not order or not order.ready or brain.target or now < brain.nextShot or now < brain.busyUntil then
		return
	end
	if (brain.aimOff or 0) > math.rad(6) then
		return -- still turning to it
	end
	local tool, cfg = heldGun(brain)
	if not tool or tool:GetAttribute("Reloading") or ((tool:GetAttribute("Ammo") or 0) :: number) <= 0 then
		return
	end
	local origin = brain.head.Position
	local offset = order.position - origin
	if offset.Magnitude < 0.5 then
		return
	end
	order.started = order.started or now
	pull(brain, cfg, origin, cone(offset.Unit, math.rad(2)), offset.Magnitude, now, nil)
end

-- What a main gun is worth to a bot: its price in the shop. Ones that aren't sold count as a middling rifle.
local PRICES: { [string]: number } = {}
for _, agent in Agents.All :: { [string]: any } do
	for _, entry in agent.Guns do
		PRICES[entry.Gun] = entry.Price or 0
	end
end
local UNSOLD = 700
local BETTER = 100 -- credits more that a gun on the ground has to be worth to swap for it
local LOOT_REACH = 30 -- studs it goes for a gun when it has no main one
local SWAP_REACH = 20 -- and to swap for a better one
local LOOT_TIME = 6 -- seconds it tries to get to one before forgetting about it

local function worth(gun: string): number
	return PRICES[gun] or UNSOLD
end

-- Goes for a gun on the ground nearby: any main one when it has none (or no bullets for it), else a better one.
-- Whether it is on its way to one.
local function scavenge(brain: Brain, now: number): boolean
	local main = gunsOf(brain.bot)
	local armed = main ~= nil and rounds(main) > 0
	if brain.target or now < (brain.lootAt or 0) then
		if armed then
			brain.loot = nil -- a fight comes before a better gun
		end
		return brain.loot ~= nil
	end
	local mine = if armed and main then worth(main:GetAttribute("GunType") :: string) + BETTER else -1
	local items, reach = InventoryService:onGround()
	local best, bestDistance = nil, if armed then SWAP_REACH else LOOT_REACH
	local skip = brain.lootSkip
	for _, model in items do
		local part = model:IsA("Model") and model.PrimaryPart
		local gun = model:GetAttribute("GunType")
		local cfg = gun and GunConfig[gun]
		-- only one with bullets in it: picking up an empty one drops what it holds, which it would then pick
		-- up again, over and over, each time equipping it
		local bullets = ((model:GetAttribute("Ammo") or 0) :: number) + ((model:GetAttribute("Reserve") or 0) :: number)
		-- and to give up a gun that works, at least a magazine
		local enough = cfg and bullets >= (if armed then cfg.MagSize else 1)
		if part and cfg and cfg.Slot == "Main" and enough and worth(gun) >= mine and not (skip and skip[model]) then
			local offset = part.Position - brain.root.Position
			local distance = offset.Magnitude
			if distance < bestDistance and math.abs(offset.Y) < 10 then -- not on another floor
				best, bestDistance = model, distance
			end
		end
	end
	if best and best ~= brain.loot then
		brain.lootSince = now
	elseif best and now - (brain.lootSince or now) > LOOT_TIME then
		-- can't get to it: never mind that one
		brain.lootSkip = skip or setmetatable({}, { __mode = "k" })
		brain.lootSkip[best] = true
		best = nil
	end
	brain.loot = best
	if not best then
		brain.lootAt = now + 1.5
		return false
	end
	if bestDistance < reach - 1 then
		InventoryService:pickup(brain.bot, best)
		brain.loot = nil
		brain.lootAt = now + 4 -- once in a while, not again and again
		return false
	end
	go(brain, (best.PrimaryPart :: BasePart).Position, 1)
	return true
end

---------------------------------------------------------------------
-- Abilities and gadgets
---------------------------------------------------------------------
local function abilityReady(bot: any, key: string): string?
	local name = bot:GetAttribute("Ability" .. key)
	if type(name) ~= "string" then
		return nil
	end
	local charged = ((bot:GetAttribute("Charges" .. key) or 0) :: number) > 0
	local cooled = workspace:GetServerTimeNow() >= ((bot:GetAttribute("Cooldown" .. key) or 0) :: number)
	if (charged or bot:GetAttribute("Owned" .. key)) and cooled then
		return name
	end
	return nil
end

-- Uses an ability of one of `uses` (see ABILITY_USE) toward `point`. Whether it did.
local function useAbility(brain: Brain, uses: { [string]: boolean }, point: Vector3): boolean
	local now = os.clock()
	if now < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	local bot = brain.bot
	for _, key in { "Q", "E" } do
		local name = abilityReady(bot, key)
		local use = name and ABILITY_USE[name]
		if not name or not use or not uses[use] then
			continue
		end
		brain.abilityAt = now + 6
		brain.busyUntil = now + (if name == "Scan" then 2 elseif name == "FlameWall" then 1.6 else 0.9) -- the whole use
		task.spawn(function()
			AbilityService:cast(bot, key, "equip")
			task.wait(if name == "Scan" then 1.3 else 0.3)
			local _, _, _, head = living(bot)
			if not head then
				return
			end
			local origin = head.Position
			local way = point - origin
			local direction = if way.Magnitude > 0.1 then way.Unit else Vector3.new(-math.sin(brain.yaw), 0, -math.cos(brain.yaw))
			if name == "Crackers" then
				local spots = {}
				for _ = 1, 3 do
					table.insert(spots, point + Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(-7, 7)))
				end
				AbilityService:cast(bot, key, "use", nil, spots)
			elseif name == "Scan" then
				AbilityService:cast(bot, key, "use", origin, direction, 1.3)
			else
				AbilityService:cast(bot, key, "use", origin, direction)
			end
			if name == "FlameWall" then
				task.wait(0.8)
				AbilityService:cast(bot, key, "release")
			end
		end)
		return true
	end
	return false
end

-- Throws its grenade, smoke or flash toward `point` (only the kinds in `kinds`). Whether it did.
local function throwGadget(brain: Brain, kinds: { [string]: boolean }, point: Vector3): boolean
	local now = os.clock()
	if now < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	local bot = brain.bot
	local found, kind = nil, nil
	for _, tool in toolsOf(bot) do
		if tool:GetAttribute("Thrown") then
			continue
		end
		if CollectionService:HasTag(tool, "SmokeGrenade") then
			found, kind = tool, "Smoke"
		elseif CollectionService:HasTag(tool, "Grenade") then
			found, kind = tool, if tool:GetAttribute("Kind") == "Flash" then "Flash" else "Grenade"
		end
		if found then
			break
		end
	end
	if not found or not kind or not kinds[kind] then
		return false
	end
	brain.abilityAt = now + 5
	brain.busyUntil = now + 1.6
	task.spawn(function()
		local _, humanoid = living(bot)
		if not humanoid then
			return
		end
		humanoid:EquipTool(found :: Tool)
		task.wait(0.35)
		local _, _, _, head = living(bot)
		if not head then
			return
		end
		local way = point - head.Position
		local direction = (way + Vector3.yAxis * flat(way).Magnitude * 0.35).Unit
		if kind ~= "Smoke" then
			GrenadeService:cook(bot)
			task.wait(if kind == "Flash" then 0.1 else 0.5)
		end
		GrenadeService:throw(bot, direction)
		if kind == "Flash" then
			brain.lookAwayUntil = os.clock() + 1.4 -- its own flash would blind it too
			brain.lookAway = point
		end
		task.wait(0.3)
		brain.busyUntil = 0
		equipBest(brain)
	end)
	return true
end

---------------------------------------------------------------------
-- The bomber: a special event. A bot with a far weaker gun than the one it is facing, and a grenade, sometimes
-- gives up on shooting: it runs at them, pulls the pin once close enough for the fuse to run out as it reaches
-- them, and goes off holding it.
---------------------------------------------------------------------
local BOMBER_CHANCE = 0.03 -- each time it looks (every 2 seconds in a fight), when the odds suit: rare
local BOMBER_EVERY = 120 -- seconds before the same bot may do it again
local BOMBER_GLOBAL = 75 -- and before any bot may: never two at once, and not often
local lastBomber = -1e9
local BOMBER_GAP = 200 -- credits the enemy's gun has to be worth more than its own
local BOMBER_NEAR, BOMBER_FAR = 14, 80 -- studs away it starts from, at the least and the most
local BOMBER_REACH = 0.4 -- of what it could run in a fuse: the pin comes out this close

local function grenadeOf(bot: any): Tool?
	for _, tool in toolsOf(bot) do
		if CollectionService:HasTag(tool, "Grenade") and tool:GetAttribute("Kind") ~= "Flash" and not tool:GetAttribute("Thrown") then
			return tool
		end
	end
	return nil
end

-- What the best gun in the hands or pack of a character is worth.
local function gunWorth(character: Model): number
	local best = 0
	local who = Roster.fromCharacter(character)
	local list = if who then toolsOf(who) else character:GetChildren()
	for _, tool in list do
		local gunType = tool:IsA("Tool") and CollectionService:HasTag(tool, "Gun") and tool:GetAttribute("GunType")
		if gunType then
			best = math.max(best, worth(gunType))
		end
	end
	return best
end

local function considerBomber(brain: Brain, now: number)
	local target = brain.target
	if brain.bomber or not target or now < (brain.bomberAt or 0) or now - lastBomber < BOMBER_GLOBAL or GrenadeService:isLocked() then
		return
	end
	brain.bomberAt = now + 2
	local distance = flat(target.root.Position - brain.root.Position).Magnitude
	if distance < BOMBER_NEAR or distance > BOMBER_FAR or not grenadeOf(brain.bot) then
		return
	end
	if gunWorth(brain.character) + BOMBER_GAP > gunWorth(target.character) or rng:NextNumber() > BOMBER_CHANCE then
		return
	end
	brain.bomber = { expires = now + 10, position = target.root.Position, seen = now }
	brain.bomberAt = now + BOMBER_EVERY
	lastBomber = now
end

-- Every decision while charging. Whether it is, and has taken the decision over.
local function bomberRun(brain: Brain, now: number): boolean
	local run = brain.bomber
	if not run then
		return false
	end
	local target = brain.target
	if target then
		run.position, run.seen = target.root.Position, now
	end
	local over = now > run.expires
		or (not run.cookedAt and now - run.seen > 3)
		or (run.cookedAt ~= nil and now - run.cookedAt > GrenadeConfig.Fuse + 1.5)
	local grenade = grenadeOf(brain.bot)
	if over or (not grenade and not run.cookedAt) then
		brain.bomber = nil
		brain.busyUntil = 0
		brain.abilityAt = now + 5
		brain.character:SetAttribute("Bomber", nil)
		return false
	end
	brain.busyUntil = now + 0.5 -- nothing swaps it off the grenade
	brain.holdFire, brain.halt, brain.crouch, brain.walk = true, false, false, false
	go(brain, run.position, 1)
	brain.look = run.position + Vector3.yAxis * 1.5
	local held = brain.character:FindFirstChildOfClass("Tool")
	if not run.cookedAt then
		if grenade and held ~= grenade then
			brain.humanoid:EquipTool(grenade)
		elseif held and held == grenade and flat(run.position - brain.root.Position).Magnitude <= MovementConfig.RunSpeed * GrenadeConfig.Fuse * BOMBER_REACH then
			run.cookedAt = now
			GrenadeService:cook(brain.bot)
			brain.character:SetAttribute("Bomber", true) -- for effects and sounds to follow
		end
	end
	return true
end

-- Living enemies of a bot within `reach` of a point.
local function enemiesNear(bot: any, point: Vector3, reach: number): number
	local count = 0
	local side = sideOf(bot)
	for _, other in Roster.all() do
		local _, _, root = living(other)
		if root and sideOf(other) and sideOf(other) ~= side and (root.Position - point).Magnitude < reach then
			count += 1
		end
	end
	return count
end

-- The key (Q or E) of a ready ability called `name`, if it has one.
local function readyKey(bot: any, name: string): string?
	for _, key in { "Q", "E" } do
		if abilityReady(bot, key) == name then
			return key
		end
	end
	return nil
end

-- A gadget tool of this kind ("C4", "Drone") it hasn't used, if it has one.
local function gadgetTool(bot: any, kind: string): Tool?
	for _, tool in toolsOf(bot) do
		if CollectionService:HasTag(tool, "Gadget") and tool:GetAttribute("Kind") == kind and not tool:GetAttribute("Thrown") then
			return tool
		end
	end
	return nil
end

-- Voltage Rift: opens a way to a spot toward `point` (as far as it reaches) and goes through. Whether it did.
local function useRift(brain: Brain, point: Vector3): boolean
	local bot = brain.bot
	local key = readyKey(bot, "Rift")
	if not key or os.clock() < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	local feet = Aim.feet(brain.root, brain.humanoid)
	local way = flat(point - feet)
	local reach = math.min(way.Magnitude, AbilityConfig.Rift.Range - 6)
	if reach < 15 then
		return false
	end
	-- the furthest spot along the way that it may go to and can see
	local spot: Vector3? = nil
	for _, part in { 1, 0.8, 0.6, 0.45 } do
		local try = feet + way.Unit * reach * part
		local ok, _, landing = Aim.riftCheck(feet, try)
		if ok and landing and not workspace:Raycast(brain.head.Position, landing + Vector3.yAxis * 3 - brain.head.Position, brain.params) then
			spot = try
			break
		end
	end
	if not spot then
		return false
	end
	brain.abilityAt = os.clock() + 6
	brain.busyUntil = os.clock() + 1
	task.spawn(function()
		AbilityService:cast(bot, key, "equip")
		task.wait(0.3)
		AbilityService:cast(bot, key, "use", spot)
	end)
	return true
end

-- Dropcam: puts it up on a wall near by, then turns it toward `watch`. Whether it did.
local function placeCam(brain: Brain, watch: Vector3): boolean
	local bot = brain.bot
	local key = readyKey(bot, "Dropcam")
	if not key or os.clock() < brain.abilityAt then
		return false
	end
	local origin = brain.head.Position
	local first = flat(watch - origin)
	local ways = { if first.Magnitude > 0.1 then first.Unit else Vector3.zAxis }
	for i = 0, 7 do
		local angle = i * math.pi / 4
		table.insert(ways, Vector3.new(math.cos(angle), 0.15, math.sin(angle)).Unit)
	end
	local direction: Vector3? = nil
	for _, way in ways do
		if Aim.wall(origin, way, AbilityConfig.Dropcam.Reach) then
			direction = way
			break
		end
	end
	if not direction then
		return false
	end
	brain.abilityAt = os.clock() + 4
	brain.busyUntil = os.clock() + 0.8
	brain.camWatch = watch
	task.spawn(function()
		AbilityService:cast(bot, key, "equip")
		task.wait(0.3)
		local _, _, _, head = living(bot)
		if head then
			AbilityService:cast(bot, key, "use", head.Position, direction)
		end
	end)
	return true
end

-- Sends its drone off toward `goal`, along `route` where it has one. Whether it did.
local function sendDrone(brain: Brain, goal: Vector3, route: { Vector3 }?): boolean
	local bot = brain.bot
	local tool = gadgetTool(bot, "Drone")
	if not tool or os.clock() < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	brain.abilityAt = os.clock() + 10
	brain.busyUntil = os.clock() + 0.8
	brain.droneGoal, brain.droneRoute = goal, route
	task.spawn(function()
		brain.humanoid:EquipTool(tool)
		task.wait(0.3)
		local _, _, _, head = living(bot)
		if head then
			local way = flat(goal - head.Position)
			AbilityService:gadget(bot, head.Position, if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis)
		end
		task.wait(0.3)
		brain.busyUntil = 0
		equipBest(brain)
	end)
	return true
end

-- Throws its C4 toward `point`, to set off later. Whether it did.
local function throwC4(brain: Brain, point: Vector3): boolean
	local bot = brain.bot
	local tool = gadgetTool(bot, "C4")
	if not tool or os.clock() < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	brain.abilityAt = os.clock() + 4
	brain.busyUntil = os.clock() + 1
	task.spawn(function()
		brain.humanoid:EquipTool(tool)
		task.wait(0.3)
		local _, _, _, head = living(bot)
		if head then
			local way = point - head.Position
			AbilityService:gadget(bot, head.Position, (way + Vector3.yAxis * flat(way).Magnitude * 0.3).Unit)
		end
		task.wait(0.3)
		brain.busyUntil = 0
		equipBest(brain)
	end)
	return true
end

-- What it has left out in the world: its drone (steered, and blown up among enemies), its Dropcam (turned to
-- watch, and blown when someone walks under it) and its C4 (set off when enemies are by it). Whether it is
-- driving its drone, which takes all its attention.
local function devices(brain: Brain, now: number): boolean
	local bot = brain.bot
	local drone = AbilityService:droneOf(bot)
	if drone then
		local goal = brain.droneGoal or drone.Position
		local route = brain.droneRoute
		-- along the attackers' way in, a few points ahead of the closest one
		if route then
			local nearest, best = 1, math.huge
			for i, point in route do
				local distance = (point - drone.Position).Magnitude
				if distance < best then
					nearest, best = i, distance
				end
			end
			goal = route[math.min(nearest + 3, #route)]
		end
		local way = flat(goal - drone.Position)
		local direction = if way.Magnitude > 1 then way.Unit else Vector3.zero
		AbilityService:steer(bot, direction, if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis)
		if enemiesNear(bot, drone.Position, AbilityConfig.Drone.BlastReach - 2) > 0 or brain.target then
			AbilityService:blowDrone(bot)
		end
		return true
	end
	local camAt, mode = AgentAbilities.camOf(bot)
	if camAt then
		local key = readyKey(bot, "Dropcam") or (if bot:GetAttribute("AbilityE") == "Dropcam" then "E" else "Q")
		if mode == "mounted" and brain.camWatch then
			local way = flat(brain.camWatch - camAt)
			if way.Magnitude > 0.1 then
				AbilityService:drive(bot, math.atan2(-way.X, -way.Z))
			end
		end
		if not GrenadeService:isLocked() and enemiesNear(bot, camAt, 9) > 0 then
			AbilityService:cast(bot, key, "blow")
		end
	end
	local charge, tool = AbilityService:chargeOf(bot)
	if charge and tool and now >= brain.busyUntil and enemiesNear(bot, charge.Position, 10) > 0 then
		brain.busyUntil = now + 0.6
		task.spawn(function()
			brain.humanoid:EquipTool(tool)
			task.wait(0.15)
			local _, _, _, head = living(bot)
			if head then
				local way = charge.Position - head.Position
				AbilityService:gadget(bot, head.Position, if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis)
			end
			task.wait(0.2)
			brain.busyUntil = 0
			equipBest(brain)
		end)
	end
	return false
end

---------------------------------------------------------------------
-- What to do: the round's plans
---------------------------------------------------------------------
local function aliveOn(side: string): { any }
	local list = {}
	for _, who in Roster.all() do
		if sideOf(who) == side and living(who) then
			table.insert(list, who)
		end
	end
	return list
end

-- A spot from `options` nobody on the team has taken, and takes it.
local function claim(brain: Brain, side: string, options: { BotSpots.Spot }): BotSpots.Spot?
	local claims = intel[side].claims
	local free = {}
	for _, spot in options do
		local taken = false
		for owner, other in claims do
			if other == spot and owner ~= brain.bot and brains[owner] and living(owner) then
				taken = true
				break
			end
		end
		if not taken then
			table.insert(free, spot)
		end
	end
	local pick = free[rng:NextInteger(1, math.max(math.min(#free, 3), 1))] or options[rng:NextInteger(1, #options)]
	claims[brain.bot] = pick
	return pick
end

-- The attackers' plan this round: the site, and when they go in.
local function attackPlan(layout: BotSpots.Layout, now: number): { [string]: any }
	local info = intel.Attackers
	if info.plan then
		return info.plan
	end
	local level = difficulty()
	local site = layout.sites[rng:NextInteger(1, #layout.sites)]
	local plan = {
		site = site,
		executeAt = liveAt + rng:NextNumber(level.executeDelay.Min, level.executeDelay.Max),
		executing = false,
	}
	-- sometimes one of them lurks at another site, to catch defenders rotating
	if #layout.sites > 1 and rng:NextNumber() < level.lurkChance then
		local candidates = {}
		for bot, brain in brains do
			if sideOf(bot) == "Attackers" then
				table.insert(candidates, brain)
			end
		end
		local lurker = candidates[rng:NextInteger(1, math.max(#candidates, 1))]
		if lurker then
			local others = {}
			for _, other in layout.sites do
				if other ~= site then
					table.insert(others, other)
				end
			end
			lurker.lurk = others[rng:NextInteger(1, #others)]
		end
	end
	info.plan = plan
	return plan
end

-- The site where attackers have been seen most in the last few seconds, if any.
local function hottestSite(layout: BotSpots.Layout, now: number): BotSpots.Site?
	local counts: { [any]: number } = {}
	for character, sighting in intel.Defenders.seen do
		if now - sighting.time > 6 or not character.Parent then
			continue
		end
		for _, site in layout.sites do
			if (sighting.position - site.center).Magnitude < 45 or (sighting.position - site.choke).Magnitude < 25 then
				counts[site] = (counts[site] or 0) + 1
			end
		end
	end
	local best, most = nil, 0
	for site, count in counts do
		if count > most then
			best, most = site, count
		end
	end
	return best
end

-- The nearest living attacker to a point.
local function nearestAttacker(point: Vector3): any
	local best, bestDistance = nil, math.huge
	for _, who in aliveOn("Attackers") do
		local _, _, root = living(who)
		if root and (root.Position - point).Magnitude < bestDistance then
			best, bestDistance = who, (root.Position - point).Magnitude
		end
	end
	return best
end

-- Every bot is given a job for the round, by its side (brain.job; BotJob on its character):
--   Attackers: Planter (whoever has the bomb), Entry (first onto the site, ahead of the planter), Support
--	 (covers the planter while it plants) and Lurker (watches another site; see attackPlan).
--   Defenders: Anchor (holds its site), Rotator (waits back, and goes where the attackers show up) and
--	 Scout (forward at the choke, sets up a camera and a drone for early information).
-- Bots that turn up later in the round (replacements) just get the plainest job, Support or Anchor.
local function bySlot(side: string): { Brain }
	local list = {}
	for bot, brain in brains do
		if sideOf(bot) == side and living(bot) then
			table.insert(list, brain)
		end
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	return list
end

local function assignAttackers(bomb: { [string]: any })
	local others = {}
	for _, brain in bySlot("Attackers") do
		if brain.lurk then
			brain.job = "Lurker"
		elseif brain.bot ~= bomb.carrier then
			table.insert(others, brain)
		end
	end
	for index, brain in others do
		brain.job = if index <= math.ceil(#others / 2) then "Entry" else "Support"
	end
end

-- A site for a defender to go to, of its own choosing: one of the least covered so far, picked at random.
local function chooseSite(layout: BotSpots.Layout, taken: { [any]: number }): BotSpots.Site
	local fewest = math.huge
	for _, site in layout.sites do
		fewest = math.min(fewest, taken[site] or 0)
	end
	local options = {}
	for _, site in layout.sites do
		if (taken[site] or 0) == fewest then
			table.insert(options, site)
		end
	end
	local site = options[rng:NextInteger(1, #options)]
	taken[site] = (taken[site] or 0) + 1
	return site
end

local function assignDefenders(layout: BotSpots.Layout)
	local info = intel.Defenders
	local sites = layout.sites
	info.taken = {}
	for index, brain in bySlot("Defenders") do
		local job = "Anchor"
		local site = chooseSite(layout, info.taken)
		if index == #sites + 1 then
			job = "Rotator"
		elseif index == #sites + 2 then
			job = "Scout"
		end
		brain.job, brain.site, brain.spot = job, site, nil
	end
end

local function hold(brain: Brain, spot: BotSpots.Spot, crouch: boolean)
	go(brain, spot.position, 1.5)
	if brain.arrived then
		brain.stopped = true
		brain.look = spot.look
		brain.crouch = crouch
		brain.holdSince = brain.holdSince or os.clock()
	else
		brain.holdSince = nil
		brain.walk = flat(spot.position - brain.root.Position).Magnitude < 14 -- quietly into place
	end
end

local function attack(brain: Brain, now: number, layout: BotSpots.Layout, bomb: { [string]: any })
	local bot, level = brain.bot, brain.level
	local plan = attackPlan(layout, now)
	if not intel.Attackers.tasked then
		intel.Attackers.tasked = true
		assignAttackers(bomb)
	end
	-- a person on the team pinged where to plant: everyone goes there now
	local order = intel.Attackers.order
	if order and not order.taken then
		order.taken = true
		plan.site = order.site
		plan.executing = true
		plan.goneAt = now - ENTRY_LEAD -- no waiting for the entry
		for _, other in brains do
			if other.lurk == order.site then
				other.lurk = nil
			end
		end
	end
	local job = if bomb.carrier == bot then "Planter" else brain.job or "Support"
	brain.character:SetAttribute("BotJob", job)
	local site: BotSpots.Site = plan.site
	local root = brain.root
	local _, _, carrierRoot = living(bomb.carrier)
	if bomb.carrier and not Roster.isBot(bomb.carrier) and carrierRoot then
		site = BotSpots.nearestSite(carrierRoot.Position) or site -- a person has the bomb: back them up
	end
	if not plan.executing then
		local carrierClose = carrierRoot and (carrierRoot.Position - site.staging).Magnitude < 18
		if now >= plan.executeAt or carrierClose or bomb.phase == "planted" then
			plan.executing = true
			plan.goneAt = now
		end
	end

	if bomb.phase == "planted" then
		local postSite = BotSpots.nearestSite(bomb.position) or site
		if not brain.post or brain.postFor ~= postSite then
			local alone = #aliveOn("Attackers") == 1
			local options = if alone or brain.rat then postSite.corners else postSite.posts
			brain.post = claim(brain, "Attackers", options)
			brain.postFor = postSite
		end
		hold(brain, brain.post, level.crouchHold)
		brain.look = bomb.position + Vector3.yAxis
		if brain.arrived and not brain.postC4 then
			brain.postC4 = true
			throwC4(brain, bomb.position) -- set off when they come to defuse
		end
		-- someone defusing: throw everything at the bomb
		if bomb.user and sideOf(bomb.user) == "Defenders" and rng:NextNumber() < level.utility then
			if not useAbility(brain, { area = true, fight = true }, bomb.position) then
				throwGadget(brain, { Grenade = true }, bomb.position)
			end
		end
		return
	end

	if bomb.carrier == bot then
		local spot = Bomb.plantSpot(root.Position)
		-- where they pinged, if it can get there; after a while right by it, anywhere on the site will do
		local wanted = order and order.spot
		if wanted and bomb.user ~= bot then
			local away = flat(wanted - root.Position).Magnitude
			if away < 12 and not brain.target then
				order.nearSince = order.nearSince or now
			end
			if away > 2.5 and not (order.nearSince and now - order.nearSince > 5) then
				go(brain, wanted, 1.5)
				return
			end
		end
		if spot and not brain.target then
			brain.stopped = true
			brain.look = layout.defenderSpawn
			if bomb.user ~= bot then
				BombService:startUse(bot)
			end
			return
		end
		if not plan.executing then
			go(brain, site.staging, 4)
			if brain.arrived then
				brain.stopped = true
				brain.look = site.choke
			end
		elseif now - (plan.goneAt or now) < ENTRY_LEAD then
			-- the entry goes in first: the planter waits at the choke until they have cleared the site
			go(brain, site.choke, 3)
			if brain.arrived then
				brain.stopped = true
				brain.look = site.center + Vector3.yAxis * 1.5
			end
		else
			go(brain, site.center, 2)
		end
		return
	end

	if bomb.phase == "dropped" and nearestAttacker(bomb.position) == bot then
		go(brain, bomb.position, 1)
		return
	end

	if brain.lurk then
		hold(brain, { position = brain.lurk.staging, look = brain.lurk.choke + Vector3.yAxis * 3 }, false)
		brain.walk = true
		return
	end

	-- gathering at the staging point, then in with the carrier
	local offset = Vector3.new(math.cos(brain.slot * 1.7), 0, math.sin(brain.slot * 1.7)) * 4
	if not plan.executing then
		local gather = site.staging + offset
		if job == "Support" then -- a little behind the entry
			local back = flat(site.staging - site.choke)
			if back.Magnitude > 1 then
				gather += back.Unit * 6
			end
		end
		go(brain, gather, 3)
		if brain.arrived then
			brain.stopped = true
			brain.look = site.choke + Vector3.yAxis * 3
			-- a look ahead before going in
			if not brain.droned and rng:NextNumber() < level.utility then
				brain.droned = true
				sendDrone(brain, site.center, site.route)
			end
		end
		return
	end
	-- straight onto the site through a rift
	if not brain.rifted and (root.Position - site.center).Magnitude < 85 and rng:NextNumber() < level.utility then
		brain.rifted = true
		useRift(brain, site.center)
	end
	-- going in: walls and smokes onto the site as they reach the choke
	if not brain.executed and (root.Position - site.choke).Magnitude < 22 then
		brain.executed = true
		local onto = (site.holds[1] and site.holds[1].position) or site.center
		if rng:NextNumber() < level.utility then
			if not useAbility(brain, { wall = true, area = true, info = true }, onto) then
				throwGadget(brain, { Smoke = true, Flash = true }, onto)
			end
		end
	end
	if job == "Entry" and #site.holds > 0 then
		-- clears the places a defender would watch the choke from, and stays to hold the site
		local spot = site.holds[brain.slot % #site.holds + 1]
		go(brain, spot.position, 3)
		if brain.arrived then
			brain.stopped = true
			brain.look = site.center + Vector3.yAxis * 1.5
		end
	elseif job == "Support" and bomb.carrier ~= nil and bomb.user == bomb.carrier and #site.posts > 0 then
		-- the planter is planting: cover them, facing where the defenders come from
		if not brain.cover or brain.coverFor ~= site then
			brain.cover = claim(brain, "Attackers", site.posts)
			brain.coverFor = site
		end
		hold(brain, { position = brain.cover.position, look = site.choke + Vector3.yAxis * 3 }, level.crouchHold)
	elseif carrierRoot and bomb.carrier ~= bot then
		-- a step ahead of the carrier, toward the site, a little to one side
		local toward = flat(site.center - carrierRoot.Position)
		local ahead = carrierRoot.Position + (if toward.Magnitude > 1 then toward.Unit * 7 else Vector3.zero) + offset
		go(brain, ahead, 4)
	else
		go(brain, site.center + offset * 2, 4)
	end
end

-- Plans a way round for a defender to come up behind attackers at `site`: out through another site to their side of
-- the map, then in the way they came. Finding paths takes a moment, so it carries on with its job until then.
local FLANK_CLEARANCE = 18 -- studs the way round keeps from where they go in
local function planFlank(brain: Brain, layout: BotSpots.Layout, site: BotSpots.Site)
	local others = {}
	for _, other in layout.sites do
		if other ~= site then
			table.insert(others, other)
		end
	end
	if #others == 0 then
		return
	end
	-- through any other site, in a random order; by its staging point if that works, else by the attackers' spawn
	rng:Shuffle(others)
	local ways: { { Vector3 } } = {}
	for _, through in others do
		table.insert(ways, { through.center, through.choke, through.staging, site.staging, site.choke })
		table.insert(ways, { through.center, through.choke, layout.attackerSpawn, site.staging, site.choke })
	end
	local character, info = brain.character, intel.Defenders
	brain.planningFlank = true
	local from = brain.root.Position
	local function keepsClear(points: { Vector3 }): boolean
		for i = 1, 4 do -- the last leg is meant to go there
			local start = if i == 1 then from else points[i - 1]
			local leg = BotSpots.route(start, points[i])
			if not leg then
				return false
			end
			-- it may be holding close to there already: then it only mustn't go closer
			local clearance = math.min(FLANK_CLEARANCE, (start - site.choke).Magnitude - 4)
			for _, point in leg do
				if (point - site.choke).Magnitude < clearance then
					return false -- straight through them is no flank
				end
			end
		end
		return true
	end
	task.spawn(function()
		local points: { Vector3 }? = nil
		for _, way in ways do
			if keepsClear(way) then
				points = way
				break
			end
		end
		-- the round may be over by now
		if brain.character ~= character or intel.Defenders ~= info then
			return
		end
		brain.planningFlank = false
		if points and not brain.rat then
			brain.flank = { site = site, points = points, index = 1 }
			info.claims[brain.bot] = nil -- someone else can have its spot
			brain.spot = nil
		end
	end)
end

-- Once a round each defender may choose to flank: when attackers show up, or after a while with no sign of them. At
-- most two at a time, and never so many that fewer than two are left.
local function considerFlank(brain: Brain, now: number, layout: BotSpots.Layout, hot: BotSpots.Site?)
	brain.flankAt = brain.flankAt or now + rng:NextNumber(12, 30)
	if brain.flankDecided or brain.rat or brain.target or (not hot and now < brain.flankAt) then
		return
	end
	brain.flankDecided = true
	-- the rotator is the freest to leave, an anchor the least
	local chance = brain.level.flankChance * (if brain.job == "Rotator" then 1.4 elseif brain.job == "Anchor" then 0.7 else 1)
	if rng:NextNumber() >= chance then
		return
	end
	local away = 0
	for _, other in brains do
		if (other.flank or other.planningFlank) and sideOf(other.bot) == "Defenders" and living(other.bot) then
			away += 1
		end
	end
	if away >= 2 or #aliveOn("Defenders") - away - 1 < 2 then
		return
	end
	planFlank(brain, layout, hot or layout.sites[rng:NextInteger(1, #layout.sites)])
end

-- Goes along its way round. Whether it is still on it.
local function flank(brain: Brain, hot: BotSpots.Site?): boolean
	local plan = brain.flank
	if not plan then
		return false
	end
	if hot and hot ~= plan.site then
		brain.flank = nil -- they are somewhere else: back to defending, there
		brain.site = hot
		return false
	end
	go(brain, plan.points[plan.index], 5)
	if brain.arrived then
		plan.index += 1
		if plan.index > #plan.points then
			brain.flank = nil
			brain.site = plan.site
			return false
		end
		go(brain, plan.points[plan.index], 5)
	end
	brain.character:SetAttribute("BotJob", "Flanker")
	brain.walk = plan.index >= 4 and flat(plan.site.choke - brain.root.Position).Magnitude < 45 -- quietly, once behind them
	return true
end

local function defend(brain: Brain, now: number, layout: BotSpots.Layout, bomb: { [string]: any })
	local bot, level = brain.bot, brain.level
	local info = intel.Defenders
	local root = brain.root
	if bomb.phase == "planted" then
		brain.flank = nil
		local left = bomb.explodeAt - now
		local defusing = bomb.user == bot
		if not defusing and left < BombConfig.DefuseTime + 0.5 then
			go(brain, layout.defenderSpawn, 4) -- no time to defuse: save itself
			return
		end
		local distance = (bomb.position - root.Position).Magnitude
		local clear = not brain.target and now - (brain.lastSawEnemy or 0) > 1.2
		if distance < BombConfig.DefuseRange - 1.5 and (clear or defusing) then
			brain.stopped = true
			brain.look = bomb.position
			if not defusing then
				if bomb.user == nil then
					BombService:startUse(bot)
					brain.defuseStart = now
				end
			elseif brain.target and now - (brain.defuseStart or now) < BombConfig.DefuseTime - 1.5 then
				BombService:stopUse(bot) -- too early to risk it: fight first
			end
			-- nearly done: keep at it however bad it looks
			brain.holdFire = defusing and now - (brain.defuseStart or now) > BombConfig.DefuseTime - 1.5
			return
		end
		go(brain, bomb.position, 2)
		if distance > 30 and not brain.rifted and rng:NextNumber() < level.utility then
			brain.rifted = true
			useRift(brain, bomb.position)
		end
		if distance < 40 and not brain.retakeUsed and rng:NextNumber() < level.utility then
			brain.retakeUsed = true
			if not useAbility(brain, { area = true, wall = true, info = true }, bomb.position) then
				throwGadget(brain, { Smoke = true, Flash = true, Grenade = true }, bomb.position)
			end
		end
		return
	end

	-- the last one alive against several may hide instead
	if not brain.ratDecided and #aliveOn("Defenders") == 1 and #aliveOn("Attackers") >= 2 then
		brain.ratDecided = true
		if rng:NextNumber() < level.lastRat then
			brain.rat = true
			brain.spot = nil
			brain.flank = nil
		end
	end

	if not info.tasked then
		info.tasked = true
		assignDefenders(layout)
	end
	local job = brain.job or "Anchor"
	brain.character:SetAttribute("BotJob", job)
	if not brain.site then
		info.taken = info.taken or {}
		brain.site = chooseSite(layout, info.taken)
	end
	-- rotating to where the attackers are
	local hot = hottestSite(layout, now)
	considerFlank(brain, now, layout, hot)
	if flank(brain, hot) then
		return
	end
	if hot and hot ~= brain.site and not brain.rat then
		-- the rotator is quick to go, an anchor stays unless it is clear the site is not where they come
		local delay = level.rotateDelay * (if job == "Rotator" then 0.2 elseif job == "Anchor" then 2.5 else 1)
		brain.rotateWhen = brain.rotateWhen or now + delay
		if now >= brain.rotateWhen then
			brain.site = hot
			brain.spot = nil
			brain.rotateWhen = nil
		end
	else
		brain.rotateWhen = nil
	end
	local site: BotSpots.Site = brain.site
	if not brain.spot or brain.spotFor ~= site then
		local options = site.holds
		if brain.rat then
			options = site.corners
		elseif job == "Rotator" and #site.holds > 1 then
			options = { site.holds[#site.holds], site.holds[#site.holds - 1] } -- back, with room to move
		elseif job == "Scout" then
			options = { site.holds[1] } -- forward
		end
		brain.spot = claim(brain, "Defenders", options)
		brain.spotFor = site
		brain.holdSince = nil
	end
	hold(brain, brain.spot, brain.rat or level.crouchHold)
	-- after a long quiet hold, a better player moves to another angle
	if level.reposition and brain.holdSince and now - brain.holdSince > 22 and now - (brain.lastSawEnemy or 0) > 22 then
		brain.spot = nil
	end
	-- a camera and a charge on the way in, once in place
	-- (one thing at a time: each waits for the last to be done)
	if brain.arrived and not brain.setUp then
		brain.setUp = {}
	end
	local setUp = brain.setUp
	if brain.arrived and type(setUp) == "table" and now >= brain.busyUntil and now >= brain.abilityAt then
		local effort = if job == "Scout" then 1 else level.utility -- the scout always sets up
		if not setUp.cam then
			setUp.cam = true
			if rng:NextNumber() < effort then
				placeCam(brain, site.choke)
			end
		elseif not setUp.c4 then
			setUp.c4 = true
			throwC4(brain, site.choke)
		elseif not setUp.drone then
			setUp.drone = true
			-- a look out the way the attackers come
			if rng:NextNumber() < effort and site.route then
				local outward = {}
				for i = #site.route, 1, -1 do
					table.insert(outward, site.route[i])
				end
				sendDrone(brain, site.staging, outward)
			end
		end
	end
	-- attackers at its choke: slow them down
	if brain.arrived and not brain.defenseUsed then
		for _, sighting in info.seen do
			if now - sighting.time < 2 and (sighting.position - site.choke).Magnitude < 22 then
				brain.defenseUsed = true
				if rng:NextNumber() < level.utility then
					if not useAbility(brain, { area = true, wall = true, info = true }, site.choke) then
						throwGadget(brain, { Grenade = true, Flash = true, Smoke = true }, site.choke)
					end
				end
				break
			end
		end
	end
end

-- In a gunfight: aim, and move the way its level does.
-- Practice: somewhere to go next, picked from the places the map's layout knows (holds, corners, posts, sites).
local function roamGoal(brain: Brain): Vector3?
	local layout = BotSpots.get()
	if not layout then
		return nil
	end
	local places: { Vector3 } = { layout.attackerSpawn, layout.defenderSpawn }
	for _, site in layout.sites do
		table.insert(places, site.center)
		table.insert(places, site.choke)
		table.insert(places, site.staging)
		for _, list in { site.holds, site.corners, site.posts } do
			for _, spot in list do
				table.insert(places, spot.position)
			end
		end
	end
	return places[rng:NextInteger(1, #places)]
end

-- Practice: hunts. Goes where it last saw or heard someone, closes in on a target that is far, and otherwise wanders.
local function roam(brain: Brain, now: number)
	local level = brain.level
	local target = brain.target
	if target then
		local away = flat(target.root.Position - brain.root.Position).Magnitude
		if away > 35 then
			go(brain, target.root.Position, 25)
		else
			go(brain, nil)
		end
		return
	end
	if brain.lastSeen and now - brain.lastSeen.time < level.memory * 2 then
		go(brain, brain.lastSeen.position, 3)
		return
	end
	if brain.heardAt and now - brain.heardAt < 4 then
		go(brain, brain.heard, 6)
		return
	end
	if not brain.roam or brain.arrived or now > (brain.roamUntil or 0) then
		brain.roam = roamGoal(brain)
		brain.roamUntil = now + rng:NextNumber(12, 25)
	end
	go(brain, brain.roam, 3)
end

local function engage(brain: Brain, now: number)
	local target, level = brain.target, brain.level
	local aimPart = if brain.headAim then target.head else (target.character:FindFirstChild("UpperTorso") or target.root)
	local velocity = target.root.AssemblyLinearVelocity
	brain.aimPart = aimPart -- face() follows it from here, every frame
	brain.aimPoint = (aimPart :: BasePart).Position - velocity * level.trackLag
	local away = flat(target.root.Position - brain.root.Position)
	local distance = away.Magnitude
	brain.crouch = level.crouchSpray and distance > 35 and brain.burst >= 2
	-- in a fight: armor up, shock them, or heal when hurt
	if now >= brain.reactAt and rng:NextNumber() < level.utility * 0.08 then
		local uses = { fight = true, area = distance > 12 }
		if brain.humanoid.Health < 60 then
			uses.heal = true
		end
		if not useAbility(brain, uses, target.root.Position) and distance > 18 and distance < 60 then
			throwGadget(brain, { Grenade = true }, target.root.Position)
		end
	end
	considerBomber(brain, now)
end

-- Every frame in a gunfight, for the ones that counter-strafe: stop (a tap the other way) -> shoot while still
-- -> step aside (hard ones only) -> stop again. Stopped is what makes the shots accurate; moving is what makes
-- it hard to hit, so it never does both.
local function fight(brain: Brain, now: number)
	local target, level = brain.target, brain.level
	if not target or not level.counterStrafe then
		brain.fs = nil
		return
	end
	if now < brain.reactAt then
		return -- still taking it in: carries on as before
	end
	local root = brain.root
	local away = flat(target.root.Position - root.Position)
	local canStrafe = level.strafe and away.Magnitude > 10
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	local state = brain.fs
	if not state then
		state, brain.fsAt = "brake", now
	end
	if state == "brake" then
		if speed <= MovementConfig.RunSpeed * 0.22 or now - brain.fsAt > 0.3 then
			state, brain.fsAt, brain.fsFor = "shoot", now, rng:NextNumber(0.28, 0.5)
		end
	elseif state == "shoot" then
		local fired = brain.lastShot >= brain.fsAt
		local waited = now - brain.fsAt
		if canStrafe and ((waited >= brain.fsFor and fired) or waited > 1) then
			state, brain.fsAt, brain.fsFor = "strafe", now, rng:NextNumber(0.2, 0.42)
			if not brain.strafeSign or rng:NextNumber() < 0.7 then
				brain.strafeSign = -(brain.strafeSign or -1) -- usually the other way, so it isn't a pattern
			end
		end
	elseif state == "strafe" then
		if not canStrafe or now - brain.fsAt >= brain.fsFor then
			state, brain.fsAt = "brake", now
		end
	end
	brain.fs = state
	if state == "strafe" then
		local side = Vector3.new(-away.Unit.Z, 0, away.Unit.X) * brain.strafeSign
		if workspace:Raycast(root.Position + Vector3.yAxis, side * 3.5, brain.params) then
			brain.strafeSign = -brain.strafeSign -- a wall that way
			side = -side
		end
		brain.strafe, brain.halt, brain.crouch = side, false, false
	else
		brain.strafe, brain.halt = nil, true
	end
end

-- A noise at `origin` (a shot, an explosion) made by `who`: bots on the other side hear it if close enough, turn to
-- it, and some go and look. Bots on the thrower's own side take no notice.
local function hear(origin: Vector3, radius: number, who: any, loud: boolean)
	local side = who and sideOf(who)
	local now = os.clock()
	local curiosity = CURIOSITY[math.clamp(math.round(tonumber(FLAGS.AI_DIFFICULTY) or 2), 1, 3)]
	for bot, brain in brains do
		local _, _, root = living(bot)
		if root and bot ~= who and (not side or sideOf(bot) ~= side) and (root.Position - origin).Magnitude < radius then
			brain.heard, brain.heardAt = origin, now
			local character = who and who.Character
			local mine = sideOf(bot)
			if character and mine and not loud then
				intelOf(mine).seen[character] = { position = origin, time = now }
			end
			-- louder and closer is harder to ignore
			local near = 1 - (root.Position - origin).Magnitude / radius * 0.5
			if not brain.lead and rng:NextNumber() < curiosity * near * (if loud then 1.2 else 1) then
				brain.lead = { position = origin, expires = now + LEAD_TIME, arrived = nil }
			end
		end
	end
end

-- Aiming down sights at someone in sight who is far enough to be worth it (it slows it to the gun's aim walk
-- speed, like anyone), and creeping instead of running when it has reason to think someone is near and hasn't
-- seen them yet, so its steps don't give it away.
local ADS_FROM = 22 -- studs: closer than this it fires from the hip
local SNEAK_HEARD = 8 -- seconds after hearing or seeing someone that it still creeps
local SNEAK_LEAD = 45 -- studs from a noise it is going to look at, inside which it creeps
local function decidePace(brain: Brain, now: number, bomb: any)
	local tool, cfg = heldGun(brain)
	local target = brain.target
	local aim = false
	if target and tool and cfg and not brain.holdFire and not tool:GetAttribute("Reloading") and ((tool:GetAttribute("Ammo") or 0) :: number) > 0 then
		local distance = (target.root.Position - brain.root.Position).Magnitude
		aim = distance > ADS_FROM
	end
	brain.aim = aim
	brain.aimWalk = if aim and cfg then cfg.AimWalkSpeed else nil
	if aim ~= brain.aiming then
		brain.aiming = aim
		brain.aimingSince = now
		brain.character:SetAttribute("Aiming", aim)
	end
	if aim or brain.walk or brain.crouch or brain.target or brain.bomber then
		return
	end
	if bomb.phase == "planted" or brain.busyUntil > now or (brain.hurtAt and now - brain.hurtAt < 3) then
		return -- no time for it, or already found
	end
	local root = brain.root
	local suspects = (brain.heardAt and now - brain.heardAt < SNEAK_HEARD)
		or (brain.lastSawEnemy and now - brain.lastSawEnemy < SNEAK_HEARD)
		or (brain.lead and flat(brain.lead.position - root.Position).Magnitude < SNEAK_LEAD)
	if suspects then
		brain.walk = true
	end
end

local function think(brain: Brain, now: number)
	local bot = brain.bot
	local side = sideOf(bot)
	brain.halt, brain.strafe, brain.stopped, brain.walk, brain.crouch = false, nil, false, false, false
	brain.aim = false
	brain.look, brain.aimPoint, brain.holdFire = nil, nil, false
	if not side then
		go(brain, nil)
		return
	end
	local layout = BotSpots.get()
	if GrenadeService:isLocked() then -- the buy phase
		if not brain.bought then
			brain.bought = true
			if FLAGS.MATCHES_ENABLED then
				task.delay(rng:NextNumber(0.5, 3), function()
					if living(bot) then
						MatchService:botBuy(bot)
					end
				end)
			end
		end
		equipBest(brain)
		go(brain, nil)
		if layout then
			brain.look = (if side == "Attackers" then layout.defenderSpawn else layout.attackerSpawn) + Vector3.yAxis * 4
		end
		return
	end
	perceive(brain, now)
	local phase, position, carrier, explodeAt, user = BombService:status()
	local bomb = { phase = phase, position = position, carrier = carrier, explodeAt = explodeAt, user = user }
	if devices(brain, now) then
		brain.stopped, brain.holdFire = true, true -- driving its drone
		weapons(brain, now)
		return
	end
	if brain.bomber and bomberRun(brain, now) then
		return -- running at someone with the pin out
	end
	if bomb.user ~= bot and spray(brain, now) then
		weapons(brain, now)
		return
	end
	-- a noise it heard: goes to see what it was, unless it is busy with the bomb or has someone in sight
	local lead = brain.lead
	if lead then
		local busy = bomb.carrier == bot or bomb.user == bot
		if busy or brain.target or now > lead.expires then
			brain.lead = nil
		else
			local away = flat(lead.position - brain.root.Position).Magnitude
			if away < 7 then
				lead.arrived = lead.arrived or now
			end
			if lead.arrived and now - lead.arrived > 2 then
				brain.lead = nil
			else
				go(brain, lead.position, 5)
				brain.look = lead.position + Vector3.yAxis * 1.5
				weapons(brain, now)
				return
			end
		end
	end
	local looting = bomb.carrier ~= bot and bomb.user ~= bot and scavenge(brain, now)
	if isFfa() then
		if not looting then
			roam(brain, now)
		end
	elseif layout and not looting then
		if side == "Attackers" then
			attack(brain, now, layout, bomb)
		else
			defend(brain, now, layout, bomb)
		end
	end
	if brain.target then
		engage(brain, now)
	else
		brain.burst = 0
		-- where someone was last seen, or what hurt it or was heard, gets looked at
		local level = brain.level
		if brain.lastSeen and now - brain.lastSeen.time < level.memory then
			brain.look = brain.lastSeen.position + Vector3.yAxis * 1.5
			if level.counterStrafe and not brain.stopped then
				brain.halt = now - brain.lastSeen.time < level.memory * 0.5 -- holds the angle a moment
			end
		elseif brain.hurtAt and now - brain.hurtAt < 2 then
			brain.look = brain.hurtFrom
		elseif brain.heardAt and now - brain.heardAt < 2.5 and not (brain.stopped and level.crouchHold) then
			brain.look = brain.heard
		end
	end
	weapons(brain, now)
	decidePace(brain, now, bomb)
	if brain.crouched ~= brain.crouch then
		brain.crouched = brain.crouch
		brain.character:SetAttribute(CharacterPose.CrouchAttribute, brain.crouch)
	end
end

---------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------
-- How far off the crosshair drifts from where it is being held, in radians (yaw, pitch): a slow wander that is
-- wider the worse the bot's aim is, so it never sits dead on someone.
local function wobble(brain: Brain, level: any, now: number): (number, number)
	local seed = brain.wobbleSeed
	if not seed then
		seed = rng:NextNumber(0, 100)
		brain.wobbleSeed = seed
	end
	local amp = math.rad(level.aimError) * 0.4
	local yaw = amp * (math.sin(now * 1.3 + seed) + 0.5 * math.sin(now * 2.9 + seed * 1.7))
	local pitch = amp * 0.7 * (math.sin(now * 1 + seed * 2.3) + 0.5 * math.sin(now * 2.5 + seed * 0.9))
	return yaw, pitch
end

-- Turns one axis toward `error` radians away: speeds up and slows down smoothly, with no snap at either end, taking
-- about `time` seconds and never going faster than `cap`. Returns how far it turns in this step and its new speed.
local function ease(error: number, speed: number, time: number, cap: number, dt: number): (number, number)
	local omega = 2 / time
	local x = omega * dt
	local decay = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
	local left = -math.clamp(error, -cap * time, cap * time)
	local pull = (speed + omega * left) * dt
	return (left + pull) * decay - left, (speed - omega * pull) * decay
end

local function wrap(angle: number): number
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

local LOOK_TIME = 0.28 -- seconds to look round, when not at an enemy
local LOOK_SPEED = math.rad(360)

local function face(brain: Brain, dt: number, now: number)
	local root, level = brain.root, brain.level
	local target = brain.target
	if target and brain.aimPoint and brain.aimPart and brain.aimPart.Parent and target.root.Parent then
		-- every frame, not only when it thinks: following someone in steps makes the aim jerk
		brain.aimPoint = brain.aimPart.Position - target.root.AssemblyLinearVelocity * level.trackLag
	end
	-- it starts turning onto someone a little before it can shoot
	-- (already in a fight, it stays on whoever is in front of it instead of looking where it steps)
	local inFight = now - (brain.foughtAt or 0) < 1.5
	local fighting = brain.aimPoint ~= nil and (inFight or now >= (brain.reactAt or 0) - level.reaction * 0.5)
	local point = if fighting then brain.aimPoint else brain.look
	local time, cap = LOOK_TIME, LOOK_SPEED
	if fighting then
		time, cap = level.aimTime, math.rad(level.turnSpeed)
	end
	if now < brain.lookAwayUntil and brain.lookAway then
		point = root.Position * 2 - brain.lookAway -- turned away from its own flash, in a hurry
		fighting = false
		time, cap = 0.15, math.rad(600)
	end

	local yaw, pitch = nil, 0
	if point then
		local way = flat(point - root.Position)
		if way.Magnitude > 0.5 then
			yaw = math.atan2(-way.X, -way.Z)
		end
		pitch = math.clamp(math.atan2(point.Y - brain.head.Position.Y, math.max(way.Magnitude, 0.1)), -1.2, 1.2)
	elseif brain.moveDir then
		yaw = math.atan2(-brain.moveDir.X, -brain.moveDir.Z)
	end

	local aimPitch = brain.aimPitch or pitch
	if fighting and point and yaw then
		brain.foughtAt = now
		-- stepping side to side: its own movement is turned against as it happens, so it stays facing them. Only
		-- what they do has to be followed.
		local from = brain.facedFrom
		local before = if from and brain.sweepOf == target then flat(point - from) else Vector3.zero
		if before.Magnitude > 0.5 then
			local own = wrap(yaw - math.atan2(-before.X, -before.Z))
			brain.yaw += own
			if brain.sweepYaw then
				brain.sweepYaw += own -- not theirs
			end
		end
	end
	brain.facedFrom = root.Position
	local yawError = if yaw then wrap(yaw - brain.yaw) else 0
	local pitchError = pitch - aimPitch
	if fighting and yaw then
		-- how fast they cross its view, to follow them instead of always trailing: the better ones do it better
		local sweep = brain.sweep or 0
		if brain.sweepOf == target and brain.sweepYaw then
			local rate = math.clamp(wrap(yaw - brain.sweepYaw) / math.max(dt, 1e-3), -3, 3)
			sweep += (rate - sweep) * (1 - math.exp(-dt * 8))
		else
			sweep = 0
		end
		brain.sweep, brain.sweepYaw, brain.sweepOf = sweep, yaw, target
		local wobbleYaw, wobblePitch = wobble(brain, level, now)
		yawError += sweep * time * level.tracking + wobbleYaw
		pitchError += wobblePitch
	else
		brain.sweepOf = nil
	end
	local turned, tipped
	turned, brain.aimVelYaw = ease(yawError, brain.aimVelYaw or 0, time, cap, dt)
	tipped, brain.aimVelPitch = ease(pitchError, brain.aimVelPitch or 0, time, cap, dt)
	brain.yaw += turned
	aimPitch = math.clamp(aimPitch + tipped, -1.2, 1.2)
	brain.aimPitch = aimPitch
	if yaw then
		-- how far the crosshair is from them, not from where it is wandering to
		brain.aimOff = math.sqrt(wrap(yaw - brain.yaw) ^ 2 + (pitch - aimPitch) ^ 2)
	end
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, brain.yaw, 0)
	if math.abs(aimPitch - brain.pitch) > 0.03 then
		brain.pitch = aimPitch
		brain.character:SetAttribute(CharacterPose.Attribute, aimPitch)
	end
end

local function animate(brain: Brain)
	local tracks = brain.tracks
	local velocity = flat(brain.root.AssemblyLinearVelocity)
	local speed = velocity.Magnitude
	local moving = if brain.anim == "idle" or brain.anim == nil then speed > 2.5 else speed > 0.8 -- starts at 2.5, stops under 0.8
	local want = "idle"
	if brain.humanoid.FloorMaterial == Enum.Material.Air then
		want = "fall"
	elseif moving then -- stepping the way it goes, whichever way it faces; straight ahead, the walk at any speed
		want = "walk"
	end
	-- a bot that stutters between stopping and going (stopping to aim, then on again) holds its pose for a moment
	local now = os.clock()
	if brain.anim and brain.anim ~= want and brain.anim ~= "fall" and want ~= "fall" and now - (brain.animAt or 0) < 0.4 then
		want = brain.anim
	end
	local track = tracks[want]
	if brain.anim ~= want then
		brain.animAt = now
		local old = brain.anim and tracks[brain.anim]
		if old then
			old:Stop(0.2)
		end
		if track then
			track:Play(0.2)
		end
		brain.anim = want
	end
	if want == "walk" then
		brain.steps:update(velocity, brain.root.CFrame.LookVector)
	else
		brain.steps:stop()
	end
end

-- Finds out what a bot keeps redoing: when the same thing flips 4 times in 6 seconds (the gun in its hand,
-- reloading, planting or defusing, crouching), it warns once with what the bot was doing. Output reads
-- "BotService: BOT Ace keeps changing Held (Scout, Defenders): ..."
local WATCHED = { "Held", "Reloading", "BombUse", "Crouch" }
local function watchFlips(brain: Brain, now: number)
	local character = brain.character
	local tool = character:FindFirstChildOfClass("Tool")
	local seen = {
		Held = if tool then tool.Name else "",
		Reloading = if tool then tostring(tool:GetAttribute("Reloading")) else "",
		BombUse = tostring(character:GetAttribute(CharacterPose.BombCrouchAttribute)),
		Crouch = tostring(character:GetAttribute(CharacterPose.CrouchAttribute)),
	}
	local flips = brain.flips
	if not flips then
		flips = { last = seen, times = {}, warnAt = 0 }
		brain.flips = flips
	end
	for _, name in WATCHED do
		if seen[name] ~= flips.last[name] then
			local times = flips.times[name] or {}
			flips.times[name] = times
			table.insert(times, now)
			while #times > 0 and now - times[1] > 6 do
				table.remove(times, 1)
			end
			if #times >= 4 and now >= flips.warnAt then
				flips.warnAt = now + 10
				local phase, _, carrier, _, user = BombService:status()
				warn(
					`BotService: {brain.bot.Name} keeps changing {name} ({brain.job or "?"}, {sideOf(brain.bot)}): now {seen[name]}, `
						.. `bomb {phase}, carrier {carrier == brain.bot}, user {user == brain.bot}, target {brain.target ~= nil}, `
						.. `busy {brain.busyUntil > now}, arrived {brain.arrived}, stopped {brain.stopped}`
				)
			end
		end
	end
	flips.last = seen
end

local function step(brain: Brain, dt: number, now: number)
	local character, humanoid = living(brain.bot)
	if not character or not humanoid then
		if isFfa() then -- practice: out for a few seconds, then back in
			brain.deadAt = brain.deadAt or now
			if now - brain.deadAt >= RESPAWN_TIME then
				brain.deadAt = nil
				task.spawn(function()
					pcall(brain.bot.LoadCharacterAsync, brain.bot)
				end)
			end
		end
		return
	end
	brain.deadAt = nil
	if brain.character ~= character then
		bind(brain, character)
	end
	if now >= brain.nextThink then
		brain.nextThink = now + rng:NextNumber(TICK.Min, TICK.Max)
		think(brain, now)
	end
	fight(brain, now) -- every frame, so the stops and steps are timed finely
	watchFlips(brain, now)
	face(brain, dt, now)
	shoot(brain, now)
	sprayShots(brain, now)
	move(brain, dt)
	animate(brain)
end

-- A new round: plans, spots and purchases start over.
local function newRound()
	intel.Attackers = newIntel()
	intel.Defenders = newIntel()
	for _, brain in brains do
		brain.bought = false
		brain.site, brain.spot, brain.spotFor, brain.post, brain.postFor = nil, nil, nil, nil, nil
		brain.lurk, brain.job, brain.cover, brain.coverFor = nil, nil, nil, nil
		brain.executed, brain.defenseUsed, brain.retakeUsed = false, false, false
		brain.droned, brain.rifted, brain.setUp, brain.postC4 = false, false, nil, false
		brain.camWatch, brain.droneGoal, brain.droneRoute = nil, nil, nil
		brain.rat = rng:NextNumber() < brain.level.ratChance
		brain.lane = ((brain.slot % 5) - 2) * 2.6 + rng:NextNumber(-1.2, 1.2) -- studs to the side of the path
		brain.ratDecided = false
		brain.lastSeen, brain.lastSawEnemy, brain.hurtAt, brain.heardAt = nil, nil, nil, nil
		brain.loot, brain.lootAt, brain.lootSkip = nil, 0, nil
		brain.spray = nil
		brain.flank, brain.flankDecided, brain.flankAt, brain.planningFlank = nil, false, nil, false
	end
end

-- A player pinged somewhere (PingService).
local PING_REACH = 45 -- studs from the player that a bot takes notice of a ping on cover
local SITE_REACH = 50 -- and from the middle of a site that a ping means that site
local function pinged(player: Player, position: Vector3)
	local now = os.clock()
	local _, _, root = living(player)
	local side = sideOf(player)
	if not root or not side then
		return
	end
	local phase, _, carrier, _, user = BombService:status()

	-- on cover: the nearest bot shoots it (not the one with the bomb, it has a job to do)
	local map = CurrentMap.get()
	local cover = map and map:FindFirstChild("Cover")
	if cover and not GrenadeService:isLocked() then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { cover }
		if #workspace:GetPartBoundsInRadius(position, 0.3, params) > 0 then
			local best, nearest = nil, PING_REACH
			for bot, brain in brains do
				local _, _, botRoot = living(bot)
				if botRoot and brain.character and bot ~= carrier and bot ~= user and TeamService:areTeammates(player, bot) then
					local distance = (botRoot.Position - root.Position).Magnitude
					if distance < nearest then
						best, nearest = brain, distance
					end
				end
			end
			if best then
				best.spray = { position = position, expires = now + SPRAY_WAIT }
				return
			end
		end
	end

	-- on a site, with a bot carrying the bomb: plant there
	if side ~= "Attackers" or phase ~= "carried" or not carrier or not Roster.isBot(carrier) or user == carrier then
		return
	end
	local site = BotSpots.nearestSite(position)
	local spot = Bomb.plantSpot(position + Vector3.yAxis * 2.5)
	if site and (spot or flat(site.center - position).Magnitude < SITE_REACH) then
		intel.Attackers.order = { site = site, spot = spot }
	end
end

function BotService.init(_self)
	if not FLAGS.TEAMS_ENABLED and not isFfa() then
		return
	end
	Roster.spawn = spawnBot
	if isFfa() then
		-- practice: the bots come with the first player
		local filled = false
		local function first()
			if not filled then
				filled = true
				fill()
			end
		end
		Players.PlayerAdded:Connect(first)
		if #Players:GetPlayers() > 0 then
			first()
		end
	elseif FLAGS.MATCHES_ENABLED then
		MatchService.beforePlay = fill
		MatchService.afterPlay = clear
		MatchService.onJoined = makeRoom
		MatchService.onLeft = replace
	else
		local filled = false
		local function first()
			if not filled then
				filled = true
				fill()
			end
		end
		Players.PlayerAdded:Connect(first)
		if #Players:GetPlayers() > 0 then
			first()
		end
	end

	-- what each bot hears and feels
	GunService.onShot = function(shooter: any, origin: Vector3)
		hear(origin, HEARING, shooter, false)
	end
	PingService.onPing = pinged
	-- grenades, flashes and ability blasts
	GrenadeService.onBang = function(position: Vector3, thrower: any)
		hear(position, BANG_HEARING, thrower, true)
	end
	DamageService.onHurt = function(character: Model, from: Vector3)
		local brain = brains[Roster.fromCharacter(character)]
		if brain then
			brain.hurtFrom, brain.hurtAt = from, os.clock()
		end
	end

	local warned: { [any]: number } = {}
	RunService.Heartbeat:Connect(function(dt)
		local locked = GrenadeService:isLocked()
		if locked and not wasLocked then
			newRound()
		elseif wasLocked and not locked then
			liveAt = os.clock()
		end
		wasLocked = locked
		local now = os.clock()
		for bot, brain in brains do
			local ok, problem = pcall(step, brain, dt, now)
			if not ok and now >= (warned[bot] or 0) then
				warned[bot] = now + 5
				warn(`BotService: {bot.Name}: {problem}`)
			end
		end
	end)
end

return BotService
