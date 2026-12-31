-- With FLAGS.AI_ENABLED (and TEAMS_ENABLED), bots fill every slot people haven't taken: five a side, made as a
-- match starts and gone when it ends (or, without matches, from the first player on). To the other services a
-- bot is a player (Modules/Roster): it spawns, buys, carries the bomb, takes damage and earns credits the same way.
-- Here it is given a body and a mind. FLAGS.AI_DIFFICULTY (1 easy, 2 normal, 3 hard) sets how quickly it reacts,
-- how well it aims, how it moves in a fight and how much it uses its abilities (LEVELS).
--
-- What a bot does, each round:
--   buy phase: buys for the team's economy (MatchService.botBuy) while it gets into place (prepare): attackers wait at the
--     barrier on the way to the site they picked, defenders at the spot they will hold on theirs
--   attacking: the team picks a site. The carrier takes the bomb there and plants it; the rest gather at a
--     staging point on the way, go in together (with walls, smokes and the like) and stay by the carrier.
--     A dropped bomb is picked up by the nearest attacker. Sometimes one lurks at the other site. Some rounds all of them,
--     or a few, go through mid first and come onto the site from there (BotConfig.Mid). Once planted,
--     they share out the bomb, their backs and the other ways in, or push out (afterPlant).
--   defending: spread over the sites, and most rounds one or two in mid, each holds an angle on the way attackers come in.
--     When attackers are seen or there is a gunfight at another site, others rotate there after a moment, leaving someone
--     behind (rotation, BotConfig.Rotate). Some (more on hard, and the last one alive) hide in a
--     corner instead (rat tactics), or go round through another site to come up behind the attackers (a flank).
--     Once the bomb is down they gather outside the site, go in together, and one defuses while the rest cover (retake);
--     or run if there isn't time.
--   together: whoever is close to a teammate who is killed goes for the killer (trade), and attackers who lose people
--     going in for nothing pull out and try somewhere else (considerCallOff).
--   a teammate's ping (PingService): on cover, the nearest bot to them shoots that spot; on a site while a bot has
--     the bomb, it goes and plants there.
--   abilities: in each situation it weighs what it has by what that does and how well it would work from there (useFor).
--   pace: sneaks near enemies until it is found out, then runs (decidePace).
--   in a losing fight: gets behind something to reload or when badly hurt, or draws its sidearm (survive).
--   ears: shots and blasts (hear), and enemies running or landing near by (footsteps); walking is silent.
--   ziplines: rides one when that is quicker, or as a sneaky way round (zipWorth, BotZip); it shoots from it like anyone.
--   always: fights whoever it sees (not through smoke, not while flashed), turns to what shoots or hurts it,
--     reloads, swaps to its sidearm when out of ammo and picks up a better gun than its own off the ground nearby.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared.Held)
local Agents = require(Shared.Agents)
local Bomb = require(Shared.Bomb)
local CoverBreak = require(Shared.CoverBreak)
local CurrentMap = require(Shared.CurrentMap)
local BombConfig = require(Shared.BombConfig)
local RoundConfig = require(Shared.RoundConfig)
local CharacterCollider = require(Shared.CharacterCollider)
local CharacterPose = require(Shared.CharacterPose)
local FLAGS = require(Shared.FLAGS)
local GunConfig = require(Shared.GunConfig)
local GunStats = require(Shared.GunStats)
local Aim = require(Shared.AbilityAim)
local AbilityConfig = require(Shared.AbilityConfig)
local StimBoost = require(Shared.StimBoost)
local Passives = require(Shared.Passives)
local MovementConfig = require(Shared.MovementConfig)
local GrenadeConfig = require(Shared.GrenadeConfig)

local Modules = script.Parent.Parent.Modules
local AgentAbilities = require(Modules.AgentAbilities)
local BotAim = require(Modules.BotAim)
local LauncherRound = require(ReplicatedStorage.Shared.LauncherRound)
local BotConfig = require(Modules.BotConfig)
local BotStyles = require(script.Parent.Parent.Modules.BotStyles)
local BotSpots = require(Modules.BotSpots)
local BotTeam = require(Modules.BotTeam)
local Roster = require(Modules.Roster)
local Spawner = require(Modules.Spawner)

local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local DamageService = require(script.Parent.DamageService)
local GrenadeService = require(script.Parent.GrenadeService)
local GunService = require(script.Parent.GunService)
local InventoryService = require(script.Parent.InventoryService)
local KillFeedService = require(script.Parent.KillFeedService)
local MatchService = require(script.Parent.MatchService)
local PingService = require(script.Parent.PingService)
local TeamService = require(script.Parent.TeamService)
local BotMover = require(script.Parent.Parent.Modules.BotMover)
local BotZip = require(script.Parent.Parent.Modules.BotZip)

-- Times in seconds, angles in degrees unless said otherwise. What is meant to be tweaked is in Modules/BotConfig.
local LEVELS = BotConfig.Levels

local NAMES = {
	"Ace", "Blitz", "Cipher", "Drift", "Echo", "Flint", "Ghost", "Havoc", "Ion", "Jinx",
	"Kilo", "Lynx", "Moss", "Nova", "Onyx", "Pike", "Quill", "Rook", "Sable", "Talon",
}

local STUCK_TIME = 1.2 -- seconds of trying to go somewhere and not moving before a bot counts as stuck
local TICK = NumberRange.new(0.1, 0.15) -- between decisions
local HEARING = 90 -- studs a shot is heard from
local BANG_HEARING = 170 -- studs an explosion is heard from
local CURIOSITY = { 0.4, 0.6, 0.85 } -- by difficulty: how often a bot goes to look at a noise it hears
local LEAD_TIME = 7 -- seconds a bot keeps going toward a noise before giving up
local TEAM_SIZE = 5 -- (there are more agents than that)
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
local lockedAt = 0 -- os.clock() the buy phase began
local SET_OFF = 2 -- seconds into it that bots start moving, once everyone has spawned
local made = 0

