-- The tutorial (the "tutorial" command): one made-up round on Nuked Town, attacking B through mid against six defenders.
-- They shoot one who steps out from the boxes there, blow open the breakable wall to the house by B Link, ping that lane,
-- shoot the two who come up it, plant, and beat the three who come for the bomb: one with the zap, one with a grenade,
-- the last however they like. Barriers (ServerStorage.TutorialWalls) leave only that way to B.
-- Whoever takes it is teleported to a reserved server of their own, which runs on that map and nothing else
-- (Server.server, FLAGS.MODE "tutorial"), and from there back to the menu. Studio can't teleport, so there a copy of
-- the map stands well away from the one being played, and they are left out of the match or the mode going on (their
-- InTutorial attribute). Each step waits until it is done; from the plant on, the bomb is the clock.
-- It shows more than it tells. What to show goes on the player as attributes (TutorialController, TutorialHud):
-- TutorialSay (a short line), TutorialGo (a waypoint there), TutorialCue (the keys to press), TutorialStep of
-- TutorialSteps, TutorialEnds (when the bomb goes off, server time) and TutorialTheirs (the defenders). TutorialFacing,
-- on their body, is the way to look.
-- The defenders are dummies that don't shoot back, tagged TutorialEnemy for the clients to dress and move like players.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Teams = game:GetService("Teams")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterPose = require(Shared.CharacterPose)
local CoverBreak = require(Shared.CoverBreak)
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local Held = require(Shared.Held)
local Modules = script.Parent.Parent.Modules
local GunBuilder = require(Modules.GunBuilder)
local Spawner = require(Modules.Spawner)
local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local GrenadeService = require(script.Parent.GrenadeService)
local LoadoutService = require(script.Parent.LoadoutService)
local LobbyService = require(script.Parent.LobbyService)
local MatchService = require(script.Parent.MatchService)
local PingService = require(script.Parent.PingService)

local MAP = "Nuked Town" -- in Assets.Maps
local FLAG = "InTutorial" -- on the player: SpawnService, RoundService, MatchService and the client leave them to us
local OFFSET = Vector3.new(2000, 0, 0) -- where the copy of the map stands, from where the map itself would
local RIFLE = "Klobb M4-A1 TACTICAL"
local AGENT = "Fragger1" -- who they play as, in the tutorial's own server: Jumper, whose Q is the zap
local ABILITY = "Shock"
local ROOT_HEIGHT = 3 -- from the floor to the middle of the root part
local STOPPED = 7.5 -- studs/second along the ground: shooting while going faster than this is told off
local FUSE = 90 -- seconds the planted bomb takes, twice a real one: there are two things to learn meanwhile
local WON_TIME = 4 -- seconds the round's result has the screen

-- The round, on the map as it stands in Assets.Maps (x and z; the floor is found)
type Spot = { number }
local TO_BOXES: { Spot } = { { -18, -180 }, { 6, -238 } } -- from the spawn to the boxes in mid
local WALL: Spot = { 28.5, -310 } -- the middle of the breakable wall past them, 20 studs long (along z)
local TO_LANE: { Spot } = { { 36, -310 }, { 57, -326 } } -- through the hole, and the house, to its door on B Link
local PASSING = 6 -- studs before one of those that it counts as reached
local LANE: Spot = { 58, -352 } -- further down it: what they ping
local SITE: Spot = { 93, -372 }
-- the defenders: who each looks like, and the ways it may come, to where it holds. It waits
-- somewhere along one, just before they would see it (hiding), so the ways begin well out of sight.
type Defender = { agent: string, ways: { { Spot } } }
local FROM_LINK: { Spot } = { { 57, -396 }, { 61, -341 }, { 88, -346 } }
local FROM_BACK: { Spot } = { { 126, -408 }, { 125, -362 }, { 122, -352 } }
local BOXES: Defender = { agent = "Scanner2", ways = { { { -10, -297 }, { 13, -298 } } } } -- behind them, and out
local FIRST: Defender = { agent = "Fragger2", ways = { { { 80, -372 }, { 78, -341 }, { 62, -347 } } } } -- into the lane
local SECOND: Defender = { agent = "Anchor1", ways = { { { 86, -376 }, { 85, -343 }, { 60, -342 }, { 57, -358 } } } }
local THIRD: Defender = { agent = "Smokes1", ways = { FROM_LINK, FROM_BACK } }
local FOURTH: Defender = { agent = "Scanner1", ways = { FROM_BACK, FROM_LINK } }
local FIFTH: Defender = { agent = "Striker1", ways = { FROM_LINK, FROM_BACK } }
local ORDER = { BOXES, FIRST, SECOND, THIRD, FOURTH, FIFTH } -- as they come out
local DEFENDER_SPEED, DEFENDER_ZAPPED, SIDESTEP = 14, 3, 2 -- studs/second, the same while zapped, and studs to each side
local HIDDEN, WATCHED = 1, 2.5 -- seconds one waits out of sight: at least (to be dressed), and at most for them to look its way

