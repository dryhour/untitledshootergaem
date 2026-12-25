-- The tutorial (the "tutorial" command): seven short exercises on Nuked Town, under three minutes, with
-- barriers (ServerStorage.TutorialWalls) that leave only the way from the attackers' spawn to B.
-- Whoever takes it is teleported to a reserved server of their own, which runs on that map and nothing else
-- (Server.server, FLAGS.MODE "tutorial"), and from there back to the menu. Studio can't teleport, so there a copy of
-- the map stands well away from the one being played, and they are left out of the match or the mode going on (their
-- InTutorial attribute). Each exercise ends as soon as it is done, or when its time is up.
-- What to show goes on the player as attributes (TutorialController): TutorialTitle, TutorialText ({Reload} and the like
-- stand for the key of that binding), TutorialNote and TutorialEnds (server time).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local Held = require(Shared.Held)
local Modules = script.Parent.Parent.Modules
local Spawner = require(Modules.Spawner)
local AbilityService = require(script.Parent.AbilityService)
local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local LoadoutService = require(script.Parent.LoadoutService)
local LobbyService = require(script.Parent.LobbyService)
local MatchService = require(script.Parent.MatchService)

local MAP = "Nuked Town" -- in Assets.Maps
local FLAG = "InTutorial" -- on the player: SpawnService, RoundService, MatchService and the client leave them to us
local OFFSET = Vector3.new(2000, 0, 0) -- where the copy of the map stands, from where the map itself would
local RIFLE = "Klobb M4-A1 TACTICAL"
local ABILITY = "WaterWall"
local ROOT_HEIGHT = 3 -- from the floor to the middle of the root part
-- speeds along the ground (studs/second): a counter-strafe is going at least MOVING, then shooting under STOPPED
local MOVING, STOPPED, RECENTLY = 15, 7.5, 1.5

