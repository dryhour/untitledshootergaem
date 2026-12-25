-- The tutorial (the "tutorial" command): one made-up round on Nuked Town, attacking B against five defenders. They run up
-- the lane, ping it, shoot the two who hold it, plant, and beat the three who come for the bomb: one with the zap, one
-- with a grenade, the last however they like. Barriers (ServerStorage.TutorialWalls) leave only the way from the
-- attackers' spawn to B.
-- Whoever takes it is teleported to a reserved server of their own, which runs on that map and nothing else
-- (Server.server, FLAGS.MODE "tutorial"), and from there back to the menu. Studio can't teleport, so there a copy of
-- the map stands well away from the one being played, and they are left out of the match or the mode going on (their
-- InTutorial attribute). Each step waits until it is done; from the plant on, the bomb is the clock.
-- What to show goes on the player as attributes (TutorialController): TutorialTitle, TutorialText ({Reload} and the like
-- stand for the key of that binding), TutorialNote and TutorialEnds (server time).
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
local WAY: { Spot } = { { 60, -148 }, { 95, -166 }, { 76, -200 }, { 82, -228 }, { 110, -240 } } -- from the spawn to the lane
local LANE: Spot = { 110, -300 } -- further up it, for whoever comes back there to face
local SITE: Spot = { 93, -372 }
-- the defenders: who each looks like, where it comes from (out of sight) and where it holds
type Defender = { agent: string, from: Spot, to: Spot }
local FIRST: Defender = { agent = "Fragger2", from = { 104, -286 }, to = { 104, -286 } }
local SECOND: Defender = { agent = "Anchor1", from = { 113, -296 }, to = { 113, -296 } }
local THIRD: Defender = { agent = "Smokes1", from = { 55, -338 }, to = { 88, -346 } }
local FOURTH: Defender = { agent = "Scanner1", from = { 104, -300 }, to = { 110, -338 } }
local FIFTH: Defender = { agent = "Striker1", from = { 134, -352 }, to = { 122, -352 } }
local DEFENDERS = 5
local DEFENDER_SPEED, DEFENDER_ZAPPED, SIDESTEP = 14, 3, 2 -- studs/second, the same while zapped, and studs to each side

type Session = {
	player: Player,
	start: CFrame,
	back: CFrame, -- where they come back if they die: further on as the round goes
	made: { Instance }, -- this step's markers
	defenders: { Model }, -- the ones that have come out, until the round is over
	stopped: boolean, -- left, or started again
	pinged: boolean,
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

local function say(player: Player, note: string?)
	player:SetAttribute("TutorialNote", note)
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

-- Where they begin: on the attackers' spawn, facing the most open way.
local function startingSpot(): CFrame
	local at = spawnAt :: Vector3
	local ground = floorUnder(at) or at
	local from = ground + Vector3.yAxis * ROOT_HEIGHT
	local best, far = Vector3.zAxis * -1, 0
	for turn = 0, 345, 15 do
		local way = CFrame.Angles(0, math.rad(turn), 0).LookVector
		local hit = workspace:Raycast(from + Vector3.yAxis, way * 200, onMap())
		local reach = if hit then hit.Distance else 200
		if reach > far then
			best, far = way, reach
		end
	end
	return CFrame.lookAlong(from, best)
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

-- A glowing disc on the floor with a word over it.
local function marker(session: Session, at: Vector3, text: string): Part
	local disc = Instance.new("Part")
	disc.Name = "TutorialMarker"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.2, 5, 5)
	disc.CFrame = CFrame.new(at + Vector3.yAxis * 0.1) * CFrame.Angles(0, 0, math.rad(90))
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch = true, false, false, false
	disc.Material = Enum.Material.Neon
	disc.Color = Color3.fromRGB(105, 225, 165)
	disc.Transparency = 0.4
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(160, 40)
	board.StudsOffsetWorldSpace = Vector3.yAxis * 4
	board.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = board
	board.Parent = disc
	disc.Parent = workspace
	table.insert(session.made, disc)
	return disc
end

local function clear(session: Session)
	for _, item in session.made do
		item:Destroy()
	end
	table.clear(session.made)
end

local function clearDefenders(session: Session)
	for _, body in session.defenders do
		body:Destroy()
	end
	table.clear(session.defenders)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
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

local rng = Random.new()
local gun: Tool? = nil -- what the defenders hold copies of

-- What a defender does until it dies: runs to where it holds, then steps from side to side there, facing them.
local function defend(session: Session, body: Model, humanoid: Humanoid, root: BasePart, to: Vector3)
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
		arrived = arrived or ((to - at) * flat).Magnitude < 2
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

-- Brings one of the defenders out.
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
	local from, to = placeOf(who.from), placeOf(who.to)
	local theirs = rootOf(session.player)
	local toward = if (to - from).Magnitude > 1 then to elseif theirs then theirs.Position else from + Vector3.zAxis
	body:PivotTo(CFrame.lookAt(from, Vector3.new(toward.X, from.Y, toward.Z)) + Vector3.yAxis * (lift + 0.05))
	local outline = Instance.new("Highlight") -- through walls too, so nobody is lost looking for one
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
	task.spawn(defend, session, body, humanoid, root, to)
	return humanoid, root
end

local function dead(humanoid: Humanoid?): boolean
	return not humanoid or humanoid.Health <= 0
end

local function left(session: Session): string
	local alive = DEFENDERS
	for _, body in session.defenders do
		if dead(body:FindFirstChildOfClass("Humanoid")) then
			alive -= 1
		end
	end
	return `DEFENDERS LEFT  {alive}`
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
type Step = { title: string, text: string, set: (Session) -> (() -> boolean) }