type Session = {
	player: Player,
	start: CFrame,
	back: CFrame, -- where they come back if they die: further on as the round goes
	defenders: { Model }, -- the ones that have come out, until the round is over
	stopped: boolean, -- left, or started again
	pinged: boolean,
	held: BasePart?, -- their root, while they are kept where they stand
	ranAt: number, -- os.clock() they last shot while running
	ends: number?, -- when the bomb goes off (server time), once it is planted
}

local TutorialService = { networker = nil :: any }

local sessions: { [Player]: Session } = {}
local map: Instance? = nil

-- Whether this whole server is the tutorial's.
local function isOwnServer(): boolean
	return FLAGS.MODE == "tutorial"
end
local spawnAt: Vector3? = nil

-- What to do, in a few words.
local function say(player: Player, words: string?)
	player:SetAttribute("TutorialSay", words)
end

-- Which keys to show (CUES in TutorialHud), or none.
local function cue(player: Player, keys: string?)
	player:SetAttribute("TutorialCue", keys)
end

-- Where the waypoint is, or none.
local function go(player: Player, at: Vector3?)
	player:SetAttribute("TutorialGo", at)
end

-- Puts up the barriers that close off the rest of the map, in place of the ones between the teams.
local function closeOff(model: Instance)
	local old = model:FindFirstChild("TeamWalls")
	if old then
		old:Destroy()
	end
	local walls = ServerStorage:FindFirstChild("TutorialWalls")
	if not walls then
		warn("Tutorial: no TutorialWalls in ServerStorage, so the whole map is open")
		return
	end
	local copy = walls:Clone()
	copy.Name = "TeamWalls" -- what a map's barriers are called, so they look, sound and stop things as those do
	copy.Parent = model
end