type Session = {
	player: Player,
	start: CFrame,
	made: { Instance }, -- this exercise's dummies and markers
	stopped: boolean, -- left, or started again
	movedAt: number, -- os.clock() they last ran
	stillShot: number, -- os.clock() of their last shot from a stop after running
	shots: number,
	stillHits: number,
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

-- A clear place on the floor about `distance` studs off, `angle` degrees left of the way they began facing, in sight
-- of where they began. Tries nearby and nearer until one does.
local function spot(session: Session, distance: number, angle: number): Vector3
	local start = session.start
	local eye = start.Position + Vector3.yAxis * 2
	for _, scale in { 1, 0.8, 0.6, 0.45 } do
		for _, off in { 0, 8, -8, 16, -16, 30, -30, 50, -50 } do
			local way = CFrame.Angles(0, math.rad(angle + off), 0):VectorToWorldSpace(start.LookVector)
			local ground = floorUnder(start.Position + way * distance * scale)
			if ground and not workspace:Raycast(eye, ground + Vector3.yAxis * 3 - eye, onMap()) then
				return ground
			end
		end
	end
	return start.Position + start.LookVector * 10 - Vector3.yAxis * ROOT_HEIGHT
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

-- A target standing at `at`, lit up so that it is seen.
local function dummy(session: Session, at: Vector3, health: number): (Model?, Humanoid?)
	local stored = ServerStorage:FindFirstChild("Dummies")
	local source = stored and stored:FindFirstChildWhichIsA("Model")
	if not source then
		warn("Tutorial: no dummy in ServerStorage.Dummies")
		return nil, nil
	end
	local box, size = source:GetBoundingBox()
	local lift = source:GetPivot().Position.Y - (box.Position.Y - size.Y / 2) -- from its feet to its pivot
	local made = source:Clone()
	made.Name = "Target"
	CollectionService:RemoveTag(made, "Dummy") -- it stays down once shot (DummyService would stand it up again)
	local humanoid = made:FindFirstChildOfClass("Humanoid")
	local root = made:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		made:Destroy()
		return nil, nil
	end
	root.Anchored = true
	local toward = Vector3.new(session.start.X, at.Y, session.start.Z)
	made:PivotTo(CFrame.lookAt(at, toward) + Vector3.yAxis * (lift + 0.05))
	local glow = Instance.new("Highlight")
	glow.FillColor = Color3.fromRGB(255, 80, 70)
	glow.FillTransparency = 0.6
	glow.Parent = made
	made.Parent = workspace
	humanoid.MaxHealth, humanoid.Health = health, health
	DeathService:prepare(made)
	table.insert(session.made, made)
	return made, humanoid
end

local function clear(session: Session)
	for _, item in session.made do
		item:Destroy()
	end
	table.clear(session.made)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(player: Player, at: Vector3): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local off = root.Position - at
	return Vector3.new(off.X, 0, off.Z).Magnitude < 3.5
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
end

---------------------------------------------------------------------
-- The exercises: each sets itself up and returns what says it is done. Their times add up to 176 seconds: under three minutes even if
-- every one runs out.
---------------------------------------------------------------------
type Exercise = { title: string, text: string, seconds: number, set: (Session) -> (() -> boolean) }

local EXERCISES: { Exercise } = {
	{
		title = "MOVEMENT",
		text = "Move with WASD. Run to the marker, then strafe left and right to the others.",
		seconds = 20,
		set = function(session)
			local places = {
				{ spot(session, 14, 0), "RUN HERE" },
				{ spot(session, 14, 35), "STRAFE LEFT (A)" },
				{ spot(session, 14, -35), "STRAFE RIGHT (D)" },
			}
			local index = 1
			local disc = marker(session, places[1][1], places[1][2])
			return function()
				if near(session.player, places[index][1]) then
					index += 1
					disc:Destroy()
					if index > #places then
						return true
					end
					disc = marker(session, places[index][1], places[index][2])
				end
				return false
			end
		end,
	},
	{
		title = "COUNTER-STRAFE",
		text = "Bullets spray while you move. Strafe, tap the opposite key to stop, then shoot. Hit twice.",
		seconds = 20,
		set = function(session)
			arm(session.player)
			session.stillHits = 0
			local _, humanoid = dummy(session, spot(session, 30, 0), 100000)
			if humanoid then
				local last = humanoid.Health
				humanoid.HealthChanged:Connect(function(health)
					if health < last then
						if os.clock() - session.stillShot < 0.25 then
							session.stillHits += 1
							say(session.player, `GOOD STOP  {math.min(session.stillHits, 2)} / 2`)
						else
							say(session.player, "STRAFE FIRST, STOP, THEN SHOOT")
						end
					end
					last = health
				end)
			end
			return function()
				return session.stillHits >= 2
			end
		end,
	},
	{
		title = "GUNS",
		text = "Hold {Fire} and pull the mouse down to control recoil. Then press {Reload} to reload.",
		seconds = 35,
		set = function(session)
			arm(session.player)
			session.shots = 0
			dummy(session, spot(session, 28, 0), 100000)
			local reloaded = false
			return function()
				local tool = rifle(session.player)
				if session.shots >= 8 and tool and tool:GetAttribute("Reloading") then
					reloaded = true
				end
				say(session.player, if session.shots < 8 then `SHOTS  {session.shots} / 8` else "NOW RELOAD: {Reload}")
				return reloaded
			end
		end,
	},
	{
		title = "AIM",
		text = "Hold {Aim} to aim. Aim for the head and take down both targets.",
		seconds = 25,
		set = function(session)
			arm(session.player)
			local _, first = dummy(session, spot(session, 32, 18), 100)
			local _, second = dummy(session, spot(session, 45, -18), 100)
			return function()
				return (not first or first.Health <= 0) and (not second or second.Health <= 0)
			end
		end,
	},
	{
		title = "GADGET",
		text = "Press {Slot4} for your grenade, then {Fire} to throw it at the targets.",
		seconds = 25,
		set = function(session)
			giveGrenade(session.player)
			for _, angle in { -6, 6 } do
				dummy(session, spot(session, 26, angle), 100)
			end
			local thrown: number? = nil
			return function()
				if not thrown and not toolOf(session.player, grenade) then
					thrown = os.clock()
				end
				return thrown ~= nil and os.clock() - thrown > 1.5 -- long enough to see it go off
			end
		end,
	},
	{
		title = "ABILITY",
		text = "Press {AbilityQ} to ready your Water Wall, then {Fire} to place it.",
		seconds = 25,
		set = function(session)
			giveAbility(session.player)
			return function()
				return ((session.player:GetAttribute("ChargesQ") or 0) :: number) < 1
			end
		end,
	},
	{
		title = "FINAL FIGHT",
		text = "Take down all three. Keep strafing, stop to shoot, and use your grenade or {AbilityQ}.",
		seconds = 26,
		set = function(session)
			arm(session.player)
			giveGrenade(session.player)
			giveAbility(session.player)
			local targets = {}
			for index, angle in { -25, 0, 25 } do
				local made, humanoid = dummy(session, spot(session, 24 + index * 5, angle), 100)
				local root = made and made:FindFirstChild("HumanoidRootPart") :: BasePart?
				if humanoid and root then
					table.insert(targets, { humanoid = humanoid, root = root, home = root.CFrame, phase = index * 2 })
				end
			end
			return function()
				local left = 0
				for _, target in targets do
					if target.humanoid.Health > 0 then
						left += 1
						local side = math.sin(os.clock() * 1.6 + target.phase) * 4 -- from side to side
						local to = target.home * CFrame.new(side, 0, 0)
						if floorUnder(to.Position) then
							target.root.CFrame = to
						end
					end
				end
				say(session.player, `TARGETS LEFT  {left}`)
				return left == 0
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

local function run(session: Session)
	local player = session.player
	local deadline = os.clock() + 5
	repeat
		task.wait(0.1)
	until (player.Character and rifle(player)) or os.clock() > deadline or session.stopped
	local began = os.clock()
	for index, exercise in EXERCISES do
		if session.stopped then
			return
		end
		show(player, `{index}/{#EXERCISES}  {exercise.title}`, exercise.text, workspace:GetServerTimeNow() + exercise.seconds)
		local done = exercise.set(session)
		local ends = os.clock() + exercise.seconds
		while not session.stopped and os.clock() < ends and not done() do
			RunService.Heartbeat:Wait()
		end
		if session.stopped then
			return
		end
		task.wait(0.4) -- to see the last of it
		clear(session)
	end
	local took = math.floor(os.clock() - began)
	show(player, "TUTORIAL COMPLETE", string.format("Finished in %d:%02d. You're ready.", took // 60, took % 60), nil)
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

-- Puts a new body of theirs at the start, with the rifle.
local function place(session: Session, character: Model)
	task.wait(0.2) -- LoadoutService hands out the mode's own guns first
	if session.stopped or session.player.Character ~= character then
		return
	end
	character:PivotTo(session.start)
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
	end
	local session: Session = {
		player = player,
		start = startingSpot(),
		made = {},
		stopped = false,
		movedAt = 0,
		stillShot = 0,
		shots = 0,
		stillHits = 0,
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
	player.Team = nil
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
		show(player, nil, nil, nil)
		LobbyService:send({ player })
		return true
	end
	session.stopped = true
	sessions[player] = nil
	count()
	clear(session)
	show(player, nil, nil, nil)
	for _, name in { FLAG, "AbilityQ", "ChargesQ", "Alive" } do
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
		session.shots += 1
		local root = rootOf(session.player)
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		if Vector3.new(velocity.X, 0, velocity.Z).Magnitude < STOPPED and os.clock() - session.movedAt < RECENTLY then
			session.stillShot = os.clock()
		end
	end
	RunService.Heartbeat:Connect(function()
		for player, session in sessions do
			local root = rootOf(player)
			local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
			if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVING then
				session.movedAt = os.clock()
			end
		end
	end)
end

return TutorialService