local STEPS: { Step } = {
	{
		title = "MOVE OUT",
		text = "You are attacking B. Run with WASD and follow the markers up to B Main.",
		set = function(session)
			local index = 1
			local function put(): (Part, Vector3)
				local at = placeOf(WAY[index])
				return marker(session, at, if index == #WAY then "B MAIN" else "THIS WAY"), at
			end
			local disc, at = put()
			return function()
				if near(session.player, at, 7) then
					disc:Destroy()
					index += 1
					if index > #WAY then
						session.back = standing(WAY[#WAY], LANE)
						return true
					end
					disc, at = put()
				end
				return false
			end
		end,
	},
	{
		title = "WAYPOINT",
		text = "Look up the lane and press {Ping} to put a waypoint there. Your team sees it too.",
		set = function(session)
			session.pinged = false
			say(session.player, if isOwnServer() then "OR OPEN THE MAP WITH {Map} AND CLICK ON IT" else nil)
			local seen: number? = nil
			return function()
				if session.pinged and not seen then
					seen = os.clock()
					say(session.player, "WAYPOINT PLACED")
				end
				return seen ~= nil and os.clock() - seen > 1.5
			end
		end,
	},
	{
		title = "TWO DEFENDERS",
		text = "Two are holding the lane. Stop, aim for the head with {Aim} and shoot with {Fire}.",
		set = function(session)
			local first = defender(session, FIRST)
			local second = defender(session, SECOND)
			return function()
				local tool = rifle(session.player)
				say(
					session.player,
					if tool and tool:GetAttribute("Ammo") == 0
						then "RELOAD: {Reload}"
						elseif os.clock() - session.ranAt < 1.2 then "STOP MOVING BEFORE YOU SHOOT"
						else left(session)
				)
				return dead(first) and dead(second)
			end
		end,
	},
	{
		title = "PLANT THE BOMB",
		text = "The lane is clear. Get onto B, then stand still and hold {Use} until the bomb is planted.",
		set = function(session)
			local player = session.player
			local at = placeOf(SITE)
			marker(session, at, "PLANT HERE")
			session.back = standing(WAY[#WAY], LANE)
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
		title = "ZAP THEM",
		text = "Three are coming for the bomb. Press {AbilityQ}, then {Fire} to throw the zap at this one.",
		set = function(session)
			local player = session.player
			session.back = standing(SITE, THIRD.to)
			local humanoid, root = defender(session, THIRD)
			giveAbility(player)
			local thrown: number? = nil
			local missed = false
			return function()
				if not thrown then
					if ((player:GetAttribute("ChargesQ") or 0) :: number) < 1 then
						thrown = os.clock()
					end
					say(player, if dead(humanoid) then "GOT THEM. THROW THE ZAP ANYWAY: {AbilityQ}" elseif missed then "MISSED. HERE IS ANOTHER, LAND IT BESIDE THEM" else left(session))
					return false
				end
				local since = os.clock() - thrown
				if dead(humanoid) then
					return since > 3 -- long enough to see what it does
				end
				if root and root:GetAttribute("SlowUntil") then
					say(player, "ZAPPED! FINISH THEM OFF")
				elseif since > 6.5 then
					thrown, missed = nil, true
					giveAbility(player)
				end
				return false
			end
		end,
	},
	{
		title = "GRENADE",
		text = "Another one. Press {Slot4} for your grenade, then {Fire} to throw it at them.",
		set = function(session)
			local player = session.player
			local humanoid = defender(session, FOURTH)
			giveGrenade(player)
			local thrown: number? = nil
			local missed = false
			return function()
				if not living(player) then
					thrown = nil
					return false
				end
				if not thrown then
					if not toolOf(player, grenade) then
						thrown = os.clock()
					end
					say(player, if dead(humanoid) then "GOT THEM. THROW THE GRENADE ANYWAY: {Slot4}" elseif missed then "MISSED. HERE IS ANOTHER GRENADE" else left(session))
					return false
				end
				local since = os.clock() - thrown
				if since > 3.5 then -- it has gone off
					if dead(humanoid) then
						return true
					end
					thrown, missed = nil, true
					giveGrenade(player)
				end
				return false
			end
		end,
	},
	{
		title = "LAST ONE",
		text = "One left, and the bomb is ticking. Use your gun, your grenade or the zap.",
		set = function(session)
			defender(session, FIFTH)
			giveGrenade(session.player)
			giveAbility(session.player)
			return function()
				say(session.player, left(session))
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

local function show(player: Player, title: string?, text: string?, ends: number?)
	player:SetAttribute("TutorialTitle", title)
	player:SetAttribute("TutorialText", text)
	player:SetAttribute("TutorialEnds", ends)
	say(player, nil)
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
		show(player, `{index}/{#STEPS}  {step.title}`, step.text, session.ends)
		local done = step.set(session)
		while not session.stopped and not isOver() and not done() do
			local tool = rifle(player)
			if tool and tool:GetAttribute("Reserve") == 0 then
				tool:SetAttribute("Reserve", 60) -- nobody runs dry in here
			end
			RunService.Heartbeat:Wait()
		end
		if session.stopped then
			return
		end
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
	show(player, "TUTORIAL COMPLETE", string.format("Round won in %d:%02d. You're ready.", took // 60, took % 60), nil)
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
		made = {},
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
	for _, name in { FLAG, "AbilityQ", "ChargesQ", "CooldownQ", "Alive" } do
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