-- The map the tutorial is on: the one being played in its own server. Elsewhere a copy of it, made the first time,
-- without the spawns (others mustn't appear on them) or the team walls.
local function build(): Instance?
	if map and map.Parent then
		return map
	end
	if isOwnServer() then
		local current = CurrentMap.get()
		if not current or current.Name ~= MAP then
			return nil
		end
		for _, item in current:GetDescendants() do
			if item:IsA("SpawnLocation") and (item.Name == "AttackerSpawn" or not spawnAt) then
				spawnAt = item.Position
			end
		end
		closeOff(current)
		map = current
		return current
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local maps = assets and assets:FindFirstChild("Maps")
	local source = maps and maps:FindFirstChild(MAP)
	if not source then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "TutorialMap"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, child in source:GetChildren() do
		if child.Name ~= "TeamWalls" then
			child:Clone().Parent = model
		end
	end
	closeOff(model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CFrame += OFFSET
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("SpawnLocation") then
			if item.Name == "AttackerSpawn" or not spawnAt then
				spawnAt = item.Position
			end
			item:Destroy()
		end
	end
	model.Parent = workspace
	map = model
	return model
end

local function onMap(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map :: any }
	return params
end

local function floorUnder(at: Vector3): Vector3?
	local hit = workspace:Raycast(at + Vector3.yAxis * 6, Vector3.yAxis * -16, onMap())
	local floor = map and map:FindFirstChild("Floor")
	return if hit and floor and hit.Instance:IsDescendantOf(floor) then hit.Position else nil
end

-- One of the round's places, on the floor of the map we are on.
local function placeOf(spot: Spot): Vector3
	local base = if isOwnServer() then Vector3.zero else OFFSET
	local at = Vector3.new(spot[1], 1, spot[2]) + base
	return floorUnder(at) or at
end

local function standing(spot: Spot, toward: Spot): CFrame
	local at, to = placeOf(spot), placeOf(toward)
	return CFrame.lookAt(at, Vector3.new(to.X, at.Y, to.Z)) + Vector3.yAxis * ROOT_HEIGHT
end

-- Where they begin: on the attackers' spawn, facing the way to go.
local function startingSpot(): CFrame
	local at = spawnAt :: Vector3
	local ground, to = floorUnder(at) or at, placeOf(TO_BOXES[1])
	return CFrame.lookAt(ground, Vector3.new(to.X, ground.Y, to.Z)) + Vector3.yAxis * ROOT_HEIGHT
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Keeps them where they stand (they can still look round), or lets them go.
local function hold(session: Session, still: boolean)
	local root = if still then rootOf(session.player) else nil
	if session.held ~= root then
		if session.held then
			session.held:SetAttribute("Frozen", nil)
		end
		session.held = root
		if root then
			root:SetAttribute("Frozen", true) -- (MovementSimulation, SelfService)
		end
	end
end

-- Their own grenade, thrown at a wall this near, would kill them: nothing hurts them for as long as clear() isn't called.
local function shield(player: Player)
	local character = player.Character
	if character and not character:FindFirstChildOfClass("ForceField") then
		local field = Instance.new("ForceField")
		field.Name = "TutorialShield"
		field.Visible = false
		field.Parent = character
	end
end

local function clear(session: Session)
	local field = session.player.Character and session.player.Character:FindFirstChild("TutorialShield")
	if field then
		field:Destroy()
	end
	hold(session, false)
	cue(session.player, nil)
	go(session.player, nil)
end

local function clearDefenders(session: Session)
	for _, body in session.defenders do
		body:Destroy()
	end
	table.clear(session.defenders)
end

local function near(player: Player, at: Vector3, within: number): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local off = root.Position - at
	return Vector3.new(off.X, 0, off.Z).Magnitude < within
end

local function living(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Whether nothing of the map stands between them and someone at `at` (on the floor).
local function sees(player: Player, at: Vector3): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { (map :: any).Walls, (map :: any).Cover }
	params.RespectCanCollide = true
	local eye = root.Position + Vector3.yAxis * 2
	for _, height in { 2, 5 } do
		local to = at + Vector3.yAxis * height
		if not workspace:Raycast(eye, to - eye, params) then
			return true
		end
	end
	return false
end

-- Where along its way one can wait unseen, a step or two from coming into view, and which of the way's places is next from
-- there. Nil if they see it, or are upon it, where it begins.
local function hiding(player: Player, way: { Vector3 }): (Vector3?, number)
	local passed: { { at: Vector3, next: number } } = {}
	for i = 2, #way do
		local along = way[i] - way[i - 1]
		for step = 0, along.Magnitude do
			local at = way[i - 1] + along.Unit * step
			if sees(player, at) or near(player, at, 15) then
				local spot = passed[math.max(#passed - 2, 1)]
				if spot then
					return spot.at, spot.next
				end
				return nil, 2
			end
			table.insert(passed, { at = at, next = i })
		end
	end
	return way[1], 2 -- they are nowhere near
end

local rng = Random.new()
local gun: Tool? = nil -- what the defenders hold copies of

-- What a defender does until it dies: waits out of sight, moving back or on as they do, until they look where it
-- will hold, runs its way there, then steps from side to side there, facing them.
local function defend(session: Session, body: Model, humanoid: Humanoid, root: BasePart, way: { Vector3 })
	local last, came, index = way[#way], os.clock(), 2
	local height = body:GetPivot().Position.Y - way[1].Y
	while body.Parent and humanoid.Health > 0 and not session.stopped do
		local at, after = hiding(session.player, way)
		if at then
			index = after
			local ahead = way[index]
			if ((ahead - at) * Vector3.new(1, 0, 1)).Magnitude > 0.1 then
				body:PivotTo(CFrame.lookAt(at, Vector3.new(ahead.X, at.Y, ahead.Z)) + Vector3.yAxis * height)
			end
		end
		local waited, theirs = os.clock() - came, rootOf(session.player)
		local off = if theirs then (last - theirs.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local looking = theirs and off.Magnitude > 1 and theirs.CFrame.LookVector:Dot(off.Unit) > 0.7 and sees(session.player, last)
		if waited > WATCHED or (waited > HIDDEN and looking) then
			break
		end
		task.wait(0.1)
	end
	local to = way[index]
	body:SetAttribute("Coming", true) -- TutorialHud marks it from now on
	local flat = Vector3.new(1, 0, 1)
	local hold = Instance.new("Attachment")
	hold.Name = "Facing"
	hold.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = hold
	turn.RigidityEnabled = true
	turn.CFrame = root.CFrame.Rotation
	turn.Parent = root
	humanoid.AutoRotate = false
	root.Anchored = false
	pcall(root.SetNetworkOwner, root, nil) -- the server walks it
	local arrived, side, turnAt = false, 1, 0
	while body.Parent and humanoid.Health > 0 and not session.stopped do
		local at = root.Position
		if not arrived and ((to - at) * flat).Magnitude < 2 then
			arrived = index == #way
			index = math.min(index + 1, #way)
			to = way[index]
		end
		local theirs = rootOf(session.player)
		local look = ((if arrived and theirs then theirs.Position else to) - at) * flat
		if look.Magnitude > 1 then
			turn.CFrame = CFrame.lookAlong(Vector3.zero, look.Unit)
		end
		if arrived and os.clock() >= turnAt then
			side, turnAt = -side, os.clock() + rng:NextNumber(0.9, 1.7)
		end
		local zapped = ((root:GetAttribute("SlowUntil") or 0) :: number) > workspace:GetServerTimeNow()
		humanoid.WalkSpeed = if zapped then DEFENDER_ZAPPED else DEFENDER_SPEED
		humanoid:MoveTo(if arrived then to + turn.CFrame.RightVector * side * SIDESTEP else to)
		task.wait(0.1)
	end
end

-- Brings one of the defenders on, somewhere they can't see, to come out from there.
local function defender(session: Session, who: Defender): (Humanoid?, BasePart?)
	local stored = ServerStorage:FindFirstChild("Dummies")
	local source = stored and stored:FindFirstChildWhichIsA("Model")
	if not source then
		warn("Tutorial: no dummy in ServerStorage.Dummies")
		return nil, nil
	end
	local box, size = source:GetBoundingBox()
	local lift = source:GetPivot().Position.Y - (box.Position.Y - size.Y / 2) -- from its feet to its pivot
	local body = source:Clone()
	body.Name = "Defender" -- (the kill feed says so)
	body:SetAttribute("Agent", who.agent)
	body:SetAttribute("WalkTo", nil)
	body:SetAttribute("DummyReady", true) -- it stays down once dead: DummyService leaves it to us
	CollectionService:AddTag(body, "Dummy") -- what grenades and abilities look for
	CollectionService:AddTag(body, "TutorialEnemy")
	body.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- there to be dressed all at once
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		body:Destroy()
		return nil, nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	root.Anchored = true
	local function placesOf(spots: { Spot }): { Vector3 }
		local places = {}
		for i, spot in spots do
			places[i] = placeOf(spot)
		end
		return places
	end
	local way = placesOf(who.ways[1])
	for _, spots in who.ways do -- the first of them they can't see the beginning of
		local places = placesOf(spots)
		if hiding(session.player, places) then
			way = places
			break
		end
	end
	local from, toward = way[1], way[2]
	body:PivotTo(CFrame.lookAt(from, Vector3.new(toward.X, from.Y, toward.Z)) + Vector3.yAxis * (lift + 0.05))
	local outline = Instance.new("Highlight") -- where it can be seen; TutorialHud marks the way it is coming from until then
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.fromRGB(255, 80, 70)
	outline.Parent = body
	humanoid.MaxHealth, humanoid.Health = 100, 100
	body.Parent = workspace
	local ok, problem = pcall(function()
		gun = gun or GunBuilder:build(RIFLE)
		Held.dress(body, gun)
	end)
	if not ok then
		warn(`Tutorial: a defender has no gun: {problem}`)
	end
	CharacterPose.add(body, function() -- held here as on screens, for bullets to meet it where it is seen
		return 0
	end)
	body.Destroying:Once(function()
		CharacterPose.remove(body)
	end)
	DeathService:prepare(body)
	table.insert(session.defenders, body)
	task.spawn(defend, session, body, humanoid, root, way)
	return humanoid, root
end

local function dead(humanoid: Humanoid?): boolean
	return not humanoid or humanoid.Health <= 0
end

-- The defenders' agents, for the bar at the top, with a minus after the dead.
local function theirs(session: Session): string
	local list = {}
	for i, who in ORDER do
		local body = session.defenders[i]
		list[i] = who.agent .. (if body and dead(body:FindFirstChildOfClass("Humanoid")) then "-" else "")
	end
	return table.concat(list, " ")
end

local function toolOf(player: Player, test: (Tool) -> boolean): Tool?
	for _, place in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, tool in if place then place:GetChildren() else {} do
			if tool:IsA("Tool") and test(tool) then
				return tool
			end
		end
	end
	return nil
end

local function grenade(tool: Tool): boolean
	return CollectionService:HasTag(tool, "Grenade") and not tool:GetAttribute("Thrown")
end

local function rifle(player: Player): Tool?
	return toolOf(player, function(tool)
		return tool:GetAttribute("GunType") == RIFLE
	end)
end

local function arm(player: Player)
	local tool = LoadoutService:give(player, RIFLE)
	if tool then
		Held.equip(player, tool)
	end
end

local function giveGrenade(player: Player)
	if not toolOf(player, grenade) then
		AbilityService:giveGadget(player, "Grenade")
	end
end

local function giveAbility(player: Player)
	player:SetAttribute("AbilityQ", ABILITY)
	player:SetAttribute("ChargesQ", 1)
	player:SetAttribute("CooldownQ", nil)
end

---------------------------------------------------------------------
-- The round, step by step: each sets itself up and returns what says it is done.
---------------------------------------------------------------------
-- Has them go from one marker to the next, `after` being where they go from the last. One is behind them once they are
-- about as near the next as it is itself, however wide they went round it (or if they went past several at once).
local function follow(session: Session, way: { Spot }, after: Spot): () -> boolean
	local player = session.player
	local places = {}
	for i, spot in way do
		places[i] = placeOf(spot)
	end
	places[#way + 1] = placeOf(after)
	local index = 1
	go(player, places[1])
	return function()
		for i = #way, index, -1 do
			if near(player, places[i + 1], (places[i + 1] - places[i]).Magnitude + PASSING) then
				index = i + 1
				if index <= #way then
					go(player, places[index])
				end
				break
			end
		end
		return index > #way
	end
end

-- Whether there is a hole in the wall that someone could walk through.
local function isWallOpen(): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { (map :: any).Cover }
	params.RespectCanCollide = true
	for along = -8, 8 do
		local at = placeOf({ WALL[1], WALL[2] + along }) + Vector3.yAxis * 3.2
		if not CoverBreak.blocked(CFrame.new(at), Vector3.new(4, 4.6, 2.6), params) then
			return true
		end
	end
	return false
end

-- Has them throw a grenade until `hit` says it did what it was for: each time it didn't, they get another.
local function throw(session: Session, hit: () -> boolean): () -> boolean
	local player = session.player
	giveGrenade(player)
	local thrown: number? = nil
	return function()
		if not living(player) then
			thrown = nil
			return false
		end
		if not thrown then
			if not toolOf(player, grenade) then
				thrown = os.clock()
			end
			cue(player, if thrown then nil else "Grenade")
			return false
		end
		if os.clock() - thrown > 3.5 then -- it has gone off
			if hit() then
				return true
			end
			thrown = nil
			say(player, "MISSED  ·  TRY AGAIN")
			giveGrenade(player)
		end
		return false
	end
end

-- Has them shoot these, saying how: the keys until the first is down, and to stand still if they don't.
local function shoot(session: Session, words: string, targets: { Humanoid? }): () -> boolean
	local player = session.player
	return function()
		local down = 0
		for _, target in targets do
			down += if dead(target) then 1 else 0
		end
		local tool = rifle(player)
		cue(player, if tool and tool:GetAttribute("Ammo") == 0 then "Reload" elseif down > 0 then nil else "Shoot")
		say(player, if os.clock() - session.ranAt < 1.2 then "STAND STILL TO SHOOT" else words)
		return down >= #targets
	end
end

type Step = { say: string, set: (Session) -> (() -> boolean) }

local STEPS: { Step } = {
	{
		say = "FOLLOW THE MARKERS TO B SITE",
		set = function(session)
			return follow(session, TO_BOXES, BOXES.ways[1][2])
		end,
	},
	{
		say = "ENEMY AT THE BOXES  ·  SHOOT THEM",
		set = function(session)
			session.back = standing(TO_BOXES[#TO_BOXES], BOXES.ways[1][2])
			return shoot(session, "ENEMY AT THE BOXES  ·  SHOOT THEM", { (defender(session, BOXES)) })
		end,
	},
	{
		say = "BLOW THE WALL OPEN WITH YOUR GRENADE",
		set = function(session)
			local player = session.player
			go(player, placeOf(WALL))
			if not isOwnServer() then -- only the cover of the map this server is on breaks, not our copy's
				for _, part in (map :: any).Cover:GetChildren() do
					if part:IsA("BasePart") and part.Name == "HalfCover" and ((part.Position - placeOf(WALL)) * Vector3.new(1, 0, 1)).Magnitude < 3 then
						part:Destroy()
					end
				end
			end
			local try, checked = throw(session, isWallOpen), 0
			return function()
				shield(player)
				local tried = try()
				if os.clock() - checked > 0.2 then -- (shooting it breaks it too)
					checked = os.clock()
					return tried or isWallOpen()
				end
				return tried
			end
		end,
	},
	{
		say = "FOLLOW THE MARKERS TO B SITE",
		set = function(session)
			return follow(session, TO_LANE, LANE)
		end,
	},
	{
		say = "PING THE LANE FOR YOUR TEAM",
		set = function(session)
			session.pinged = false
			session.back = standing(TO_LANE[#TO_LANE], LANE)
			go(session.player, placeOf(LANE))
			cue(session.player, "Ping")
			local seen: number? = nil
			return function()
				if session.pinged and not seen then
					seen = os.clock()
					clear(session) -- theirs is there now, and they can go on
				elseif not seen then
					hold(session, true) -- nothing else to do but ping
				end
				return seen ~= nil and os.clock() - seen > 0.6
			end
		end,
	},
	{
		say = "TAKE OUT BOTH DEFENDERS",
		set = function(session)
			return shoot(session, "TAKE OUT BOTH DEFENDERS", { (defender(session, FIRST)), (defender(session, SECOND)) })
		end,
	},
	{
		say = "PLANT THE BOMB ON B SITE",
		set = function(session)
			local player = session.player
			local at = placeOf(SITE)
			go(player, at)
			if not isOwnServer() then
				return function() -- the bomb only knows the map this server is on, not our copy of it
					return near(player, at, 4)
				end
			end
			BombService.fuse = FUSE
			BombService:give(player)
			local lost: number? = nil
			return function()
				if BombService:isPlanted() then
					session.ends = workspace:GetServerTimeNow() + FUSE
					return true
				end
				-- they died with it, or threw it away: they get it back
				if BombService:status() == "carried" or not living(player) then
					lost = nil
				else
					local since = lost or os.clock()
					lost = since
					if os.clock() - since > 2 then
						lost = nil
						BombService:give(player)
					end
				end
				return false
			end
		end,
	},
	{
		say = "ZAP THE DEFENDER",
		set = function(session)
			local player = session.player
			session.back = standing(SITE, FROM_LINK[#FROM_LINK])
			local humanoid, root = defender(session, THIRD)
			giveAbility(player)
			local thrown: number? = nil
			return function()
				if not thrown then
					if ((player:GetAttribute("ChargesQ") or 0) :: number) < 1 then
						thrown = os.clock()
					end
					cue(player, if thrown then nil else "Zap")
					return false
				end
				local since = os.clock() - thrown
				if dead(humanoid) then
					return since > 3 -- long enough to see what it does
				end
				if root and root:GetAttribute("SlowUntil") then
					say(player, "FINISH THEM OFF")
				elseif since > 6.5 then
					thrown = nil
					say(player, "MISSED  ·  TRY AGAIN")
					giveAbility(player)
				end
				return false
			end
		end,
	},
	{
		say = "THROW YOUR GRENADE AT THEM",
		set = function(session)
			local humanoid = defender(session, FOURTH)
			return throw(session, function()
				return dead(humanoid)
			end)
		end,
	},
	{
		say = "TAKE OUT THE LAST DEFENDER",
		set = function(session)
			defender(session, FIFTH)
			giveGrenade(session.player)
			giveAbility(session.player)
			return function()
				for _, body in session.defenders do
					if not dead(body:FindFirstChildOfClass("Humanoid")) then
						return false
					end
				end
				return true
			end
		end,
	},
}

-- Whether nobody here is doing anything but the tutorial. The bots stop for that (BotService), and no match starts.
local function count()
	local players = Players:GetPlayers()
	local only = #players > 0
	for _, player in players do
		only = only and sessions[player] ~= nil
	end
	workspace:SetAttribute("TutorialOnly", only)
end

local function show(player: Player, step: number?, ends: number?, words: string?)
	player:SetAttribute("TutorialSteps", #STEPS)
	player:SetAttribute("TutorialStep", step)
	player:SetAttribute("TutorialEnds", ends)
	say(player, words)
	cue(player, nil)
	go(player, nil)
end

-- Whether the bomb has ended the round.
local function isOver(): boolean
	return isOwnServer() and BombService:isOver()
end

local function run(session: Session)
	local player = session.player
	local deadline = os.clock() + 5
	repeat
		task.wait(0.1)
	until (player.Character and rifle(player)) or os.clock() > deadline or session.stopped
	local began = os.clock()
	for index, step in STEPS do
		if session.stopped then
			return
		end
		show(player, index, session.ends, step.say)
		local done = step.set(session)
		while not session.stopped and not isOver() and not done() do
			player:SetAttribute("TutorialTheirs", theirs(session))
			local tool = rifle(player)
			if tool and tool:GetAttribute("Reserve") == 0 then
				tool:SetAttribute("Reserve", 60) -- nobody runs dry in here
			end
			RunService.Heartbeat:Wait()
		end
		if session.stopped then
			return
		end
		player:SetAttribute("TutorialTheirs", theirs(session))
		if isOver() then
			break -- the bomb went off first, which wins it too
		end
		task.wait(0.4) -- to see the last of it
		clear(session)
	end
	local took = math.floor(os.clock() - began)
	-- the round is won: its result has the screen to itself (BombController)
	show(player, nil, nil, nil)
	clear(session)
	if isOwnServer() then
		if not BombService:isOver() then
			BombService:finish("defendersDead")
		end
		local _, _, _, boom = BombService:status()
		task.wait(math.clamp(boom - os.clock() - 0.5, 0, WON_TIME)) -- taken away before it can go off on them
		if session.stopped then
			return
		end
		BombService:clear()
	end
	show(player, nil, nil, string.format("TUTORIAL COMPLETE  ·  %d:%02d", took // 60, took % 60))
	task.wait(5)
	if not session.stopped then
		TutorialService:leave(player)
	end
end

local function emptyHands(player: Player)
	Held.equip(player, nil)
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, tool in if backpack then backpack:GetChildren() else {} do
		if tool:IsA("Tool") then
			tool:Destroy()
		end
	end
end

-- Puts a new body of theirs at the start, or as far on as they had come, with the rifle.
local function place(session: Session, character: Model)
	task.wait(0.2) -- LoadoutService hands out the mode's own guns first
	if session.stopped or session.player.Character ~= character then
		return
	end
	character:PivotTo(session.back)
	character:SetAttribute("TutorialFacing", session.back.LookVector) -- their camera turns that way, and the body with it
	character:SetAttribute("Shield", 0)
	arm(session.player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Once(function()
			task.wait(2)
			if not session.stopped and session.player.Character == character then
				Spawner.spawn(session.player)
			end
		end)
	end
end

-- To a reserved server of this place, all their own.
local function send(player: Player): string?
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({ mode = "tutorial" })
	local ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, options)
	return if ok then nil else `couldn't teleport: {problem}`
end

-- Sends them to the tutorial, from the beginning. Returns why not, if it can't.
function TutorialService.enter(_self, player: Player): string?
	if not isOwnServer() and not RunService:IsStudio() then
		return send(player)
	end
	if not build() then
		return `there is no map called {MAP} in ReplicatedStorage.Assets.Maps`
	end
	local old = sessions[player]
	if old then
		old.stopped = true
		clear(old)
		clearDefenders(old)
	end
	local start = startingSpot()
	local session: Session = {
		player = player,
		start = start,
		back = start,
		defenders = {},
		stopped = false,
		pinged = false,
		ranAt = 0,
		ends = nil,
	}
	sessions[player] = session
	player:SetAttribute(FLAG, true)
	count()
	if FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED then
		if workspace:GetAttribute("TutorialOnly") then
			MatchService:halt() -- no bots, and no match clock running behind it
		else
			MatchService:removeMember(player)
		end
	end
	if isOwnServer() then
		BombService:clear()
		GrenadeService:reset() -- the wall is whole again
		player.Neutral = false
		player.Team = Teams:FindFirstChild("Attackers") :: Team? -- who may have the bomb
		player:SetAttribute("Agent", AGENT)
	else
		player.Team = nil
	end
	for _, name in { "AbilityQ", "ChargesQ", "CooldownQ" } do
		player:SetAttribute(name, nil)
	end
	player.ReplicationFocus = nil
	player:SetAttribute("Alive", true)
	emptyHands(player)
	Spawner.spawn(player) -- (CharacterAdded puts it in place)
	task.spawn(run, session)
	return nil
end

-- Takes them out of it: from its own server to the menu, else back to what this server is doing. Whether they were in it.
function TutorialService.leave(_self, player: Player): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	if isOwnServer() and player.Parent then
		session.stopped = true
		clear(session)
		clearDefenders(session)
		BombService:clear()
		player:SetAttribute("TutorialTheirs", nil)
		show(player, nil, nil, nil)
		LobbyService:send({ player })
		return true
	end
	session.stopped = true
	sessions[player] = nil
	count()
	clear(session)
	clearDefenders(session)
	show(player, nil, nil, nil)
	for _, name in { FLAG, "TutorialTheirs", "AbilityQ", "ChargesQ", "CooldownQ", "Alive" } do
		player:SetAttribute(name, nil)
	end
	if not player.Parent then
		return true
	end
	emptyHands(player)
	if FLAGS.TEAMS_ENABLED then
		Spawner.remove(player) -- the next round brings them in
		if FLAGS.MATCHES_ENABLED then
			MatchService:addMember(player)
		end
	else
		Spawner.spawn(player)
	end
	return true
end

-- Called by TutorialController in the tutorial's own server, once their game has loaded.
function TutorialService.ready(self, player: Player)
	if isOwnServer() and not sessions[player] then
		local problem = self:enter(player)
		if problem then
			warn(`Tutorial: {problem}`)
			LobbyService:send({ player })
		end
	end
end

function TutorialService.init(self)
	self.networker = Networker.server.new("TutorialService", self, { self.ready })
	local function onPlayer(player: Player)
		count()
		if isOwnServer() then
			player:SetAttribute(FLAG, true) -- at once, so nothing else places them or takes them in
		end
		player.CharacterAdded:Connect(function(character)
			local session = sessions[player]
			if session then
				place(session, character)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			session.stopped = true
			clear(session)
			clearDefenders(session)
			sessions[player] = nil
		end
		task.defer(count) -- once they are out of GetPlayers
	end)
	DamageService.watching = function(character: Model) -- a shot, a throw or a stab
		local player = Players:GetPlayerFromCharacter(character)
		local session = player and sessions[player]
		local held = player and Held.get(player)
		if not session or not held or not held:HasTag("Gun") then
			return
		end
		local root = rootOf(session.player)
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > STOPPED then
			session.ranAt = os.clock()
		end
	end
	PingService.watching = function(player: Player)
		local session = sessions[player]
		if session then
			session.pinged = true
		end
	end
end

return TutorialService