local function newIntel(): { [string]: any }
	return {
		seen = {} :: { [Model]: { position: Vector3, time: number } },
		plan = nil,
		claims = {} :: { [any]: any }, -- spots taken, so two don't stand in the same one
		gateClaims = {} :: { [any]: any }, -- and the ones they wait at a barrier in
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
	character.Parent = workspace.CurrentCamera -- never sent to any client (Modules/Spawner)
	BotMover.attach(character) -- moved by our code, not physics (Modules/BotMover)
	CharacterCollider.fit(character)
	local brain = brains[bot]
	if brain then
		brain.character = nil -- binds to the new body on the next step
	end
	bot.CharacterAdded:Fire(character)
end

local function newBrain(bot: any, slot: number): Brain
	local others = {}
	for other, brain in brains do
		if other.Team == bot.Team then
			table.insert(others, brain.styleName)
		end
	end
	local style = BotStyles.deal(others, rng)
	return {
		bot = bot,
		slot = slot, -- spreads them out a little where they gather
		level = BotStyles.apply(difficulty(), style),
		style = BotConfig.Styles[style], -- how it likes to play
		styleName = style,
		paths = BotSpots.newPaths(),
		nextThink = 0,
		useAt = {}, -- when it next thinks about abilities, by situation
		sneakTime = 0,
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
-- one plays out the round and doesn't come back for the next, but in quickplay it goes at once too while they can still play
-- this round. The one playing their agent goes first.
local function makeRoom(player: Player)
	local team = player.Team
	if not team or staying(team) <= TEAM_SIZE then
		return
	end
	local pick, best = nil, -1
	for _, who in TeamService:members(team) do
		local brain = brains[who]
		if brain and not brain.leaving then
			local score = (if who:GetAttribute("Agent") == player:GetAttribute("Agent") then 2 else 0) + (if living(who) then 0 else 1)
			if score > best then
				pick, best = who, score
			end
		end
	end
	if not pick then
		return
	end
	if living(pick) and not (FLAGS.MODE == "quickplay" and MatchService:canJoin()) then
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
	character:SetAttribute("BotStyle", brain.styleName) -- (to see, next to BotJob)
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
	brain.goal, brain.pathGoal, brain.waypoints, brain.zip = nil, nil, nil, nil
	brain.target, brain.lastSeen = nil, nil
	brain.crouched = false
	brain.stuckFrom, brain.stuckCheck = root.Position, os.clock() + STUCK_TIME
	brain.stuckTimes, brain.stuckAt, brain.stuckSince, brain.detour = 0, nil, nil, nil
	brain.nextShot, brain.burst, brain.lastShot, brain.burstLeft = 0, 0, 0, 0
	brain.direct, brain.climb, brain.walkUntil = nil, nil, nil
	brain.busyUntil = 0
	brain.abilityAt = 0
	brain.lookAwayUntil = 0
	brain.bomber = nil -- a new body isn't charging anyone
	brain.revealedAt, brain.wonAt, brain.sneakUntil, brain.sneakTime = nil, nil, nil, 0
	brain.pace = nil
	brain.placed, brain.stepsAt = nil, nil
	brain.fall, brain.useSidearm, brain.emptied, brain.backOffAt = nil, nil, false, nil
end

-- Whether `point` on `target` can be seen from `from`: nothing solid in the way, and no smoke, flames or water.
local function canSee(brain: Brain, from: Vector3, target: Model, point: Vector3): boolean
	local hit = workspace:Raycast(from, point - from, brain.params)
	if hit and not hit.Instance:IsDescendantOf(target) then
		return false
	end
	local smoked = GrenadeService:smokeBetween(from, point)
	if smoked and Passives.has(brain.bot, "SmokeSight") then
		smoked = (point - from).Magnitude > AbilityConfig.SmokeSight.Bot
	end
	return not smoked and not AbilityService:blocksSight(from, point)
end

-- Looks for enemies; the nearest one in sight becomes its target (the one it already had, if still in sight).
local function perceive(brain: Brain, now: number)
	local bot, level = brain.bot, brain.level
	local side = sideOf(bot)
	local head, root = brain.head, brain.root
	if DamageService.ceasefire or ((bot:GetAttribute("BlindUntil") or 0) :: number) > now then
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
			-- someone it was waiting for, coming out about where it is looking, doesn't surprise it
			local last, scale = brain.lastSeen, 1
			if last and last.character == best.character and now - last.time < level.remember then
				local way = flat(best.root.Position - root.Position)
				if way.Magnitude > 0 and facing:Dot(way.Unit) >= math.cos(math.rad(BotConfig.Remember.ExpectedWithin)) then
					scale = BotConfig.Remember.Expected
				end
			end
			brain.reactAt = now + level.reaction * scale * rng:NextNumber(0.8, 1.3)
			brain.headAim = rng:NextNumber() < level.headChance
			brain.crouchFight = level.crouchSpray and rng:NextNumber() < BotConfig.CrouchFight * brain.style.Crouch -- one or the other, not both in turns
			brain.burst = 0
		end
		brain.lastSawEnemy, brain.revealedAt = now, now
		brain.lastSeen = { position = best.root.Position, time = now, character = best.character }
	end
	brain.target = best
end

---------------------------------------------------------------------
-- Moving
---------------------------------------------------------------------
-- Going off ledges, up onto things, and onto ziplines.
local ledges = {}

function ledges.feet(brain: Brain): number
	return brain.root.Position.Y - brain.root.Size.Y / 2 - brain.humanoid.HipHeight
end

-- Whether it is right above or below where its path ends, not there: on the platform over it, say.
function ledges.apart(brain: Brain, goal: Vector3): boolean
	local waypoints = brain.waypoints
	local last = waypoints and waypoints[#waypoints]
	if not last or brain.direct or flat(last.Position - goal).Magnitude > 6 then
		return false
	end
	return math.abs(last.Position.Y - ledges.feet(brain)) > 3
end

-- On top of something too small for the pathfinder: the floor beside it, off whichever side is clear and most on its way
-- to `goal`. Nil if it isn't on anything.
function ledges.off(brain: Brain, goal: Vector3): Vector3?
	local from, feet = brain.root.Position, ledges.feet(brain)
	local toward = flat(goal - from)
	toward = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zero
	local best, most = nil, -math.huge
	for i = 0, 11 do
		local way = Vector3.new(math.cos(i * math.pi / 6), 0, math.sin(i * math.pi / 6))
		for _, reach in { 5, 8 } do
			local wall = workspace:Raycast(from - Vector3.yAxis, way * (reach + 1.2), brain.params)
			if wall then
				break
			end
			local floor = workspace:Raycast(from + way * reach, Vector3.yAxis * -(from.Y - feet + 16), brain.params)
			if floor and feet - floor.Position.Y > 2 then
				local score = way:Dot(toward) - reach * 0.05
				if score > most then
					best, most = floor.Position, score
				end
				break
			end
		end
	end
	return best
end

-- The next point of its path, passing the ones it has got to.
function ledges.next(brain: Brain): any
	local waypoints, root = brain.waypoints, brain.root
	local feet = ledges.feet(brain)
	local grounded = BotMover.grounded(brain.character :: Model)
	-- a waypoint counts as reached from further away the faster it goes: it can't turn on the spot
	local reach = math.max(2.4, (brain.velocity or Vector3.zero).Magnitude * 0.2)
	local landed = false
	while true do
		local waypoint = waypoints[brain.waypoint]
		if not waypoint then
			return nil
		end
		local offset = flat(waypoint.Position - root.Position)
		local jumped = waypoint.Action == Enum.PathWaypointAction.Jump
		if math.abs(waypoint.Position.Y - feet) > 3 or (jumped and waypoint.Position.Y - feet > 1.2) then
			local before = waypoints[brain.waypoint - 1]
			if
				grounded
				and not jumped
				and waypoint.Position.Y > feet
				and before
				and before.Action == Enum.PathWaypointAction.Jump
			then
				brain.waypoint -= 1 -- it fell back down: the jump again
				return before
			end
			return waypoint -- under it, or over it: not there yet
		elseif jumped and not grounded then
			return waypoint -- only once it has landed
		end
		landed = landed or jumped
		local reached = offset.Magnitude < reach
		if not reached and landed and grounded and offset.Magnitude < 12 then
			-- it came down further on than the path did: carries on from there instead of going back
			local after = waypoints[brain.waypoint + 1]
			reached = after ~= nil and flat(after.Position - waypoint.Position):Dot(offset) < 0
		end
		if not reached then
			return waypoint
		end
		brain.waypoint += 1
	end
end

-- Going `way` to a waypoint the path jumps to: jumps, if walking on doesn't get it there (up, or over a gap).
function ledges.jump(brain: Brain, waypoint: any, way: Vector3)
	local character, root = brain.character :: Model, brain.root
	if not BotMover.grounded(character) or root:GetAttribute("Busy") then
		return
	end
	local feet = ledges.feet(brain)
	local rise = waypoint.Position.Y - feet
	local distance = flat(waypoint.Position - root.Position).Magnitude
	if rise > 1.2 then
		if distance < 6 and BotMover.inWay(character, way) then
			BotMover.jump(character, way * MovementConfig.RunSpeed * 0.5)
			local last = brain.climb
			local tries = if last and (last.at - waypoint.Position).Magnitude < 4 then last.tries + 1 else 1
			brain.climb = { at = waypoint.Position, tries = tries }
			if tries >= 3 then -- it can't get up there: round it, for a while
				brain.climb, brain.walkUntil, brain.repathAt = nil, os.clock() + 10, 0
			end
		end
		return
	end
	local ahead = root.Position + way * 1.5
	local floor = workspace:Raycast(ahead, Vector3.yAxis * -(root.Position.Y - math.min(feet, waypoint.Position.Y) + 2), brain.params)
	if not floor and distance > 3.5 then
		BotMover.jump(character, way * MovementConfig.RunSpeed * 2 / 3)
	end
end

-- How many times as long as walking to `goal` it would take a zipline for (BotConfig.Ziplines). It makes up its mind once
-- for each place it goes.
function ledges.zipWorth(brain: Brain, goal: Vector3): number
	local cfg = BotConfig.Ziplines
	local phase, _, carrier = BombService:status()
	if phase == "planted" or carrier == brain.bot or brain.target or os.clock() < (brain.zipAgain or 0) then
		return cfg.Quicker
	end
	local kind = if brain.lurk or brain.flank then "Sneaky" else "Others"
	local mind = brain.zipMind
	if not mind or mind.kind ~= kind or (mind.goal - goal).Magnitude > 30 then
		mind = { kind = kind, goal = goal, yes = rng:NextNumber() < cfg[kind].Chance }
		brain.zipMind = mind
	end
	return if mind.yes then cfg[kind].Longer else cfg.Quicker
end

local function requestPath(brain: Brain, goal: Vector3)
	if brain.pathing then
		return
	end
	if brain.waypoints and not BotMover.grounded(brain.character :: Model) then
		return -- in the air: once it has landed
	end
	brain.pathing = true
	brain.pathGoal = goal
	brain.repathAt = os.clock() + 4
	local character = brain.character
	local from = brain.root.Position
	task.spawn(function()
		local ok, found = pcall(BotSpots.find, brain.paths, from, goal, os.clock() < (brain.walkUntil or 0))
		-- or by zipline, when that is quicker
		local zip = nil
		if ok and brain.character == character and not GrenadeService:isLocked() then
			local planned, plan = pcall(BotZip.plan, brain.paths, from, goal, found, ledges.zipWorth(brain, goal))
			zip = if planned then plan else nil
		end
		brain.pathing = false
		if brain.character ~= character or BotZip.riding(character) then
			return
		end
		brain.zip = zip
		if zip then
			brain.direct = false
			brain.waypoints, brain.waypoint = zip.toStart, 2
			return
		end
		-- next to something taller the pathfinder may start on top of that instead of where it is
		local wrong = ok and found and math.abs(found[1].Position.Y - ledges.feet(brain)) > 3
		local down = if wrong or not (ok and found) then ledges.off(brain, goal) else nil
		brain.direct = not (ok and found) or down ~= nil
		if ok and found and not down then
			brain.waypoints = found
			brain.waypoint = 2
			while wrong and found[brain.waypoint] and math.abs(found[brain.waypoint].Position.Y - ledges.feet(brain)) > 3 do
				brain.waypoint += 1 -- from where it is level with it
			end
		else
			brain.waypoints = { { Position = down or goal, Action = Enum.PathWaypointAction.Walk } }
			brain.waypoint = 1
			brain.repathAt = os.clock() + 1 -- off whatever it is on, say, and from there it may find one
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
	brain.arrived = flat(goal - brain.root.Position).Magnitude <= brain.tolerance and not ledges.apart(brain, goal)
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
	if not BotMover.grounded(brain.character :: Model) then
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
			limit *= StimBoost.speed(root)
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
	BotMover.want(brain.character :: Model, velocity)
end

-- Standing still on purpose: it isn't stuck, and hasn't been, when it next sets off.
local function rest(brain: Brain)
	brain.stuckFrom, brain.stuckCheck = brain.root.Position, os.clock() + STUCK_TIME
end

-- It has been going `way` toward `goal` and getting nowhere. Whatever has it is told apart, and each try in the same place
-- is something else: over it with one jump if a jump clears it, else round it to one side, then the other, then back the way
-- it came; and in the end it is put on the next point of its path.
local function unstick(brain: Brain, goal: Vector3, way: Vector3)
	local root, now = brain.root, os.clock()
	local character = brain.character :: Model
	brain.repathAt = 0
	requestPath(brain, goal)
	if
		not BotMover.grounded(character)
		or root:GetAttribute("Busy")
		or root:GetAttribute("Trapped")
		or workspace:GetServerTimeNow() < ((root:GetAttribute("SlowUntil") or 0) :: number)
	then
		return -- held, stunned or in the air: not stuck on anything
	end
	local same = brain.stuckAt and (brain.stuckAt - root.Position).Magnitude < 7 and now - brain.stuckSince < 12
	brain.stuckTimes = if same then brain.stuckTimes + 1 else 1
	brain.stuckAt, brain.stuckSince = if same then brain.stuckAt else root.Position, now
	local thing, over = BotMover.inWay(character, way)
	if thing and thing:FindFirstAncestor("TeamWalls") then
		brain.stuckTimes = 0
		return -- the barrier: it waits there until it goes
	end
	local times = brain.stuckTimes
	local person = thing ~= nil and thing.Name == "Collider"
	if times == 1 and over and not person then
		BotMover.jump(character, way * MovementConfig.RunSpeed * 0.5)
		return
	end
	if times >= 6 then
		brain.stuckTimes = 0
		local waypoint = brain.waypoints and brain.waypoints[brain.waypoint]
		if waypoint and (waypoint.Position - root.Position).Magnitude < 12 then
			local between = workspace:Raycast(root.Position, waypoint.Position + Vector3.yAxis * 2 - root.Position, brain.params)
			if not (between and between.Instance:FindFirstAncestor("TeamWalls")) then
				BotMover.place(character, waypoint.Position)
				return
			end
		end
	end
	if times >= 2 then -- on top of something, with a wall the way it wants to go: off another side
		local down = ledges.off(brain, goal)
		local aside = if down then flat(down - root.Position) else Vector3.zero
		if aside.Magnitude > 1 then
			brain.detour = { way = aside.Unit, ends = now + 0.7 }
			return
		end
	end
	-- the side with more room first
	local side = Vector3.new(-way.Z, 0, way.X)
	local function room(direction: Vector3): number
		local hit = workspace:Raycast(root.Position, direction * 8, brain.params)
		return if hit then hit.Distance else 8
	end
	if room(-side) > room(side) then
		side = -side
	end
	if times % 3 == 0 then
		side = -way -- back out
	elseif times % 3 == 2 then
		side = -side
	end
	brain.detour = { way = (side - way * 0.3).Unit, ends = now + 0.35 + 0.1 * times }
end

-- On the way to a zipline: takes hold once it is under the start. Whether it is waiting there or has.
function ledges.takeZip(brain: Brain): boolean
	local zip, character = brain.zip, brain.character :: Model
	if not zip or not brain.goal or (zip.goal - brain.goal).Magnitude > 12 then
		return false
	end
	if not BotMover.grounded(character) or brain.root:GetAttribute("Busy") or not BotZip.atStart(brain.root, zip.cable) then
		return false
	end
	local seconds = BotZip.ride(character, zip.cable)
	if seconds then
		brain.abilityAt = math.max(brain.abilityAt, os.clock() + seconds) -- its hands are full
		-- and on from the other end
		brain.zip, brain.waypoints, brain.waypoint, brain.repathAt = nil, zip.fromEnd, 1, 0
		brain.detour = nil
		brain.zipAgain = os.clock() + seconds + BotConfig.Ziplines.Again
	end
	return true
end

local function move(brain: Brain, dt: number)
	local humanoid, root = brain.humanoid, brain.root
	brain.moveDir = nil
	if BotZip.riding(brain.character) then
		rest(brain)
		brain.progressAt = nil
		brain.velocity = flat(root.AssemblyLinearVelocity)
		brain.moveDir = if brain.velocity.Magnitude > 1 then brain.velocity.Unit else nil
		return
	end
	if brain.strafe and not brain.halt then
		rest(brain)
		drive(brain, brain.strafe, dt)
		brain.moveDir = nil
		return
	end
	local goal = brain.goal
	if brain.halt or brain.stopped or not goal or brain.arrived then
		rest(brain)
		drive(brain, Vector3.zero, dt, brain.halt)
		return
	end
	-- there, as of now, not as of the last decision (it would run past and come back, round and round)
	local distance = flat(goal - root.Position).Magnitude
	local apart = ledges.apart(brain, goal)
	if distance <= brain.tolerance and not apart then
		brain.arrived = true
		rest(brain)
		drive(brain, Vector3.zero, dt)
		return
	end
	if ledges.takeZip(brain) then
		rest(brain)
		drive(brain, Vector3.zero, dt)
		return
	end
	-- stepping round what it was stuck on, then on from there
	local detour = brain.detour
	if detour then
		if os.clock() < detour.ends then
			rest(brain)
			drive(brain, detour.way, dt)
			brain.moveDir = detour.way
			return
		end
		brain.detour = nil
		brain.repathAt = 0
		requestPath(brain, goal)
	end
	-- not getting any closer, whatever it is doing: a new path, and near enough counts as there
	local clock = os.clock()
	if not brain.progressAt or brain.progressGoal ~= goal then
		brain.progressAt, brain.progressBest, brain.progressGoal = clock + 3, distance, goal
	elseif distance < brain.progressBest - 2 then
		brain.progressAt, brain.progressBest = clock + 3, distance
	elseif clock >= brain.progressAt then
		brain.progressAt, brain.progressBest = clock + 3, distance
		if distance < brain.tolerance + 6 and not apart then
			brain.arrived = true
			drive(brain, Vector3.zero, dt)
			return
		end
		brain.repathAt = 0
		requestPath(brain, goal)
	end
	local target = goal
	local jumping = nil
	if brain.waypoints then
		local waypoint = ledges.next(brain)
		if waypoint then
			jumping = if waypoint.Action == Enum.PathWaypointAction.Jump then waypoint else nil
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
		rest(brain)
		drive(brain, Vector3.zero, dt)
		return
	end
	if jumping then
		ledges.jump(brain, jumping, way.Unit)
	end
	drive(brain, way.Unit, dt)
	brain.moveDir = way.Unit
	local now = os.clock()
	if now >= brain.stuckCheck then
		if flat(root.Position - brain.stuckFrom).Magnitude < 1.5 then
			unstick(brain, goal, way.Unit)
		end
		rest(brain)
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
	if brain.useSidearm then -- until the fight is over, or that is empty too
		if
			sidearm
			and main
			and ((sidearm:GetAttribute("Ammo") or 0) :: number) > 0
			and ((main:GetAttribute("Ammo") or 0) :: number) <= 0
			and (brain.target or now - (brain.lastSawEnemy or 0) < 1.5)
		then
			want = sidearm
		else
			brain.useSidearm = nil
		end
	end
	local held = Held.get(brain.bot)
	if want and held ~= want then
		if held and held:GetAttribute("Reloading") then
			return -- not in the middle of a reload
		end
		Held.equip(brain.bot, want)
		brain.equipAt = now + 1 -- never more than one switch a second, whatever is asking
	end
end

local function heldGun(brain: Brain): (Tool?, any)
	local tool = brain.character and Held.get(brain.bot)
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
	-- (a grenade launcher's falls on the way there)
	GunService:fire(brain.bot, origin, if cfg.Launcher then LauncherRound.aimAt(direction * math.min(distance, 150), cfg.Launcher) else direction)
	brain.burst += 1
	brain.lastShot = now
	local boost = StimBoost.fire(brain.root)
	if cfg.Burst then -- the rounds of a burst come close together, then it waits
		local left = brain.burstLeft or 0
		brain.burstLeft = (if left > 0 then left else cfg.Burst) - 1
		brain.nextShot = now + (if brain.burstLeft > 0 then cfg.BurstInterval else cfg.FireInterval) * 1.02 / boost
	else
		brain.nextShot = now + cfg.FireInterval * 1.02 / boost
	end
	return true
end

-- Fires at its target when it has reacted, is turned onto them and has a gun ready.
local function shoot(brain: Brain, now: number)
	local target, level = brain.target, brain.level
	-- a burst it has begun finishes by itself wherever the gun points, as it does for anyone
	local finishing = (brain.burstLeft or 0) > 0
	if now < brain.nextShot then
		return
	end
	if not finishing then
		if not target or not brain.aimPoint or now < (brain.reactAt or 0) or now < brain.busyUntil then
			return
		end
		if brain.holdFire or (brain.aimOff or 0) > math.rad(level.fireCone) then
			return
		end
	end
	local tool, cfg = heldGun(brain)
	if not tool or tool:GetAttribute("Reloading") or GunService:isDrawing(tool) or ((tool:GetAttribute("Ammo") or 0) :: number) <= 0 then
		brain.burstLeft = 0
		return
	end
	if finishing and (not cfg.Burst or now - brain.lastShot > 0.3) then
		brain.burstLeft = 0 -- another gun by now, or it was held up
		return
	end
	-- the ones that counter-strafe wait until they have stopped: shots on the move go wide
	if not finishing and level.counterStrafe and flat(brain.root.AssemblyLinearVelocity).Magnitude > MovementConfig.RunSpeed * 0.28 then
		return
	end
	local origin = brain.head.Position
	local distance = if target and brain.aimPoint then (brain.aimPoint - origin).Magnitude else 60
	if now - brain.lastShot > 0.45 then
		brain.burst = 0 -- the spray has settled
	end
	local speed = flat(brain.root.AssemblyLinearVelocity).Magnitude
	local error = level.aimError * 0.5 + (if brain.aiming and now - (brain.aimingSince or now) > 0.25 then cfg.AimSpread or 0 else cfg.HipSpread or 0) + math.min(brain.burst, 8) * 0.35 * level.spray
	if speed > MovementConfig.RunSpeed * 0.3 then
		error += (cfg.MoveSpread or 3) * speed / MovementConfig.RunSpeed
	end
	if not BotMover.grounded(brain.character :: Model) then
		error += (cfg.JumpSpread or 10) * 0.5
	end
	-- shots go where the crosshair is, which only comes onto them after it has swung round
	local aimPitch = brain.aimPitch or 0
	local looking = Vector3.new(-math.sin(brain.yaw) * math.cos(aimPitch), math.sin(aimPitch), -math.cos(brain.yaw) * math.cos(aimPitch))
	local direction = cone(looking, math.rad(error))
	if not pull(brain, cfg, origin, direction, distance, now, target and target.who) then
		if finishing then
			brain.burstLeft, brain.nextShot = 0, now + cfg.FireInterval
		end
		return -- never into a teammate's back
	end
	-- at range it taps and bursts rather than holding the trigger down
	if distance > 45 and brain.burst >= level.burst and (brain.burstLeft or 0) == 0 then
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
	if not tool or tool:GetAttribute("Reloading") or GunService:isDrawing(tool) or ((tool:GetAttribute("Ammo") or 0) :: number) <= 0 then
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

type Aimed = { direction: Vector3?, spots: { Vector3 }?, point: Vector3? }

-- Uses the ability on `key`, aimed as `aim` says.
local function castAbility(brain: Brain, key: string, name: string, aim: Aimed)
	local now = os.clock()
	local bot = brain.bot
	brain.abilityAt = now + 3
	brain.busyUntil = now + (if name == "Scan" then 2 elseif name == "FlameWall" then 1.6 else 0.9) -- the whole use
	task.spawn(function()
		AbilityService:cast(bot, key, "equip")
		task.wait(if name == "Scan" then 1.3 else 0.3)
		local _, _, _, head = living(bot)
		if not head then
			return
		end
		local direction = aim.direction or Vector3.new(-math.sin(brain.yaw), 0, -math.cos(brain.yaw))
		if name == "Crackers" or name == "Shroud" then
			AbilityService:cast(bot, key, "use", nil, aim.spots)
		elseif name == "Scan" then
			AbilityService:cast(bot, key, "use", head.Position, direction, 1.3)
		else
			AbilityService:cast(bot, key, "use", head.Position, direction)
		end
		if name == "FlameWall" then
			task.wait(0.8)
			AbilityService:cast(bot, key, "release")
		elseif name == "Soothe" then
			task.wait(0.4)
			AbilityService:cast(bot, key, "cancel") -- one dart, and the pistol goes away
		end
	end)
end

-- A grenade, smoke or flash it hasn't thrown, and which of them it is.
local function throwable(bot: any): (Tool?, string?)
	for _, tool in toolsOf(bot) do
		if tool:GetAttribute("Thrown") then
			continue
		end
		if CollectionService:HasTag(tool, "SmokeGrenade") then
			return tool, "Smoke"
		elseif CollectionService:HasTag(tool, "Grenade") then
			return tool, if tool:GetAttribute("Kind") == "Flash" then "Flash" else "Grenade"
		end
	end
	return nil, nil
end

-- Throws that toward `point`.
local function throwAt(brain: Brain, found: Tool, kind: string, point: Vector3)
	local now = os.clock()
	local bot = brain.bot
	brain.abilityAt = now + 5
	brain.busyUntil = now + 1.6
	task.spawn(function()
		local _, humanoid = living(bot)
		if not humanoid then
			return
		end
		Held.equip(bot, found)
		task.wait(0.35)
		local _, _, _, head = living(bot)
		if not head then
			return
		end
		local way = point - head.Position
		local direction = BotAim.lob(way, GrenadeConfig.ThrowSpeed, GrenadeConfig.ThrowLift, GrenadeConfig.Gravity)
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
end

-- What an ability is wanted for: where enemies are or will come from (`point`), and the lines of sight to cut.
type Want = { point: Vector3, lines: { BotAim.Line }? }

-- Whether it can throw something to about there: nothing solid in the way.
local function reaches(brain: Brain, point: Vector3): boolean
	local from = brain.head.Position
	local to = point + Vector3.yAxis * 2
	local hit = workspace:Raycast(from, to - from, brain.params)
	if not hit or (hit.Position - to).Magnitude < 6 then
		return true
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Thrown at the point, from `near` to `far` studs away.
local function thrown(near: number, far: number, info: any?): (Brain, Want) -> (number, Aimed?)
	return function(brain: Brain, want: Want)
		local way = want.point - brain.head.Position
		local distance = way.Magnitude
		if distance < near or distance > far or not reaches(brain, want.point) then
			return 0, nil
		end
		local direction = if info then BotAim.lob(way, info.Throw or info.Speed, info.Lift, info.Gravity) else way.Unit
		return 1, { direction = direction, point = want.point }
	end
end

-- Run out across the lines of sight.
local function walled(length: number): (Brain, Want) -> (number, Aimed?)
	return function(brain: Brain, want: Want)
		if not want.lines or #want.lines == 0 then
			return 0, nil
		end
		local direction, share = BotAim.wall(brain.root.Position, want.lines, length)
		return if share >= BotConfig.AbilityRules.MinCut then share else 0, { direction = direction }
	end
end

-- How well each ability would work for `want` from where the bot stands, 0 to 1, and how to aim it.
local FITS: { [string]: (Brain, Want) -> (number, Aimed?) } = {
	WaterWall = walled(AbilityConfig.WaterWall.Length),
	FlameWall = walled(AbilityConfig.FlameWall.Length),
	Smoke = function(brain, want)
		if not want.lines or #want.lines == 0 then
			return 0, nil
		end
		local at, share = BotAim.smoke(brain.head.Position, want.lines, GrenadeConfig.SmokeRadius, 12, math.min(60, BotAim.grenadeReach()))
		if not at or share < BotConfig.AbilityRules.MinCut or not reaches(brain, at) then
			return 0, nil
		end
		return share, { point = at }
	end,
	Flash = thrown(14, math.min(70, BotAim.grenadeReach())),
	Grenade = thrown(16, math.min(65, BotAim.grenadeReach())),
	Breach = thrown(12, AbilityConfig.Breach.Reach),
	Mud = thrown(8, AbilityConfig.Mud.Range - 5, AbilityConfig.Mud),
	Shock = thrown(AbilityConfig.Shock.Radius + 3, 60, AbilityConfig.Shock), -- it slows whoever threw it too
	Scan = function(brain, want)
		local way = flat(want.point - brain.root.Position)
		if way.Magnitude < 8 or way.Magnitude > 150 then
			return 0, nil
		end
		return 1, { direction = way.Unit }
	end,
	Crackers = function(brain, want) -- called down on the map: walls don't matter
		local away = flat(want.point - brain.root.Position).Magnitude
		if away < AbilityConfig.Crackers.Radius + 2 or away > AbilityConfig.Crackers.Reach - 4 then
			return 0, nil
		end
		local aside = Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
		return 1, { spots = { want.point, want.point + aside } }
	end,
	Shroud = function(brain, want) -- a smoke called down on the map
		if not want.lines or #want.lines == 0 then
			return 0, nil
		end
		local at, share = BotAim.smoke(brain.head.Position, want.lines, GrenadeConfig.SmokeRadius, 12, AbilityConfig.Shroud.Reach - 6)
		if not at or share < BotConfig.AbilityRules.MinCut then
			return 0, nil
		end
		return share, { spots = { at }, point = at }
	end,
	Fog = function(brain, want) -- stood on the floor beside it; it turns pink by itself when an enemy is in it (ReaperAbility)
		local way = flat(want.point - brain.root.Position)
		return 1, { direction = if way.Magnitude > 1 then way.Unit else brain.root.CFrame.LookVector }
	end,
	Eye = function(brain, want) -- sent off toward them; what it sees from there it shows
		local way = want.point + Vector3.yAxis * 3 - brain.head.Position
		if way.Magnitude < 12 or way.Magnitude > AbilityConfig.Eye.Reach + AbilityConfig.Eye.Speed * AbilityConfig.Eye.Time then
			return 0, nil
		end
		return 1, { direction = way.Unit }
	end,
	Coffin = function(brain, want) -- a wall between it and them, a few steps in front of it
		local way = flat(want.point - brain.root.Position)
		if way.Magnitude < AbilityConfig.Coffin.Near + 6 then
			return 0, nil
		end
		return 1, { direction = (way.Unit - Vector3.yAxis * 0.6).Unit }
	end,
	FlameArmor = function(brain)
		return if brain.character:GetAttribute("FlameArmor") then 0 else 1, {}
	end,
	Soothe = function(brain)
		local team: { any } = if brain.bot.Team then TeamService:members(brain.bot.Team) else {}
		for _, who in team do
			local character, humanoid, root = living(who)
			if
				character
				and humanoid
				and root
				and who ~= brain.bot
				and humanoid.Health / humanoid.MaxHealth < BotConfig.AbilityRules.HurtTeammate
				and (root.Position - brain.head.Position).Magnitude < BotConfig.AbilityRules.HealRange
				and canSee(brain, brain.head.Position, character, root.Position)
			then
				return 1, { direction = (root.Position - brain.head.Position).Unit }
			end
		end
		return 0, nil
	end,
}
local HIDES = { WaterWall = true, FlameWall = true, Smoke = true, Shroud = true }

-- In one of the situations of BotConfig.Abilities, maybe uses something: what it has is weighed by how much it likes
-- it there and how well it would work. Whether it did.
local function useFor(brain: Brain, situation: string, want: () -> Want): boolean
	local now = os.clock()
	local rules = BotConfig.AbilityRules
	if now < (brain.useAt[situation] or 0) or now < brain.abilityAt or now < brain.busyUntil or GrenadeService:isLocked() then
		return false
	end
	brain.useAt[situation] = now + rules.Every[situation] / brain.style.Gadgets
	if rng:NextNumber() >= brain.level.utility then
		return false
	end
	local weights = BotConfig.Abilities[situation] :: { [string]: number }
	local bot = brain.bot
	local have: { [string]: any } = {} -- by name: the key it is on, or the tool
	for _, key in { "Q", "E" } do
		local name = abilityReady(bot, key)
		if name and FITS[name] and (weights[name] or 0) > 0 then
			have[name] = key
		end
	end
	local tool, kind = throwable(bot)
	if tool and kind and (weights[kind] or 0) > 0 then
		have[kind] = tool
	end
	if next(have) == nil then
		return false
	end
	local wanted = want()
	local side = sideOf(bot)
	local team = if side then intelOf(side) else nil
	local hiddenJust = team ~= nil and now - (team.hidAt or -1e9) < rules.AgainTime
	local options: { [string]: number } = {}
	local aims: { [string]: Aimed } = {}
	for name in have do
		local fit, aim = FITS[name](brain, wanted)
		if aim and fit > 0 then
			options[name] = weights[name] * fit * (if hiddenJust and HIDES[name] then rules.Again else 1)
			aims[name] = aim
		end
	end
	if next(options) == nil then
		return false
	end
	options.Nothing = (weights.Nothing or 0) / brain.style.Gadgets
	local pick = BotAim.pick(options, rng)
	if not pick or pick == "Nothing" then
		return false
	end
	if team and HIDES[pick] then
		team.hidAt = now
	end
	local with = have[pick]
	if type(with) == "string" then
		castAbility(brain, with, pick, aims[pick])
	else
		throwAt(brain, with, pick, aims[pick].point or wanted.point)
	end
	return true
end

-- Whether to do one of the once-a-round things of BotConfig.Chances. `sure`: however little it uses abilities.
local function chance(brain: Brain, name: string, sure: boolean?): boolean
	return rng:NextNumber() < (BotConfig.Chances[name] or 0) * (if sure then 1 else brain.level.utility)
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
	local held = Held.get(brain.bot)
	if not run.cookedAt then
		if grenade and held ~= grenade then
			Held.equip(brain.bot, grenade)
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
		Held.equip(bot, tool)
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

-- Tosses its C4 at `point`, no more than C4_REACH away, to set off later. Whether it did.
local C4_REACH = 12
local function throwC4(brain: Brain, point: Vector3): boolean
	local bot = brain.bot
	local tool = gadgetTool(bot, "C4")
	if not tool or os.clock() < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	brain.abilityAt = os.clock() + 4
	brain.busyUntil = os.clock() + 1
	task.spawn(function()
		Held.equip(bot, tool)
		task.wait(0.3)
		local _, _, _, head = living(bot)
		if head then
			local info = AbilityConfig.C4
			AbilityService:gadget(bot, head.Position, BotAim.lob(point - head.Position, info.Speed, info.Lift, info.Gravity))
		end
		task.wait(0.3)
		brain.busyUntil = 0
		equipBest(brain)
	end)
	return true
end

-- Puts its bear trap down, right under it. Whether it did.
local TRAP_REACH = 2.5
local function layTrap(brain: Brain, point: Vector3): boolean
	local bot = brain.bot
	local tool = gadgetTool(bot, "BearTrap")
	if not tool or os.clock() < brain.abilityAt or GrenadeService:isLocked() then
		return false
	end
	brain.abilityAt = os.clock() + 4
	brain.busyUntil = os.clock() + 0.4 + AbilityConfig.BearTrap.Open
	task.spawn(function()
		Held.equip(bot, tool)
		task.wait(0.4)
		local _, _, _, head = living(bot)
		if head then
			local way = flat(point - head.Position)
			AbilityService:gadget(bot, head.Position, if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis)
		end
		task.wait(AbilityConfig.BearTrap.Open)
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
			Held.equip(bot, tool)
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

-- Where a team has seen or heard living enemies in the last `within` seconds, at head height.
local function knownEnemies(side: string, within: number): { Vector3 }
	local list = {}
	local now = os.clock()
	for character, sighting in intelOf(side).seen do
		local humanoid = if character.Parent then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid and humanoid.Health > 0 and now - sighting.time <= within then
			table.insert(list, sighting.position + Vector3.yAxis * 1.5)
		end
	end
	return list
end

-- The middle of some points, or `otherwise` without any.
local function middle(points: { Vector3 }, otherwise: Vector3): Vector3
	local sum = Vector3.zero
	for _, point in points do
		sum += point
	end
	return if #points > 0 then sum / #points else otherwise
end

local EYES = Vector3.yAxis * 4.5 -- from the floor

-- Who to hide something at `around` from: where `side`'s enemies are, or with none known, where they would be.
local function watchers(side: string, guesses: { Vector3 }, around: Vector3): { Vector3 }
	local eyes = {}
	for _, at in knownEnemies(side, 5) do
		if (at - around).Magnitude < 90 then
			table.insert(eyes, at)
		end
	end
	if #eyes == 0 then
		for _, at in guesses do
			table.insert(eyes, at + EYES)
		end
	end
	return eyes
end

local function places(spots: { BotSpots.Spot }): { Vector3 }
	local list = {}
	for _, spot in spots do
		table.insert(list, spot.position)
	end
	return list
end

-- A spot from `options` nobody on the team has taken (or one right by it), and takes it. If all are, one from `spare`.
local function claim(brain: Brain, side: string, options: { BotSpots.Spot }, spare: { BotSpots.Spot }?, book: { [any]: any }?): BotSpots.Spot?
	local claims = book or intel[side].claims
	local free = {}
	for _, spot in options do
		local taken = false
		for owner, other in claims do
			if owner ~= brain.bot and (other == spot or (other.position - spot.position).Magnitude < 3.5) and brains[owner] and living(owner) then
				taken = true
				break
			end
		end
		if not taken then
			table.insert(free, spot)
		end
	end
	if #free == 0 and spare then
		return claim(brain, side, spare)
	end
	local pick = free[rng:NextInteger(1, math.max(math.min(#free, 3), 1))] or options[rng:NextInteger(1, #options)]
	claims[brain.bot] = pick
	return pick
end

-- Where defenders stand: never where they, or lately anyone on their team, stood before, if there is anywhere else.
local guard = {
	ROUNDS = 5, -- how many rounds a bot keeps off its own old spots for, and
	TEAM_ROUNDS = 2, -- off the others'
	round = 0,
	map = nil :: Instance?,
	past = {} :: { { bot: any, round: number, position: Vector3 } },
}

-- One of `options` for it. The more reasons against one, the less likely; nil only if there are none.
function guard.pick(brain: Brain, layout: BotSpots.Layout, options: { BotSpots.Spot }): BotSpots.Spot?
	if guard.map ~= layout.map then
		guard.map = layout.map
		table.clear(guard.past)
	end
	local claims = intel.Defenders.claims
	local best, least = nil, math.huge
	for _, spot in options do
		-- (what it likes counts for less than standing somewhere new)
		local against = rng:NextNumber(0, 12) - brain.style.Range * ((spot.look - spot.position).Magnitude - 35) * 0.2
		for owner, other in claims do
			if owner ~= brain.bot and brains[owner] and living(owner) then
				if (other.position - spot.position).Magnitude < 6 then
					against += 1000 -- someone is there
				elseif (other.look - spot.look).Magnitude < 8 then
					against += 14 -- that way in is watched already
				end
			end
		end
		for _, old in guard.past do
			local age, away = guard.round - old.round, (old.position - spot.position).Magnitude
			if old.bot == brain.bot and age <= guard.ROUNDS and away < 10 then
				against += 120 / (age + 1)
			elseif age <= guard.TEAM_ROUNDS and away < 6 then
				against += 30 / (age + 1)
			end
		end
		if against < least then
			best, least = spot, against
		end
	end
	if best then
		claims[brain.bot] = best
		table.insert(guard.past, { bot = brain.bot, round = guard.round, position = best.position })
	end
	return best
end

function guard.newRound()
	guard.round += 1
	for i = #guard.past, 1, -1 do
		if guard.round - guard.past[i].round > guard.ROUNDS then
			table.remove(guard.past, i)
		end
	end
end

-- Where to look from `spot`: mostly the way in it is there for, with looks at the others it can see.
function guard.look(brain: Brain, spot: BotSpots.Spot): Vector3
	local looks = spot.looks
	if not looks or #looks < 2 then
		return spot.look
	end
	local now = os.clock()
	if brain.lookSpot ~= spot then
		brain.lookSpot, brain.lookIndex, brain.lookUntil = spot, 1, now + rng:NextNumber(2.5, 5)
	elseif now >= brain.lookUntil then
		if brain.lookIndex == 1 then
			brain.lookIndex, brain.lookUntil = rng:NextInteger(2, #looks), now + rng:NextNumber(1, 2)
		else
			brain.lookIndex, brain.lookUntil = 1, now + rng:NextNumber(2.5, 5)
		end
	end
	return looks[brain.lookIndex]
end

-- The attackers' plan this round (made in the buy phase): the site, and when they go in.
local function attackPlan(layout: BotSpots.Layout): { [string]: any }
	local info = intel.Attackers
	if info.plan then
		return info.plan
	end
	local level = difficulty()
	local site = layout.sites[rng:NextInteger(1, #layout.sites)]
	local plan = {
		site = site.ways[rng:NextInteger(1, #site.ways)], -- and which of their barriers they come through
		delay = rng:NextNumber(level.executeDelay.Min, level.executeDelay.Max), -- after the walls drop
		executing = false,
	}
	-- sometimes through mid, all of them or a few
	local way, roll, mids = site.midWay, rng:NextNumber(), BotConfig.Mid
	if way and roll < mids.AttackAll then
		plan.site = way
	elseif way and roll < mids.AttackAll + mids.AttackSome then
		local _, _, carrier = BombService:status()
		local group = {}
		for bot, brain in brains do
			if sideOf(bot) == "Attackers" and bot ~= carrier then
				table.insert(group, brain)
			end
		end
		rng:Shuffle(group)
		for i = 1, math.min(#group, mids.Few) do
			group[i].midWay = way
		end
	end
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
			lurker.midWay = nil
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

-- Who goes for a dropped bomb: the nearest bot, unless a person is right by it already.
local function nearestAttacker(point: Vector3): any
	local best, bestDistance = nil, math.huge
	for _, who in aliveOn("Attackers") do
		local _, _, root = living(who)
		local distance = if root then (root.Position - point).Magnitude else math.huge
		if not Roster.isBot(who) then
			if distance < 20 then
				return who
			end
		elseif distance < bestDistance then
			best, bestDistance = who, distance
		end
	end
	return best
end

-- Every bot is given a job for the round, by its side (brain.job; BotJob on its character):
--   Attackers: Planter (whoever has the bomb), Entry (first onto the site, ahead of the planter), Support
--	 (covers the planter while it plants) and Lurker (watches another site; see attackPlan).
--   Defenders: Anchor (holds its site), Mid (holds mid instead of a site), Rotator (waits back, and goes where the
--	 attackers show up) and Scout (forward at the choke, sets up a camera and a drone for early information).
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
	local list = bySlot("Defenders")
	-- some rounds one or two of them hold mid, as long as there is still one for every site
	local config = BotConfig.Mid
	local inMid = if not layout.mid or rng:NextNumber() >= config.Defend then 0 elseif rng:NextNumber() < config.DefendSecond then 2 else 1
	for _ = 1, math.min(inMid, #list - #sites) do
		local options = {}
		for index, brain in list do
			if not brain.rat then -- (hiding is for sites)
				table.insert(options, index)
			end
		end
		if #options == 0 then
			break
		end
		local brain = table.remove(list, options[rng:NextInteger(1, #options)]) :: Brain
		brain.job, brain.site, brain.spot = "Mid", layout.mid, nil
	end
	for index, brain in list do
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
		brain.look = guard.look(brain, spot)
		brain.crouch = crouch and spot.low ~= false -- (not where that hides what it watches)
		brain.holdSince = brain.holdSince or os.clock()
	else
		brain.holdSince = nil
		brain.walk = flat(spot.position - brain.root.Position).Magnitude < 14 -- quietly into place
	end
end

-- What a bot picks to do once the bomb is planted (BotConfig.AfterPlant).
local function pickTactic(brain: Brain, now: number, site: BotSpots.Site): { [string]: any }
	local rules = BotConfig.AfterPlantRules
	local doing: { [string]: number } = {}
	local watched: { [any]: boolean } = {}
	for bot, other in brains do
		if other ~= brain and other.tactic and sideOf(bot) == "Attackers" and living(bot) then
			doing[other.tactic.name] = (doing[other.tactic.name] or 0) + 1
			if other.tactic.entry then
				watched[other.tactic.entry] = true
			end
		end
	end
	local alone = #aliveOn("Attackers") == 1
	local behind, ways = {}, {}
	for _, entry in site.entries do
		table.insert(if entry.from == "Attackers" then behind else ways, entry)
	end
	local options: { [string]: number } = {}
	for name, weight in if alone then BotConfig.AfterPlantAlone else BotConfig.AfterPlant do
		local possible = if name == "Flank" then #behind > 0 elseif name == "Path" or name == "Push" then #ways > 0 else true
		if possible then
			local liking = brain.style.Plant[name] or 1
			if name == "Bomb" and not doing.Bomb then
				liking = math.max(liking, 1) -- someone has to, whatever they like
			end
			options[name] = weight * liking / (1 + (doing[name] or 0) * rules.Crowded)
		end
	end
	if not doing.Bomb and options.Bomb then
		options.Bomb *= rules.NobodyOnBomb
	end
	if brain.rat and options.Hide then
		options.Hide *= 4
	end
	local name = BotAim.pick(options, rng) or "Bomb"
	local tactic: { [string]: any } = { name = name, site = site, ends = now + rng:NextNumber(rules.Rethink.Min, rules.Rethink.Max) }
	if name == "Bomb" or name == "Hide" then
		tactic.spot = claim(brain, "Attackers", if name == "Hide" then site.corners else site.posts)
		return tactic
	end
	-- one of the ways in that nobody is on yet, if there is one
	local list = if name == "Flank" then behind else ways
	local free = {}
	for _, entry in list do
		if not watched[entry] then
			table.insert(free, entry)
		end
	end
	list = if #free > 0 then free else list
	local entry = list[rng:NextInteger(1, #list)]
	tactic.entry = entry
	if name == "Push" then
		local out = rng:NextNumber(rules.PushOut.Min, rules.PushOut.Max)
		local at = BotSpots.outAlong(entry.route, site.center, out)
		local ahead = BotSpots.outAlong(entry.route, site.center, out + 25)
		if (ahead - at).Magnitude < 3 then
			ahead = at * 2 - site.center -- the end of the way: on past it
		end
		tactic.spot = { position = at, look = ahead + Vector3.yAxis * 3.5 }
		intel.Attackers.claims[brain.bot] = nil
	else
		tactic.spot = claim(brain, "Attackers", entry.spots)
	end
	return tactic
end

-- An attacker with the bomb planted: keeps the defenders off it, not by all staring at it but by sharing out the bomb,
-- their backs and the ways in, and going out to meet them.
local function afterPlant(brain: Brain, now: number, layout: BotSpots.Layout, bomb: { [string]: any }, site: BotSpots.Site)
	local rules = BotConfig.AfterPlantRules
	local root = brain.root
	brain.rush = false -- going in is over: quiet again, until found out
	local defuser = if bomb.user and sideOf(bomb.user) == "Defenders" then bomb.user else nil
	if defuser then
		brain.rush = true
		useFor(brain, "StopDefuse", function()
			return { point = bomb.position }
		end)
		local body, _, theirRoot = living(defuser)
		if body and theirRoot and canSee(brain, brain.head.Position, body, theirRoot.Position) then
			go(brain, nil)
			brain.stopped = true
		else
			go(brain, bomb.position, 5) -- to where it can see them
		end
		brain.look = bomb.position + Vector3.yAxis * 2
		return
	end
	if bomb.explodeAt - now < BombConfig.DefuseTime - 0.5 then
		-- too late for anyone to defuse it: nothing left to guard, and it would be caught in it
		brain.rush = true
		if flat(root.Position - bomb.position).Magnitude < BombConfig.KillRadius + 15 then
			go(brain, layout.attackerSpawn, 4)
		else
			go(brain, nil)
			brain.stopped = true
			brain.look = bomb.position + Vector3.yAxis
		end
		return
	end
	local tactic = brain.tactic
	if not tactic or tactic.site ~= site or (now >= tactic.ends and not brain.target) then
		tactic = pickTactic(brain, now, site)
		brain.tactic = tactic
		brain.holdSince = nil
	end
	brain.character:SetAttribute("BotJob", "AfterPlant" .. tactic.name)
	brain.mayMeet = if tactic.entry then tactic.entry.position else nil
	hold(brain, tactic.spot, brain.level.crouchHold and tactic.name ~= "Push")
	if not brain.arrived then
		return
	end
	if tactic.name == "Push" then
		if not tactic.there then
			tactic.there = true
			tactic.ends = math.min(tactic.ends, now + rules.PushHold)
		end
	elseif tactic.name == "Bomb" then
		-- looks round: the bomb, then one of the ways in, then the bomb again
		if now >= (tactic.glanceAt or 0) then
			tactic.glanceAt = now + rng:NextNumber(rules.Glance.Min, rules.Glance.Max)
			tactic.onBomb = not tactic.onBomb
			local entry = site.entries[rng:NextInteger(1, math.max(#site.entries, 1))]
			tactic.glance = if tactic.onBomb or not entry then bomb.position + Vector3.yAxis else entry.position + Vector3.yAxis * 3.5
		end
		brain.look = tactic.glance
		if not brain.postC4 and (bomb.position - root.Position).Magnitude < 45 then
			brain.postC4 = true
			if chance(brain, "C4Bomb", true) then
				brain.lay = { point = bomb.position, expires = now + 10 } -- set off when they come to defuse
			end
		end
	end
end

---------------------------------------------------------------------
-- Playing together (BotConfig.Retake, Trade and CallOff). In one table: a script can only have 200 locals.
---------------------------------------------------------------------
local teamwork = {}
local PACE = MovementConfig.RunSpeed * MovementConfig.Accelerate / MovementConfig.Friction -- what running gets to

-- Where defenders gather to retake: on one of their ways in, the one that is the least walking for all of them, out of
-- sight of the bomb. Nil if the map has no way in that isn't the attackers'.
function teamwork.gatherAt(site: BotSpots.Site, bomb: Vector3, layout: BotSpots.Layout): Vector3?
	local team = {}
	for _, who in aliveOn("Defenders") do
		local _, _, root = living(who)
		if root and Roster.isBot(who) then
			table.insert(team, root.Position)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { layout.map }
	local best, least = nil, math.huge
	for _, entry in site.entries do
		if entry.from == "Attackers" then
			continue
		end
		local at = nil
		for _, distance in BotConfig.Retake.Gather do
			local try = BotSpots.outAlong(entry.route, bomb, distance)
			at = at or try
			if workspace:Raycast(bomb + Vector3.yAxis * 2, try + Vector3.yAxis * 2 - bomb, params) then
				at = try
				break
			end
		end
		local walk = 0
		for _, from in team do
			walk += (from - at).Magnitude
		end
		if walk < least then
			best, least = at, walk
		end
	end
	return best
end

-- The defenders' retake of this plant: made by the first of them to think about it, and kept up to date by all.
function teamwork.retakeOf(now: number, layout: BotSpots.Layout, bomb: { [string]: any }, site: BotSpots.Site): { [string]: any }
	local info = intel.Defenders
	local retake = info.retake
	if not retake then
		local gather = if rng:NextNumber() < difficulty().teamRetake then teamwork.gatherAt(site, bomb.position, layout) else nil
		retake = { gather = gather, since = now, wentAt = if gather then nil else now, together = gather ~= nil }
		info.retake = retake
	end
	if retake.checkedAt == now then
		return retake -- (another bot did, this frame)
	end
	retake.checkedAt = now
	-- since when someone has been defusing: whether they will make it
	local defusing = bomb.user ~= nil and sideOf(bomb.user) == "Defenders"
	retake.useSince = if defusing then retake.useSince or now else nil
	local alive, there, joined = 0, 0, defusing
	local nearest, nearestAway = nil, math.huge
	for _, who in aliveOn("Defenders") do
		local _, _, root = living(who)
		if not root then
			continue
		end
		local away = (root.Position - bomb.position).Magnitude
		if not Roster.isBot(who) then
			joined = joined or away < BotConfig.Retake.Joined
			continue
		end
		alive += 1
		if retake.gather and flat(root.Position - retake.gather).Magnitude < BotConfig.Retake.Close then
			there += 1
		end
		if away < nearestAway then
			nearest, nearestAway = who, away
		end
	end
	if not retake.wentAt then
		local distance = (retake.gather - bomb.position).Magnitude * 1.4 -- (never a straight line)
		local goes = BotTeam.goesIn({
			now = now,
			since = retake.since,
			latest = BotTeam.latestRetake(bomb.explodeAt, BombConfig.DefuseTime, distance, PACE),
			alive = alive,
			there = there,
			enemies = #aliveOn("Attackers"),
			joined = joined,
		})
		if goes then
			retake.wentAt = now
		end
	end
	-- who defuses: whoever is at it, else the nearest, until they die
	if defusing then
		retake.defuser = bomb.user
	elseif not retake.defuser or not Roster.isBot(retake.defuser) or not living(retake.defuser) then
		retake.defuser = nearest
	end
	return retake
end

-- Covers whoever defuses: from one of the spots attackers would watch the bomb from, looking out at the enemies the team
-- knows of, or else at one way in after another.
function teamwork.cover(brain: Brain, now: number, bomb: { [string]: any }, site: BotSpots.Site)
	if not brain.retakeSpot then
		brain.retakeSpot = claim(brain, "Defenders", if #site.posts > 0 then site.posts else site.holds, site.corners)
	end
	local spot = brain.retakeSpot
	if not spot then
		go(brain, bomb.position, 10)
		return
	end
	hold(brain, spot, brain.level.crouchHold)
	brain.walk = false
	if not brain.arrived then
		return
	end
	local known, distance = nil, 90
	for _, at in knownEnemies("Defenders", 4) do
		local away = (at - brain.root.Position).Magnitude
		if away < distance then
			known, distance = at, away
		end
	end
	if known then
		brain.look = known
		return
	end
	if now >= (brain.glanceAt or 0) or not brain.glance then
		local glance = BotConfig.Retake.Glance
		brain.glanceAt = now + rng:NextNumber(glance.Min, glance.Max)
		local entry = site.entries[rng:NextInteger(1, math.max(#site.entries, 1))]
		brain.glance = if entry then entry.position + Vector3.yAxis * 3.5 else spot.look
	end
	brain.look = brain.glance
end

-- Something to help the way in: a flash or a wall against whoever watches the bomb.
function teamwork.useRetake(brain: Brain, bomb: { [string]: any }, site: BotSpots.Site)
	useFor(brain, "Retake", function()
		local eyes = watchers("Defenders", places(site.posts), bomb.position)
		local first = eyes[1]
		local path = { brain.root.Position + Vector3.yAxis * 1.5, bomb.position + Vector3.yAxis * 2 }
		return { point = if first then first - EYES else bomb.position, lines = BotAim.lines(eyes, path) }
	end)
end

-- A defender's part in the retake, other than defusing. Whether it has one: if not, it goes for the bomb.
function teamwork.retake(brain: Brain, now: number, bomb: { [string]: any }, site: BotSpots.Site, retake: { [string]: any }): boolean
	if not retake.together or bomb.user == brain.bot then
		return false
	end
	local defuser = retake.defuser == brain.bot
	local others = #aliveOn("Defenders") > 1
	if not retake.wentAt or (defuser and others and now - retake.wentAt < BotConfig.Retake.Lead) then
		go(brain, retake.gather, 5)
		if brain.arrived then
			brain.stopped = true
			brain.look = bomb.position + Vector3.yAxis * 3
		end
		brain.character:SetAttribute("BotJob", "RetakeGather")
		return true
	end
	brain.character:SetAttribute("BotJob", if defuser then "RetakeDefuser" else "RetakeCover")
	if defuser then
		return false
	end
	teamwork.cover(brain, now, bomb, site)
	return true
end

-- Someone was killed: the nearest bots on their team go for the killer, if they were killed by someone who could see them
-- (nobody can tell where a grenade or a trap came from).
function teamwork.onKilled(victim: any, killer: any, body: Model?)
	local side = victim and sideOf(victim)
	local killerBody, _, killerRoot, killerHead = living(killer)
	local fell = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if isFfa() or not side or sideOf(killer) == side or not killerBody or not killerRoot or not killerHead or not fell then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { killerBody, body :: Model }
	if workspace:Raycast(killerHead.Position, fell.Position - killerHead.Position, params) then
		return
	end
	local config = BotConfig.Trade
	local near = {}
	for bot, brain in brains do
		local _, _, root = living(bot)
		if root and bot ~= victim and sideOf(bot) == side and not brain.rat and not brain.target then
			local away = (root.Position - fell.Position).Magnitude
			if away < config.Reach and (root.Position - killerRoot.Position).Magnitude < config.KillerReach then
				table.insert(near, { brain = brain, away = away })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.away < b.away
	end)
	local now = os.clock()
	for i = 1, math.min(#near, config.Most) do
		local brain = near[i].brain
		if rng:NextNumber() < brain.level.trade then
			local blur = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * config.Blur
			local starts = now + brain.level.reaction * rng:NextNumber(config.Delay.Min, config.Delay.Max)
			brain.trade = { position = killerRoot.Position + blur, killer = killerBody, starts = starts, expires = starts + config.Time }
		end
	end
end

-- Going for whoever killed a teammate. Whether it is; the bomb comes first, and so does anyone it can see.
function teamwork.trade(brain: Brain, now: number, bomb: { [string]: any }): boolean
	local trade = brain.trade
	if not trade then
		return false
	end
	local humanoid = trade.killer:FindFirstChildOfClass("Humanoid")
	local dead = not trade.killer.Parent or not humanoid or humanoid.Health <= 0
	local busy = bomb.carrier == brain.bot or bomb.user == brain.bot
	if bomb.phase == "planted" and not busy then
		local retake = intel.Defenders.retake
		busy = if sideOf(brain.bot) == "Defenders"
			then bomb.explodeAt - now < BombConfig.DefuseTime + 6 or (retake ~= nil and retake.defuser == brain.bot)
			else bomb.user ~= nil or bomb.explodeAt - now < BombConfig.DefuseTime
	end
	if dead or busy or brain.target or now > trade.expires then
		brain.trade = nil
		return false
	end
	if now < trade.starts then
		return false
	end
	go(brain, trade.position, 5)
	brain.character:SetAttribute("BotJob", "Trade")
	brain.look = trade.position + Vector3.yAxis * 1.5
	brain.hunting = true -- no sneaking: it is only worth it while the killer is still busy
	if brain.arrived then
		trade.expires = math.min(trade.expires, now + 1) -- not there any more: a look round, and back to what it was doing
		brain.stopped = true
	end
	return true
end

-- Keeps count of who dies while the attackers go in.
function teamwork.countDeath(victim: any, body: Model?)
	local plan = intel.Attackers.plan
	local fell = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plan or not plan.executing or not victim or not fell then
		return
	end
	local site: BotSpots.Site = plan.site
	if (fell.Position - site.center).Magnitude > BotConfig.CallOff.Near then
		return
	end
	if sideOf(victim) == "Attackers" then
		plan.lost = (plan.lost or 0) + 1
	elseif sideOf(victim) == "Defenders" then
		plan.won = (plan.won or 0) + 1
	end
end

-- Attackers losing people for nothing on their way in: pulls everyone out, to try another site or way in. Only with a
-- bot carrying the bomb (they follow a person who has it), and never against where a person told them to plant.
function teamwork.considerCallOff(now: number, layout: BotSpots.Layout, plan: { [string]: any }, bomb: { [string]: any })
	if not plan.executing or plan.triedAgain or intel.Attackers.order or bomb.phase ~= "carried" or bomb.user ~= nil then
		return
	end
	local _, _, carrierRoot = living(bomb.carrier)
	if not carrierRoot or not Roster.isBot(bomb.carrier) or Bomb.plantSpot(carrierRoot.Position) then
		return -- on the site already: planting is quicker than leaving
	end
	local config = BotConfig.CallOff
	local ends = liveAt + RoundConfig.RoundTime
	local off = BotTeam.callsOff({
		lost = plan.lost or 0,
		won = plan.won or 0,
		alive = #aliveOn("Attackers"),
		enemies = #aliveOn("Defenders"),
		left = ends - now,
	})
	if not off then
		return
	end
	plan.triedAgain = true -- whichever they choose, they stick with it
	if rng:NextNumber() >= difficulty().callOff then
		return
	end
	local old: BotSpots.Site = plan.site
	local sites, ways = {}, {}
	for _, site in layout.sites do
		if site.name ~= old.name then
			table.insert(sites, site)
		else
			for _, way in site.ways do
				if (way.choke - old.choke).Magnitude > 10 then
					table.insert(ways, way)
				end
			end
		end
	end
	if #sites > 0 and (#ways == 0 or rng:NextNumber() < config.OtherSite) then
		ways = sites[rng:NextInteger(1, #sites)].ways
	end
	if #ways == 0 then
		return -- there is only this way
	end
	plan.site = ways[rng:NextInteger(1, #ways)]
	plan.executing, plan.goneAt, plan.quiet = false, nil, nil
	plan.regroupBy = math.max(math.min(now + config.Regroup, ends - config.PlantBy), now)
	plan.leaving = { center = old.center, to = old.staging, ends = now + 6 }
	intel.Attackers.tasked = false -- fewer of them now: the jobs are shared out again
	for bot, brain in brains do
		if sideOf(bot) == "Attackers" then
			brain.left, brain.lead, brain.trade, brain.job, brain.cover = false, nil, nil, nil, nil
			brain.rush = false
			brain.midWay = nil
			if brain.lurk and brain.lurk.name == plan.site.name then
				brain.lurk = nil -- the others are coming to it
			end
		end
	end
end

-- Whether everyone still alive has got to the new staging point after that.
function teamwork.regrouped(plan: { [string]: any }): boolean
	for bot, brain in brains do
		local _, _, root = living(bot)
		if root and sideOf(bot) == "Attackers" and not brain.lurk then
			if (root.Position - plan.site.staging).Magnitude > BotConfig.CallOff.Close then
				return false
			end
		end
	end
	return true
end

-- Pulling out: first back the way it came, not across the site. Whether it is still on its way out.
function teamwork.leave(brain: Brain, now: number, plan: { [string]: any }): boolean
	local leaving = plan.leaving
	if not leaving or brain.left or plan.executing or brain.lurk then
		return false
	end
	if now > leaving.ends or (brain.root.Position - leaving.center).Magnitude > 50 then
		brain.left = true
		return false
	end
	go(brain, leaving.to, 6)
	if brain.arrived then
		brain.left = true
		return false
	end
	brain.character:SetAttribute("BotJob", "PullOut")
	return true
end

-- An attacker whose way in is through mid goes there first: the shortest way to the site may be another one. Whether it is
-- still on its way there.
function teamwork.throughMid(brain: Brain, now: number, site: BotSpots.Site): boolean
	local via = site.via
	if not via or brain.pastMid or brain.lurk then
		return false
	end
	local config, at = BotConfig.Mid, brain.root.Position
	local late = liveAt + RoundConfig.RoundTime - now < config.TimeLeft
	if late or flat(via - at).Magnitude < config.Reached or (site.center - at).Magnitude < (site.center - via).Magnitude * 0.6 then
		brain.pastMid = true -- (or by the site already)
		return false
	end
	go(brain, via, config.Reached * 0.7)
	brain.mayMeet = via
	brain.character:SetAttribute("BotJob", "ThroughMid")
	return true
end

local function attack(brain: Brain, now: number, layout: BotSpots.Layout, bomb: { [string]: any })
	local bot, level = brain.bot, brain.level
	local plan = attackPlan(layout)
	teamwork.considerCallOff(now, layout, plan, bomb)
	if not intel.Attackers.tasked then
		intel.Attackers.tasked = true
		assignAttackers(bomb)
	end
	-- a person on the team pinged where to plant: everyone goes there now
	local order = intel.Attackers.order
	if order and not order.taken then
		order.taken = true
		if plan.site.name ~= order.site.name then
			plan.site = order.site
		end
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
	if brain.midWay and (order or bomb.carrier == bot) then
		brain.midWay = nil -- it has the bomb now, or they were told where to go: with the others
	end
	local site: BotSpots.Site = brain.midWay or plan.site
	local root = brain.root
	local _, _, carrierRoot = living(bomb.carrier)
	if bomb.carrier and not Roster.isBot(bomb.carrier) and carrierRoot then
		site = BotSpots.nearestSite(carrierRoot.Position) or site -- a person has the bomb: back them up
	end
	if not plan.executing then
		-- (not at once: some barriers are right by it)
		local carrierClose = carrierRoot and not brain.midWay and now - liveAt > 5 and (carrierRoot.Position - site.staging).Magnitude < 18
		local ready = now >= liveAt + plan.delay or carrierClose
		if plan.regroupBy then -- they pulled out of an attack: this time all together
			ready = now >= plan.regroupBy or teamwork.regrouped(plan)
		end
		if ready or bomb.phase == "planted" then
			plan.executing = true
			plan.goneAt = now
			plan.quiet = rng:NextNumber() < BotConfig.Sneak.QuietAttack
		end
	end
	if plan.executing then
		plan.quiet = plan.quiet and now - (brain.revealedAt or -1e9) > 1 -- one found out, and they all run
		brain.rush = not plan.quiet
	end
	brain.mayMeet = site.choke
	-- for the planter, or someone close by covering them: hides them from where defenders come and stand
	local function hidePlanter(): Want
		local at = if carrierRoot then carrierRoot.Position else site.center
		local guesses = {}
		for _, entry in site.entries do
			if entry.from ~= "Attackers" then
				table.insert(guesses, entry.position)
			end
		end
		for i = 1, math.min(#site.holds, 2) do
			table.insert(guesses, site.holds[i].position)
		end
		local eyes = watchers("Attackers", guesses, at)
		return { point = middle(eyes, at), lines = BotAim.lines(eyes, { at }) }
	end
	-- going in: hides the way onto the site from the spots that watch it, or clears them
	local function goingIn(): Want
		local eyes = watchers("Attackers", places(site.holds), site.center)
		local path = { site.choke + EYES, site.choke:Lerp(site.center, 0.5) + EYES, site.center + EYES }
		local first = eyes[1]
		return { point = if first then first - EYES else site.center, lines = BotAim.lines(eyes, path) }
	end

	if bomb.phase == "planted" then
		afterPlant(brain, now, layout, bomb, BotSpots.nearestSite(bomb.position) or site)
		return
	end

	if teamwork.leave(brain, now, plan) then
		return
	end
	local fetching = bomb.phase == "dropped" and nearestAttacker(bomb.position) == bot
	if not order and not fetching and bomb.user ~= bot and teamwork.throughMid(brain, now, site) then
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
			if bomb.user ~= bot and not useFor(brain, "Plant", hidePlanter) and now >= brain.busyUntil then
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
				useFor(brain, "Attack", goingIn) -- (a wall from its own feet can't hide it once it is planting)
				brain.stopped = true
				brain.look = site.center + Vector3.yAxis * 1.5
			end
		else
			go(brain, site.center, 2)
		end
		return
	end

	if fetching then
		go(brain, bomb.position, 1)
		return
	end

	if brain.lurk then
		hold(brain, { position = brain.lurk.staging, look = brain.lurk.choke + Vector3.yAxis * 3 }, false)
		brain.walk, brain.rush = true, false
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
			if not brain.droned then
				brain.droned = true
				if chance(brain, "DroneAhead") then
					sendDrone(brain, site.center, site.route)
				end
			end
		end
		return
	end
	-- straight onto the site through a rift
	if not brain.rifted and (root.Position - site.center).Magnitude < 85 then
		brain.rifted = true
		if chance(brain, "RiftAttack") then
			useRift(brain, site.center)
		end
	end
	if bomb.user ~= nil and bomb.user == bomb.carrier then
		if carrierRoot and (root.Position - carrierRoot.Position).Magnitude < 45 then
			useFor(brain, "Plant", hidePlanter)
		end
	elseif (root.Position - site.choke).Magnitude < 22 then
		useFor(brain, "Attack", goingIn)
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

-- Gives a defender its job, its site and a spot there, whichever it doesn't have yet. `early`: in the buy phase, one it can
-- get to if there is any.
local function defendSpot(brain: Brain, layout: BotSpots.Layout, early: boolean?)
	local info = intel.Defenders
	if not info.tasked then
		info.tasked = true
		assignDefenders(layout)
	end
	if not brain.site then
		info.taken = info.taken or {}
		brain.site = chooseSite(layout, info.taken)
	end
	local site: BotSpots.Site = brain.site
	if brain.spot and brain.spotFor == site then
		return
	end
	local options = if #site.watches > 0 then site.watches else site.holds
	if brain.rat then
		options = site.corners
	elseif brain.job == "Rotator" or brain.job == "Scout" then
		-- back, with room to move, or forward, close to a way in
		local back = brain.job == "Rotator"
		options = table.clone(options)
		table.sort(options, function(a, b)
			local one, other = (a.look - a.position).Magnitude, (b.look - b.position).Magnitude
			return if back then one > other else one < other
		end)
		for i = #options, math.max(math.ceil(#options / 2), 4) + 1, -1 do
			options[i] = nil
		end
	end
	if early then
		-- somewhere it can see a barrier from until they drop, and
		local facing = {}
		for _, spot in options do
			if spot.sees then
				table.insert(facing, spot)
			end
		end
		options = if #facing >= 3 then facing else options
		-- somewhere it can go now, unless that leaves too few to choose from
		local open = {}
		for _, spot in options do
			if not spot.gate then
				table.insert(open, spot)
			end
		end
		options = if #open >= 4 then open else options
	end
	brain.spot = guard.pick(brain, layout, options)
	brain.spotFor = site
	brain.holdSince = nil
end

-- The buy phase: into place, ready for the walls to drop.
local function prepare(brain: Brain, now: number, layout: BotSpots.Layout, side: string)
	local spot, gate: BotSpots.Gate? = nil, nil
	if side == "Attackers" then
		local plan, order = attackPlan(layout), intel.Attackers.order
		local site = brain.lurk or brain.midWay or plan.site
		if order and order.site.name ~= plan.site.name then
			site = order.site
		end
		gate = site.gate
	else
		defendSpot(brain, layout, true)
		spot, gate = brain.spot.waiting or brain.spot, brain.spot.gate -- (facing the barriers)
	end
	if gate then
		if brain.gate ~= gate then
			brain.gate, brain.gateSpot = gate, claim(brain, side, gate.spots, nil, intel[side].gateClaims)
		end
		spot = brain.gateSpot
	end
	if not spot then -- no barriers on this map: attackers stay at their spawn
		go(brain, nil)
		brain.look = layout.defenderSpawn + Vector3.yAxis * 4
		return
	end
	hold(brain, spot, false)
	brain.walk = false -- nobody is near enough to hear
end

---------------------------------------------------------------------
-- Rotating: defenders going to help where there is a gunfight (BotConfig.Rotate)
---------------------------------------------------------------------
local rotation = {}

-- Something at `at` that sounds like a fight. It counts for the site it is at, unless it is nearer to mid.
function rotation.add(at: Vector3, heat: number)
	local layout = BotSpots.get()
	if not layout or #layout.sites < 2 then
		return
	end
	local config = BotConfig.Rotate
	local best, nearest = nil, math.huge
	for _, site in layout.sites do
		local toCenter, toChoke = (site.center - at).Magnitude, (site.choke - at).Magnitude
		if (toCenter < config.Near or toChoke < 30) and toCenter < nearest then
			best, nearest = site, toCenter
		end
	end
	if not best or (layout.mid and (layout.mid.center - at).Magnitude < nearest) then
		return
	end
	local info, now = intel.Defenders, os.clock()
	info.fights = info.fights or {}
	info.fights[best] = { heat = math.min(rotation.heat(best, now) + heat, config.Most), time = now }
end

-- How hot the fighting at a site is by now.
function rotation.heat(site: BotSpots.Site, now: number): number
	local fights = intel.Defenders.fights
	local fight = fights and fights[site]
	return if fight then math.max(fight.heat - (now - fight.time) * BotConfig.Rotate.Cools, 0) else 0
end

-- Someone shot: the team knows if it was one of them, fighting, or if any of them can hear it.
function rotation.shot(shooter: any, origin: Vector3)
	local side = sideOf(shooter)
	if side ~= "Attackers" and side ~= "Defenders" then
		return
	end
	local info, now = intel.Defenders, os.clock()
	info.shooters = info.shooters or {}
	if now < (info.shooters[shooter] or 0) then
		return
	end
	if side == "Defenders" then
		local brain = brains[shooter]
		if brain and not brain.target then
			return -- shooting at nobody
		end
	else
		local heard = false
		for _, who in aliveOn("Defenders") do
			local _, _, root = living(who)
			if root and (root.Position - origin).Magnitude < HEARING then
				heard = true
				break
			end
		end
		if not heard then
			return
		end
	end
	info.shooters[shooter] = now + BotConfig.Rotate.ShooterEvery
	rotation.add(origin, BotConfig.Rotate.Shooter)
end

-- Someone died: the other sites hear of it when it was a defender, or a defender did it.
function rotation.died(victim: any, killer: any, body: Model?)
	local fell = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not fell or not victim then
		return
	end
	if sideOf(victim) == "Defenders" then
		rotation.add(fell.Position, BotConfig.Rotate.Death)
	elseif killer and sideOf(killer) == "Defenders" then
		rotation.add(fell.Position, BotConfig.Rotate.Kill)
	end
end

-- How many living defenders are on a site, or holding it: people by where they are, bots by where they belong. Without
-- `except`, and without any on their way round to flank.
function rotation.holding(site: BotSpots.Site, except: any?): number
	local count = 0
	for _, who in aliveOn("Defenders") do
		local brain = brains[who]
		local _, _, root = living(who)
		if who == except or not root then
			continue
		elseif brain then
			count += if brain.site == site and not brain.flank then 1 else 0
		elseif (root.Position - site.center).Magnitude < BotConfig.Rotate.Near then
			count += 1
		end
	end
	return count
end

-- Whether it can leave its site: someone stays, unless most of the attackers are known to be where the fight is.
function rotation.canLeave(brain: Brain, layout: BotSpots.Layout, to: BotSpots.Site): boolean
	local config = BotConfig.Rotate
	if brain.site == layout.mid or rotation.holding(brain.site, brain.bot) >= config.Stay then
		return true
	end
	local there = 0
	for _, at in knownEnemies("Defenders", 6) do
		if (at - to.center).Magnitude < config.Near then
			there += 1
		end
	end
	return there > 0 and there >= #aliveOn("Attackers") * config.AllIn
end

-- Where a defender should be: decides to go to a fight, sets off when it has taken that in, and goes back once it is over.
-- `hot`: where attackers were seen or heard the most just now.
function rotation.update(brain: Brain, now: number, layout: BotSpots.Layout, hot: BotSpots.Site?)
	local config = BotConfig.Rotate
	if brain.rat then
		brain.rotate = nil
		return
	end
	local fight, most = nil, config.Fight
	for _, site in layout.sites do
		local heat = rotation.heat(site, now)
		if heat >= most then
			fight, most = site, heat
		end
	end
	if fight ~= brain.site and rotation.heat(brain.site, now) >= config.Fight then
		fight = brain.site -- enough to do here
	end
	local trouble = fight or hot
	if hot == brain.site then
		trouble = hot -- (never away from attackers at its own site)
	end
	if trouble then
		intel.Defenders.troubled = intel.Defenders.troubled or {}
		intel.Defenders.troubled[trouble] = now
	end
	local rotate = brain.rotate
	if rotate and now - rotate.last > config.Same then
		brain.rotate, rotate = nil, nil -- that is over: the next one is decided anew
	end
	if trouble == brain.site then
		brain.rotate = nil
		return
	end
	local job = config.Jobs[brain.job] or config.Jobs.Anchor
	if trouble and (trouble == fight or not job.FightOnly) then
		if not rotate or rotate.site ~= trouble then
			rotate = {
				site = trouble,
				goes = rng:NextNumber() < job.Chance,
				at = now + brain.level.rotateDelay * job.Delay * rng:NextNumber(config.Vary.Min, config.Vary.Max),
			}
			brain.rotate = rotate
		end
		rotate.last = now
	end
	if rotate then
		if rotate.goes and now >= rotate.at and not brain.target and rotation.canLeave(brain, layout, rotate.site) then
			brain.home = brain.home or brain.site
			brain.site, brain.spot = rotate.site, nil
			brain.rotating, brain.rotate = true, nil
		end
		return
	end
	-- it went to help, and it has been quiet since
	local home = brain.home
	if not home or home == brain.site then
		brain.home = nil
	elseif not trouble and not brain.target and now - ((intel.Defenders.troubled or {})[brain.site] or 0) > config.Back then
		if rotation.holding(home) < rotation.holding(brain.site, brain.bot) then
			brain.site, brain.spot = home, nil
		end
		brain.home = nil
	end
end

local function defend(brain: Brain, now: number, layout: BotSpots.Layout, bomb: { [string]: any })
	local bot, level = brain.bot, brain.level
	local root = brain.root
	if bomb.phase == "planted" then
		brain.flank = nil
		local left = bomb.explodeAt - now
		local defusing = bomb.user == bot
		local site = BotSpots.nearestSite(bomb.position) or layout.sites[1]
		local retake = teamwork.retakeOf(now, layout, bomb, site)
		-- a teammate already at it who will make it gets covered to the end
		local saved = retake.useSince ~= nil and retake.useSince + BombConfig.DefuseTime < bomb.explodeAt
		if not defusing and not saved and left < BombConfig.DefuseTime + 0.5 then
			go(brain, layout.defenderSpawn, 4) -- no time to defuse: save itself
			return
		end
		if teamwork.retake(brain, now, bomb, site, retake) then
			if retake.wentAt and (bomb.position - root.Position).Magnitude < 60 then
				teamwork.useRetake(brain, bomb, site)
			end
			return
		end
		local distance = (bomb.position - root.Position).Magnitude
		local clear = not brain.target and now - (brain.lastSawEnemy or 0) > 1.2
		if distance < BombConfig.DefuseRange - 1.5 and (clear or defusing) then
			brain.stopped = true
			brain.look = bomb.position
			if not defusing then
				local hid = left > BombConfig.DefuseTime + 3
					and useFor(brain, "Defuse", function()
						local eyes = watchers("Defenders", places(site.posts), bomb.position)
						return { point = middle(eyes, bomb.position), lines = BotAim.lines(eyes, { bomb.position + Vector3.yAxis * 2 }) }
					end)
				if bomb.user == nil and not hid and now >= brain.busyUntil then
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
		if distance > 30 and not brain.rifted then
			brain.rifted = true
			if chance(brain, "RiftRetake") then
				useRift(brain, bomb.position)
			end
		end
		if distance < 45 and distance > 12 then
			teamwork.useRetake(brain, bomb, site)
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

	defendSpot(brain, layout)
	local job = brain.job or "Anchor"
	brain.character:SetAttribute("BotJob", job)
	local hot = hottestSite(layout, now)
	considerFlank(brain, now, layout, hot)
	if flank(brain, hot) then
		return
	end
	rotation.update(brain, now, layout, hot)
	local site: BotSpots.Site = brain.site
	brain.mayMeet = if now - liveAt > 4 then site.choke else nil -- nobody can have got there before that
	defendSpot(brain, layout) -- (another site, or time for another angle)
	hold(brain, brain.spot, brain.rat or level.crouchHold)
	if brain.rotating then
		if brain.arrived or (site.center - root.Position).Magnitude < BotConfig.Sneak.Near then
			brain.rotating = false
		else
			brain.rush, brain.walk = true, false -- no use being quiet until it is nearly there
			brain.character:SetAttribute("BotJob", "Rotating")
		end
	end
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
		local sure = job == "Scout" -- the scout always sets up
		if not setUp.cam then
			setUp.cam = true
			if chance(brain, "Dropcam", sure) then
				placeCam(brain, site.choke)
			end
		elseif not setUp.c4 then
			setUp.c4 = true
			if chance(brain, "C4Choke", true) then
				brain.lay = { point = site.choke, expires = now + 10 }
			end
		elseif not setUp.drone then
			setUp.drone = true
			-- a look out the way the attackers come
			if chance(brain, "DroneOut", sure) and site.route then
				local outward = {}
				for i = #site.route, 1, -1 do
					table.insert(outward, site.route[i])
				end
				sendDrone(brain, site.staging, outward)
			end
		end
	end
	-- attackers at its choke: slow them down
	if brain.arrived then
		local coming = nil
		for _, at in knownEnemies("Defenders", 2) do
			if (at - site.choke).Magnitude < 22 then
				coming = at
				break
			end
		end
		if coming then
			useFor(brain, "Hold", function()
				local eyes = watchers("Defenders", { coming }, site.choke)
				-- what to hide from them: the site, and whoever is holding it
				return { point = coming - EYES, lines = BotAim.lines(eyes, { site.center + EYES, brain.head.Position }) }
			end)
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
	brain.crouch = brain.crouchFight == true and distance > 35
	-- something to win it with, or to get away
	if now >= brain.reactAt then
		local losing = brain.humanoid.Health <= BotConfig.AbilityRules.LowHealth
		useFor(brain, if losing then "Losing" else "Fight", function()
			return {
				point = target.root.Position - Vector3.yAxis * 2,
				lines = BotAim.lines({ target.head.Position }, { brain.head.Position }),
			}
		end)
	end
	considerBomber(brain, now)
end

-- Every frame in a gunfight, for the ones that counter-strafe: stop (a tap the other way) -> shoot while still
-- -> step aside (hard ones only) -> stop again. Stopped is what makes the shots accurate; moving is what makes
-- it hard to hit, so it never does both.
local function fight(brain: Brain, now: number)
	local target, level = brain.target, brain.level
	if not target or not level.counterStrafe or brain.fall then
		brain.fs = nil
		return
	end
	if now < brain.reactAt then
		return -- still taking it in: carries on as before
	end
	local root = brain.root
	local away = flat(target.root.Position - root.Position)
	local tool = Held.get(brain.bot)
	local empty = tool ~= nil and (tool:GetAttribute("Reloading") == true or tool:GetAttribute("Ammo") == 0)
	if empty and away.Magnitude > 6 and not brain.holdFire then
		-- nothing to shoot with: no use standing still, so it keeps stepping from side to side
		if now >= (brain.dodgeAt or 0) then
			brain.dodgeAt = now + rng:NextNumber(0.35, 0.75)
			brain.strafeSign = -(brain.strafeSign or -1)
		end
		local side = Vector3.new(-away.Unit.Z, 0, away.Unit.X) * brain.strafeSign
		if workspace:Raycast(root.Position + Vector3.yAxis, side * 3.5, brain.params) then
			brain.strafeSign = -brain.strafeSign
			side = -side
		end
		brain.fs = nil
		brain.strafe, brain.halt, brain.crouch = side, false, false
		return
	end
	local canStrafe = level.strafe and away.Magnitude > 10 and not (brain.crouchFight and away.Magnitude > 35)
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
		local fired = brain.lastShot >= brain.fsAt and (brain.burstLeft or 0) == 0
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
		brain.aimWalk = nil -- steps aside at full speed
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
			brain.heard, brain.heardAt, brain.heardSteps = origin, now, false
			local character = who and who.Character
			local mine = sideOf(bot)
			if character and mine and not loud then
				intelOf(mine).seen[character] = { position = origin, time = now }
			end
			-- louder and closer is harder to ignore
			local near = 1 - (root.Position - origin).Magnitude / radius * 0.5
			if not brain.lead and rng:NextNumber() < curiosity * brain.style.Curiosity * near * (if loud then 1.2 else 1) then
				brain.lead = { position = origin, expires = now + LEAD_TIME, arrived = nil }
			end
		end
	end
end

---------------------------------------------------------------------
-- Footsteps (BotConfig.Footsteps)
---------------------------------------------------------------------
local footsteps = {
	Config = require(Shared.FootstepConfig),
	LANDS = 22, -- studs a second downward that make a landing: more than going down any ramp, less than a jump on the flat
	moving = setmetatable({}, { __mode = "k" }) :: any, -- by character: studs since the last step, and how fast it is falling
}

-- One bot hears an enemy at `at`: about where, a moment later. It turns to it, tells its team, and may go to see.
function footsteps.notice(brain: Brain, who: any, character: Model, at: Vector3, distance: number)
	local config, level = BotConfig.Footsteps, brain.level
	local body = brain.character
	local blur = distance * level.stepBlur * math.sqrt(rng:NextNumber())
	local angle = rng:NextNumber(0, math.pi * 2)
	local place = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * blur
	task.delay(level.reaction, function()
		if brain.character ~= body or not living(brain.bot) or not living(who) or who.Character ~= character then
			return
		end
		local now = os.clock()
		brain.heard, brain.heardAt, brain.heardSteps = place, now, true
		local side = sideOf(brain.bot)
		if side then
			local seen = intelOf(side).seen
			local known = seen[character]
			if not known or now - known.time > 1 then -- (someone who sees them knows better)
				seen[character] = { position = place, time = now }
			end
		end
		local lead = brain.lead
		if lead then
			if lead.steps == character then
				lead.position, lead.arrived = place, nil -- follows them
			end
			return
		end
		if brain.target or brain.rush or brain.rat or brain.fall or now < (brain.stepsAt or 0) then
			return
		end
		brain.stepsAt = now + config.LookEvery
		local curiosity = CURIOSITY[math.clamp(math.round(tonumber(FLAGS.AI_DIFFICULTY) or 2), 1, 3)]
		if rng:NextNumber() < curiosity * brain.style.Curiosity * config.Curiosity then
			brain.lead = { position = place, expires = now + LEAD_TIME, steps = character }
		end
	end)
end

-- `who` was heard at `at`: by each bot against them that is near enough. `loud`: times as far as a step.
function footsteps.heard(who: any, character: Model, at: Vector3, loud: number, now: number)
	local side, config = sideOf(who), BotConfig.Footsteps
	for bot, brain in brains do
		if bot == who or brain.character == nil or sideOf(bot) == side or not living(bot) then
			continue
		end
		if brain.target and brain.target.character == character then
			continue -- it can see them
		end
		local reach = brain.level.hearSteps * loud
		if flat(brain.velocity or Vector3.zero).Magnitude > footsteps.Config.SilentSpeed then
			reach *= config.Running
		end
		local offset = at - brain.head.Position
		local distance = offset.Magnitude
		if distance > reach then
			continue
		end
		local placed = brain.placed
		if not placed then
			placed = setmetatable({}, { __mode = "k" })
			brain.placed = placed
		end
		if now < (placed[character] or 0) then
			continue
		end
		if distance > reach * config.Walls then
			local wall = workspace:Raycast(brain.head.Position, offset, brain.params)
			if wall and not wall.Instance:IsDescendantOf(character) then
				continue
			end
		end
		placed[character] = now + config.Every
		footsteps.notice(brain, who, character, at, distance)
	end
end

-- Works out everyone's steps and landings from how they move, as FootstepController does for players' ears.
function footsteps.update(now: number, dt: number)
	if GrenadeService:isLocked() then
		return -- the buy phase: nobody hears the other side yet
	end
	for _, who in Roster.all() do
		local character, _, root = living(who)
		if not character or not root or not sideOf(who) or who:GetAttribute("InTutorial") then
			continue
		end
		local state = footsteps.moving[character]
		if not state then
			state = { far = 0, fall = 0 }
			footsteps.moving[character] = state
		end
		local velocity = root.AssemblyLinearVelocity
		if velocity.Y < -1 then
			state.fall = math.max(state.fall, -velocity.Y)
		elseif state.fall > 0 then
			local landed = state.fall >= footsteps.LANDS
			state.fall = 0
			if landed then
				state.far = 0
				footsteps.heard(who, character, root.Position, BotConfig.Footsteps.Landing, now)
				continue
			end
		end
		local speed = flat(velocity).Magnitude
		if speed <= footsteps.Config.SilentSpeed or math.abs(velocity.Y) > 12 then
			state.far = 0 -- quiet, or in the air
			continue
		end
		state.far += speed * dt
		if state.far >= 1.5 + 0.2 * speed then
			state.far = 0
			footsteps.heard(who, character, root.Position, 1, now)
		end
	end
end

-- Whether enemies know where it is: it is fighting, or a moment ago shot, was hurt, or was scanned.
local function isRevealed(brain: Brain, now: number): boolean
	return brain.target ~= nil or brain.hunting == true or now - (brain.revealedAt or -1e9) < BotConfig.Sneak.RevealedFor
end

-- Aiming down sights at someone in sight who is far enough to be worth it (it slows it to the gun's aim walk
-- speed, like anyone), and sneaking: only near where enemies may be, and only as long as they don't know where it is.
local ADS_FROM = 22 -- studs: closer than this it fires from the hip
local function decidePace(brain: Brain, now: number, bomb: any)
	local tool, cfg = heldGun(brain)
	local target = brain.target
	local aim = false
	if target and tool and cfg and not brain.holdFire and not tool:GetAttribute("Reloading") and not GunService:isDrawing(tool) and ((tool:GetAttribute("Ammo") or 0) :: number) > 0 then
		local distance = (target.root.Position - brain.root.Position).Magnitude
		aim = distance > ADS_FROM
	end
	brain.aim = aim
	brain.aimWalk = if aim and cfg then cfg.AimWalkSpeed else nil
	if aim then
		brain.aimedAt = now
	end
	-- losing sight of them for a moment, the gun stays up instead of going down and up again
	aim = aim or (brain.aiming == true and tool ~= nil and not tool:GetAttribute("Reloading") and now - (brain.aimedAt or -1e9) < 0.8)
	if aim ~= brain.aiming then
		brain.aiming = aim
		brain.aimingSince = now
		brain.character:SetAttribute("Aiming", aim)
	end
	local since = math.min(now - (brain.pacedAt or now), 0.3) -- since the last time
	brain.pacedAt = now
	local side = sideOf(brain.bot) :: string
	if isRevealed(brain, now) or brain.rush or brain.bomber or (bomb.phase == "planted" and side == "Defenders") then
		brain.walk = false -- no use being quiet, or no time
		return
	end
	if brain.walk or brain.crouch then
		return
	end
	if now < (brain.sneakUntil or 0) then
		brain.walk = true
		return
	end
	local config = BotConfig.Sneak
	local at = brain.root.Position
	local function near(point: Vector3?): boolean
		return point ~= nil and flat(point - at).Magnitude < config.Near
	end
	local close = near(brain.lead and brain.lead.position)
		or near(brain.mayMeet)
		or (near(brain.heard) and now - (brain.heardAt or -1e9) < config.Suspect)
	if not close then
		for _, enemy in knownEnemies(side, config.Suspect) do
			close = close or near(enemy)
		end
	end
	if not close then
		brain.sneakTime = 0
	elseif brain.sneakTime < config.MaxTime then
		brain.walk = true
		if flat(brain.root.AssemblyLinearVelocity).Magnitude > 2 then
			brain.sneakTime += since
		end
	end
end

-- It won a gunfight, and there is nobody else in sight: quiet again, or on to the next one (BotConfig.AfterWin).
local function afterWin(brain: Brain, now: number, bomb: any)
	if not brain.wonAt or brain.target or now - brain.wonAt < 0.6 then
		return
	end
	brain.wonAt = nil
	local side = sideOf(brain.bot)
	if not side or bomb.carrier == brain.bot or bomb.user == brain.bot or (side == "Defenders" and bomb.phase == "planted") then
		return -- it has something to get on with
	end
	local config = BotConfig.AfterWin
	local nearest, distance = nil, config.FightReach
	for _, at in knownEnemies(side, BotConfig.Sneak.Suspect) do
		local away = (at - brain.root.Position).Magnitude
		if away < distance then
			nearest, distance = at, away
		end
	end
	local fight = if nearest then config.Fight * brain.style.Fight else 0
	if brain.humanoid.Health <= config.LowHealth then
		fight *= config.LowHealthFight
	end
	if not isFfa() and #aliveOn(if side == "Attackers" then "Defenders" else "Attackers") > #aliveOn(side) then
		fight *= config.OutnumberedFight
	end
	if nearest and BotAim.pick({ Sneak = config.Sneak, Fight = fight }, rng) == "Fight" then
		brain.lead = { position = nearest, expires = now + LEAD_TIME, hunt = true }
		return
	end
	brain.lead, brain.revealedAt = nil, nil
	brain.sneakUntil = now + config.SneakTime
	brain.sneakTime = 0
	brain.spot, brain.tactic = nil, nil -- they know where the shots came from: somewhere else now
end

-- Whether a real player is on this bot's team.
local function withPlayer(bot: any): boolean
	for _, player in Players:GetPlayers() do
		if player.Team ~= nil and player.Team == bot.Team then
			return true
		end
	end
	return false
end

-- Its C4 only goes as far as an underhand toss, so it walks up to where the charge should lie (brain.lay) and tosses it
-- from there. Whether it is on its way; an enemy near, or too long a walk, and it leaves it.
local function layC4(brain: Brain, now: number): boolean
	local lay = brain.lay
	if not lay then
		return false
	end
	local trap = gadgetTool(brain.bot, "BearTrap") ~= nil
	if brain.target or now > lay.expires or not (trap or gadgetTool(brain.bot, "C4")) then
		brain.lay = nil
		return false
	end
	local eyes = brain.head.Position
	local spot = lay.point + Vector3.yAxis
	if flat(spot - eyes).Magnitude <= (if trap then TRAP_REACH else C4_REACH) and not workspace:Raycast(eyes, spot - eyes, brain.params) then
		if (if trap then layTrap(brain, lay.point) else throwC4(brain, lay.point)) then
			brain.lay = nil
		end
		go(brain, nil)
		brain.stopped = true
	else
		go(brain, lay.point, if trap then 1.5 else 3)
	end
	brain.look = spot
	return true
end

-- Where the enemy it last fought went out of sight, for as long as it remembers them: not once they are dead, or it has
-- been there and found nobody. A teammate seeing or hearing them since moves it.
local remembered = {}
function remembered.at(brain: Brain, now: number): Vector3?
	local last = brain.lastSeen
	if not last then
		return nil
	end
	local humanoid = if last.character.Parent then last.character:FindFirstChildOfClass("Humanoid") else nil
	if
		not humanoid
		or humanoid.Health <= 0
		or now - last.time >= brain.level.remember
		or (not brain.target and flat(last.position - brain.root.Position).Magnitude < BotConfig.Remember.Reached)
	then
		brain.lastSeen = nil
		return nil
	end
	local side = sideOf(brain.bot)
	local sighting = if side then intelOf(side).seen[last.character] else nil
	return if sighting and sighting.time > last.time then sighting.position else last.position
end

-- With nobody in sight: watches the corner they went behind, then maybe goes to look, then keeps glancing back.
-- Whether it is looking there now.
function remembered.watch(brain: Brain, now: number, bomb: { [string]: any }): boolean
	local at = remembered.at(brain, now)
	if not at or bomb.user == brain.bot then
		return false
	end
	local level, last, config = brain.level, brain.lastSeen, BotConfig.Remember
	local since = now - last.time
	local corner = at + Vector3.yAxis * 1.5
	-- the bomb, an attack going in or the clock don't wait for one enemy
	local side = sideOf(brain.bot)
	local hurry = brain.rush
		or isFfa()
		or bomb.carrier == brain.bot
		or (bomb.phase == "planted" and side == "Defenders")
		or (bomb.phase ~= "planted" and side == "Attackers" and liveAt + RoundConfig.RoundTime - now < config.Hurry)
	if since < (if hurry then level.memory * 0.5 else level.watch) then
		brain.look = corner
		if not brain.stopped and (level.counterStrafe or not hurry) then
			brain.halt = true -- holds the angle
		end
		return true
	end
	if not hurry and not last.checked then
		last.checked = true
		if not brain.rat and not brain.lead and rng:NextNumber() < level.checkCorner then
			brain.lead = { position = at, expires = now + LEAD_TIME }
		end
	end
	if now >= (last.glanceAt or 0) then
		last.back = not last.back
		local range = if last.back then config.Back else config.Away
		last.glanceAt = now + rng:NextNumber(range.Min, range.Max)
	end
	if last.back then
		brain.look = corner
	end
	return last.back
end

---------------------------------------------------------------------
-- Staying alive in a gunfight (BotConfig.Survive)
---------------------------------------------------------------------
local survive = {}

-- Whether something solid (not a body) is between `at` and the eyes of its target.
function survive.hidden(brain: Brain, at: Vector3, target: any): boolean
	local hit = workspace:Raycast(at, target.head.Position - at, brain.params)
	if not hit or hit.Instance:IsDescendantOf(target.character) then
		return false
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return not (model and model:FindFirstChildOfClass("Humanoid"))
end

-- The nearest place it can walk straight to where its target can't see it, on the floor. Nil if there is none.
function survive.cover(brain: Brain, target: any): Vector3?
	local from = brain.root.Position
	local side = sideOf(brain.bot)
	local others = if side then knownEnemies(side, 2) else {}
	local turn = rng:NextNumber(0, math.pi * 2)
	local best, least = nil, math.huge
	for _, reach in BotConfig.Survive.Reach do
		for i = 0, 11 do
			local angle = turn + i * math.pi / 6
			local way = Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
			local floor = workspace:Raycast(from + way + Vector3.yAxis, Vector3.yAxis * -7, brain.params)
			if not floor or math.abs(floor.Position.Y + 3 - from.Y) > 2.5 then
				continue
			end
			local at = floor.Position
			-- standing or not, and room to walk there: past its own width, so it doesn't end up in the wall
			if
				not survive.hidden(brain, at + Vector3.yAxis * 1.5, target)
				or not survive.hidden(brain, at + Vector3.yAxis * 4.8, target)
				or workspace:Raycast(from, way + way.Unit * 1.5, brain.params)
				or workspace:Raycast(from - Vector3.yAxis * 2, way + way.Unit * 1.5, brain.params) -- (low things too)
				or not workspace:Raycast(from + way / 2, Vector3.yAxis * -7, brain.params) -- a gap in the floor
			then
				continue
			end
			local score = reach
			for _, eyes in others do -- better one that hides it from the rest too
				if not workspace:Raycast(at + Vector3.yAxis * 4, eyes - at - Vector3.yAxis * 4, brain.params) then
					score += 6
				end
			end
			if score < least then
				best, least = at, score
			end
		end
		if best and least <= reach then
			break -- further off is no better
		end
	end
	return best
end

-- Whether it has something to do that is worth more than its life: the bomb, about to be lost or won.
function survive.committed(brain: Brain, now: number, bomb: { [string]: any }): boolean
	if bomb.user == brain.bot or brain.bomber then
		return true
	end
	if bomb.phase ~= "planted" then
		return false
	end
	return if sideOf(brain.bot) == "Defenders"
		then bomb.explodeAt - now < BombConfig.DefuseTime + 8
		else bomb.user ~= nil
end

function survive.start(brain: Brain, now: number, why: string): boolean
	local target = brain.target
	local spot = survive.cover(brain, target)
	if not spot then
		return false
	end
	local distance = flat(spot - brain.root.Position).Magnitude
	brain.fall = {
		why = why,
		spot = spot,
		enemy = target.head.Position,
		started = now,
		expires = now + distance / PACE * 1.6 + 0.7,
		way = { { Position = spot, Action = Enum.PathWaypointAction.Walk } },
	}
	return true
end

-- In a gunfight, after it has aimed: whether its gun ran empty or it is badly hurt, and what it does about that.
function survive.decide(brain: Brain, now: number, bomb: { [string]: any })
	local target, level, config = brain.target, brain.level, BotConfig.Survive
	local tool = heldGun(brain)
	if not target or not tool or now < brain.busyUntil or survive.committed(brain, now, bomb) then
		return
	end
	local distance = (target.root.Position - brain.root.Position).Magnitude
	local empty = tool:GetAttribute("Reloading") == true or ((tool:GetAttribute("Ammo") or 0) :: number) <= 0
	if not empty then
		brain.emptied = false
	elseif not brain.emptied then
		brain.emptied = true -- decided once each time it runs out
		brain.crouchFight = false
		local main, sidearm = gunsOf(brain.bot)
		local loaded = sidearm ~= nil and tool == main and ((sidearm:GetAttribute("Ammo") or 0) :: number) > 0
		if loaded and distance < config.SwapWithin and not tool:GetAttribute("Reloading") and rng:NextNumber() < level.swapSidearm then
			brain.useSidearm = true
			return
		end
		if rng:NextNumber() < level.coverReload and survive.start(brain, now, "reload") then
			return
		end
	end
	if
		brain.humanoid.Health <= config.LowHealth
		and brain.hurtAt
		and now - brain.hurtAt < 1
		and distance > config.BackOffFrom
		and now >= (brain.backOffAt or 0)
	then
		brain.backOffAt = now + config.BackOffEvery
		if rng:NextNumber() < level.backOff then
			survive.start(brain, now, "hurt")
		end
	end
end

-- Getting behind something, and waiting there. Whether it is, and has taken the decision over.
function survive.falling(brain: Brain, now: number, bomb: { [string]: any }): boolean
	local fall = brain.fall
	if not fall then
		return false
	end
	local function over(): boolean
		brain.fall = nil
		brain.character:SetAttribute("BotJob", brain.job)
		return false
	end
	if survive.committed(brain, now, bomb) then
		return over()
	end
	local tool, cfg = heldGun(brain)
	local ammo = if tool then (tool:GetAttribute("Ammo") or 0) :: number else 0
	local loaded = tool ~= nil and ammo > 0 and not tool:GetAttribute("Reloading")
	if not fall.there and flat(fall.spot - brain.root.Position).Magnitude <= 2 then
		local wait = BotConfig.Survive.Wait
		fall.there = now
		fall.ends = now + (if fall.why == "reload" then 6 else rng:NextNumber(wait.Min, wait.Max))
	end
	if fall.there then
		if brain.target and now - fall.there > 0.25 then
			return over() -- they came round after it: it has to fight
		elseif fall.why == "reload" and loaded then
			return over() -- (it still remembers which corner they were behind)
		elseif now >= fall.ends then
			if fall.why == "hurt" then
				brain.spot, brain.tactic = nil, nil -- comes back from somewhere else
			end
			return over()
		end
		go(brain, nil)
		brain.stopped = true
		if tool and cfg and ammo < cfg.MagSize * BotConfig.Survive.TopUp then
			GunService:reload(brain.bot)
		end
	else
		if now > fall.expires then
			return over() -- something is in the way
		end
		brain.goal, brain.tolerance, brain.arrived = fall.spot, 1.2, false
		if now - fall.started < 0.5 then -- straight there: no time to look for a path (or for an older one to come in)
			brain.pathGoal, brain.repathAt = fall.spot, now + 4
			brain.waypoints, brain.waypoint = fall.way, 1
		end
		brain.holdFire = true -- it is running
	end
	brain.character:SetAttribute("BotJob", "TakeCover")
	brain.look = (remembered.at(brain, now) or fall.enemy - Vector3.yAxis * 1.5) + Vector3.yAxis * 1.5
	if brain.crouched then
		brain.crouched = false
		brain.stoodAt = now
		brain.character:SetAttribute(CharacterPose.CrouchAttribute, false)
	end
	return true
end

local function think(brain: Brain, now: number)
	local bot = brain.bot
	local side = sideOf(bot)
	brain.halt, brain.strafe, brain.stopped, brain.walk, brain.crouch = false, nil, false, false, false
	brain.aim = false
	brain.look, brain.aimPoint, brain.holdFire = nil, nil, false
	brain.rush, brain.hunting, brain.mayMeet = false, false, nil
	if not side then
		go(brain, nil)
		return
	end
	local layout = BotSpots.get()
	if GrenadeService:isLocked() then -- the buy phase
		if not brain.bought then
			brain.bought = true
			if FLAGS.MATCHES_ENABLED then
				-- with a player on its team it holds on to its credits for a while, in case they ask it for a gun
				local wait = if FLAGS.MODE == "quickplay" then rng:NextNumber(0.3, 2) -- (its buy phase is short)
					elseif withPlayer(bot) then rng:NextNumber(14, 19)
					else rng:NextNumber(0.5, 3)
				task.delay(wait, function()
					if living(bot) then
						MatchService:botBuy(bot)
					end
				end)
			end
		end
		equipBest(brain)
		if layout and now >= lockedAt + SET_OFF + (brain.slot % 5) * 0.35 then
			prepare(brain, now, layout, side)
			return
		end
		go(brain, nil)
		if layout then
			local toward = if side == "Attackers" then layout.defenderSpawn else layout.attackerSpawn
			brain.look = if side == "Defenders" and layout.spawnLook then layout.spawnLook else toward + Vector3.yAxis * 4
		end
		return
	end
	perceive(brain, now)
	local phase, position, carrier, explodeAt, user = BombService:status()
	local bomb = { phase = phase, position = position, carrier = carrier, explodeAt = explodeAt, user = user }
	if AbilityService:isRevealed(bot) then
		brain.revealedAt = now -- scanned
	end
	afterWin(brain, now, bomb)
	if devices(brain, now) then
		brain.stopped, brain.holdFire = true, true -- driving its drone
		weapons(brain, now)
		return
	end
	if brain.bomber and bomberRun(brain, now) then
		return -- running at someone with the pin out
	end
	if survive.falling(brain, now, bomb) then
		if brain.target then
			engage(brain, now) -- backs away facing them, and may cover itself with something
			brain.crouch = false
		end
		weapons(brain, now)
		decidePace(brain, now, bomb)
		return
	end
	if bomb.user ~= bot and spray(brain, now) then
		weapons(brain, now)
		decidePace(brain, now, bomb)
		return
	end
	if bomb.user == bot or (phase == "planted" and side == "Defenders") then
		brain.lay = nil
	elseif layC4(brain, now) then
		weapons(brain, now)
		decidePace(brain, now, bomb)
		return
	end
	if teamwork.trade(brain, now, bomb) then
		weapons(brain, now)
		decidePace(brain, now, bomb)
		return
	end
	-- a noise it heard: goes to see what it was, unless it is busy with the bomb or has someone in sight
	local lead = brain.lead
	if lead then
		local busy = bomb.carrier == bot or bomb.user == bot
		if phase == "planted" then -- the bomb comes before any noise: defusing it, stopping that, or getting away
			busy = busy or side == "Defenders" or user ~= nil or explodeAt - now < BombConfig.DefuseTime
		end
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
				local at = if not brain.target then remembered.at(brain, now) else nil
				-- what it saw last counts for more than an older noise
				local seenLater = at ~= nil and brain.lastSeen.time > (brain.heardAt or 0)
				brain.look = (if at and seenLater then at else lead.position) + Vector3.yAxis * 1.5
				brain.hunting = lead.hunt == true
				weapons(brain, now)
				decidePace(brain, now, bomb)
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
	if not brain.target and not brain.rush and bomb.user ~= bot then
		useFor(brain, "Heal", function()
			return { point = brain.root.Position }
		end)
	end
	if brain.target then
		engage(brain, now)
		if now >= brain.reactAt then
			survive.decide(brain, now, bomb)
		end
	else
		brain.burst = 0
		-- where someone was last seen, or what hurt it or was heard, gets looked at
		local level = brain.level
		if brain.hurtAt and now - brain.hurtAt < 2 and brain.hurtAt > (if brain.lastSeen then brain.lastSeen.time + 0.3 else 0) then
			brain.look = brain.hurtFrom -- (by someone else, or from somewhere else, since)
		elseif brain.lastSeen and brain.heardAt and now - brain.heardAt < 1.5 and brain.heardAt > brain.lastSeen.time and (brain.heard - brain.lastSeen.position).Magnitude > 20 then
			brain.look = brain.heard -- someone else, somewhere else: a look that way, then back
		elseif not remembered.watch(brain, now, bomb) and brain.heardAt and now - brain.heardAt < 2.5 and (brain.heardSteps or not (brain.stopped and level.crouchHold)) then
			brain.look = brain.heard
		end
	end
	weapons(brain, now)
	decidePace(brain, now, bomb)
	if brain.crouch and not brain.crouched and now - (brain.stoodAt or -1e9) < 2.5 then
		brain.crouch = false -- it only just stood up: no bobbing
	end
	if brain.crouched ~= brain.crouch then
		brain.crouched = brain.crouch
		if not brain.crouch then
			brain.stoodAt = now
		end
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

-- Finds out what a bot keeps redoing: when the same thing flips 4 times in 6 seconds (the gun in its hand,
-- reloading, planting or defusing, crouching), it warns once with what the bot was doing. Output reads
-- "BotService: BOT Ace keeps changing Held (Scout, Defenders): ..."
local WATCHED = { "Held", "Reloading", "BombUse", "Crouch" }
local seen: { [string]: string } = {} -- the same table for every bot, every frame
local function watchFlips(brain: Brain, now: number)
	local character = brain.character
	local tool = Held.get(brain.bot)
	seen.Held = if tool then tool.Name else ""
	seen.Reloading = if tool then tostring(tool:GetAttribute("Reloading")) else ""
	seen.BombUse = tostring(character:GetAttribute(CharacterPose.BombCrouchAttribute))
	seen.Crouch = tostring(character:GetAttribute(CharacterPose.CrouchAttribute))
	local flips = brain.flips
	if not flips then
		flips = { last = table.clone(seen), times = {}, warnAt = 0 }
		brain.flips = flips
	end
	for _, name in WATCHED do
		if seen[name] ~= flips.last[name] then
			flips.last[name] = seen[name]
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
end

local function step(brain: Brain, dt: number, now: number)
	local character, humanoid = living(brain.bot)
	if not character or not humanoid then
		if isFfa() then -- practice: out for a few seconds, then back in
			brain.deadAt = brain.deadAt or now
			if now - brain.deadAt >= RESPAWN_TIME and not Spawner.held then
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
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:GetAttribute("Frozen") and not root:GetAttribute("Trapped") then -- (in a bear trap it still fights)
		return -- a deathmatch's countdown: no looking about, aiming or walking until it ends
	end
	if now >= brain.nextThink then
		brain.nextThink = now + rng:NextNumber(TICK.Min, TICK.Max)
		think(brain, now)
	end
	fight(brain, now) -- every frame, so the stops and steps are timed finely
	-- to see what it is doing, next to BotJob
	local pace = if brain.walk then "Sneak" elseif brain.crouch then "Crouch" elseif brain.aimWalk then "Aim" else "Run"
	if pace ~= brain.pace then
		brain.pace = pace
		character:SetAttribute("BotPace", if isRevealed(brain, now) then pace .. "Found" else pace)
	end
	watchFlips(brain, now)
	face(brain, dt, now)
	shoot(brain, now)
	sprayShots(brain, now)
	move(brain, dt)
end

-- A new round: plans, spots and purchases start over.
local function newRound()
	intel.Attackers = newIntel()
	intel.Defenders = newIntel()
	guard.newRound()
	for _, brain in brains do
		brain.bought = false
		brain.zip, brain.zipMind, brain.zipAgain = nil, nil, nil
		brain.site, brain.spot, brain.spotFor = nil, nil, nil
		brain.gate, brain.gateSpot = nil, nil
		brain.lurk, brain.job, brain.cover, brain.coverFor = nil, nil, nil, nil
		brain.midWay, brain.pastMid = nil, false
		brain.rotate, brain.rotating, brain.home = nil, false, nil
		brain.useAt, brain.tactic = {}, nil
		brain.revealedAt, brain.wonAt, brain.sneakUntil, brain.sneakTime, brain.lead = nil, nil, nil, 0, nil
		brain.droned, brain.rifted, brain.setUp, brain.postC4 = false, false, nil, false
		brain.lay = nil
		brain.trade, brain.retakeSpot, brain.glance, brain.left = nil, nil, nil, false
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
		MatchService.isLeaving = function(who: any): boolean
			return brains[who] ~= nil and brains[who].leaving == true
		end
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
		local brain = brains[shooter]
		if brain then
			brain.revealedAt = os.clock()
		end
		hear(origin, HEARING, shooter, false)
		rotation.shot(shooter, origin)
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
			brain.revealedAt = brain.hurtAt
		end
	end
	KillFeedService:onKilled(function(victim: any, killer: any, body: Model)
		teamwork.countDeath(victim, body)
		teamwork.onKilled(victim, killer, body)
		rotation.died(victim, killer, body)
		local brain = if killer ~= nil and killer ~= victim then brains[killer] else nil
		if brain then
			brain.wonAt = os.clock()
		end
	end)

	local warned: { [any]: number } = {}
	RunService.Heartbeat:Connect(function(dt)
		local locked = GrenadeService:isLocked()
		if locked and not wasLocked then
			lockedAt = os.clock()
			newRound()
		elseif wasLocked and not locked then
			liveAt = os.clock()
			for _, brain in brains do
				brain.holdSince = nil -- the wait before doesn't count
			end
		end
		wasLocked = locked
		if workspace:GetAttribute("TutorialOnly") then
			return -- nobody here but the tutorial: the bots stand still
		end
		local now = os.clock()
		footsteps.update(now, dt)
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
