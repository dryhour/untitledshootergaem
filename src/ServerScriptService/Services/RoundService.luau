-- With FLAGS.TEAMS_ENABLED, plays rounds. Everyone gets one life, starting at their spawn behind the
-- TeamWalls for buy time; the walls go away when it ends. The round is over once the bomb
-- explodes or is defused, or a whole team is dead; but with the bomb planted, dead attackers can still
-- win, so it has to be defused. The dead spectate until then (SpectateController). RoundController shows the time.
-- Each player has an Alive attribute, so clients know even when the character isn't streamed in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.RoundConfig)
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local Networker = require(ReplicatedStorage.Packages.Networker)

local BombService = require(script.Parent.BombService)
local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local TeamService = require(script.Parent.TeamService)
local AbilityService = require(script.Parent.AbilityService)
local InventoryService = require(script.Parent.InventoryService)
local Roster = require(script.Parent.Parent.Modules.Roster)
local Spawner = require(script.Parent.Parent.Modules.Spawner)

-- In workspace:GetServerTimeNow(), which clients share, so a late message doesn't put their clock behind.
local buyEnds = 0
local roundEnds = 0 -- unless the bomb is planted by then
local playing = false -- a round is going on
local QUICK = FLAGS.MODE == "quickplay"
local open = false -- quickplay: everyone who was there has been spawned, so whoever comes now has to be too
local joinable = false -- it is early enough to join it
local fielded: { [string]: boolean } = {} -- the teams that had anyone in this round

local RoundService = {}

-- Puts up or takes away every part in Map.TeamWalls. Down, bullets go through them too.
local function setWalls(up: boolean)
	local map = CurrentMap.get()
	local walls = map and map:FindFirstChild("TeamWalls")
	for _, part in if walls then walls:GetDescendants() else {} do
		if part:IsA("BasePart") then
			part.CanCollide = up
			part.CanQuery = up
			part.CanTouch = up
			-- one with a picture on it (the scrolling hexagons) shows only that
			part.Transparency = if up and not part:FindFirstChildOfClass("Texture") then Config.WallTransparency else 1
		elseif part:IsA("Texture") then
			part.Transparency = if up then (part:GetAttribute("Shown") or 0) :: number else 1
		end
	end
end

local function waitForTeam(player: Player)
	while player.Parent and not player.Team do
		task.wait()
	end
end

-- Gives a player their one life for this round.
local function spawnPlayer(player: Player)
	if player:GetAttribute("InTutorial") or (FLAGS.MODE == "quickplay" and not player.Team) then
		return -- (in quickplay without a team they are still choosing one: MatchService.side)
	end
	waitForTeam(player)
	player.ReplicationFocus = nil
	if player:GetAttribute("AFK") == "away" then -- they only watch (AfkService)
		if player.Character then
			player.Character:Destroy()
			player.Character = nil
		end
		player:SetAttribute("Alive", false)
		if player.Team then
			fielded[player.Team.Name] = true -- a team of nobody else has lost
		end
		return
	end
	if not pcall(Spawner.spawn, player) then
		return -- they are leaving
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not player.Team then
		return
	end
	humanoid.Died:Once(function()
		if player.Character == character then
			player:SetAttribute("Alive", false)
		end
	end)
	player:SetAttribute("Alive", true)
	fielded[player.Team.Name] = true
end

local function spawnAll()
	table.clear(fielded)
	local waiting = 0
	for _, player in Roster.all() do
		waiting += 1
		task.spawn(function()
			spawnPlayer(player)
			waiting -= 1
		end)
	end
	local deadline = os.clock() + 5
	while waiting > 0 and os.clock() < deadline do
		task.wait()
	end
end

-- Goes by the body too: one that falls out of the map can be gone without ever having died.
local function isAlive(player: Player): boolean
	if not player:GetAttribute("Alive") then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and character.Parent and humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") then
		return true
	end
	player:SetAttribute("Alive", false)
	return false
end

-- Whether everyone this team had in the round is dead or gone.
local function eliminated(side: string): boolean
	if not fielded[side] then
		return false
	end
	for _, player in Roster.all() do
		if TeamService:isOn(player, side) and isAlive(player) then
			return false
		end
	end
	return true
end

-- Called by RoundController once it is listening.
function RoundService.ready(self, player: Player)
	self.networker:fire(player, "buying", buyEnds)
end

-- Called by SpectateController: they are dead and want to watch someone. Their surroundings are loaded
-- instead of their own body's. Only teammates, while there are any.
function RoundService.watch(_self, player: Player, given: any)
	local target: any = given
	if typeof(target) ~= "Instance" then
		return
	end
	if not target:IsA("Player") then
		-- a bot's folder (Shared/Bots): the bot itself
		local bot = nil
		for _, other in Roster.bots() do
			if Roster.folderOf(other) == target then
				bot = other
			end
		end
		if not bot then
			return
		end
		target = bot
	end
	if player:GetAttribute("Alive") or not target:GetAttribute("Alive") then
		return
	end
	local who: any = target
	if who.Team ~= player.Team then
		for _, other in Roster.all() do
			if other:GetAttribute("Alive") and other.Team == player.Team then
				return
			end
		end
	end
	local character = who.Character
	player.ReplicationFocus = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Called by SpectateController: a dead attacker with nobody left to watch looks at the planted bomb. What is loaded
-- for them goes by a part of our own, as the bomb's goes away when it explodes.
local bombFocus: Part? = nil
function RoundService.watchBomb(_self, player: Player)
	local position = BombService:where()
	if player:GetAttribute("Alive") or not position or not BombService:isPlanted() or not TeamService:isOn(player, "Attackers") then
		return
	end
	for _, other in Roster.all() do
		if TeamService:isOn(other, "Attackers") and other:GetAttribute("Alive") then
			return
		end
	end
	local focus = bombFocus
	if not focus or not focus.Parent then
		focus = Instance.new("Part")
		focus.Name = "BombFocus"
		focus.Anchored, focus.CanCollide, focus.CanQuery, focus.CanTouch = true, false, false, false
		focus.Transparency = 1
		focus.Size = Vector3.one
		focus.Parent = workspace
		bombFocus = focus
	end
	(focus :: Part).Position = position
	player.ReplicationFocus = focus
end

function RoundService.play(self)
	setWalls(true)
	BombService:clear()
	GrenadeService:reset() -- cover whole again
	AbilityService:reset()
	InventoryService:clear()
	KillFeedService:newRound()
	if not FLAGS.MATCHES_ENABLED then
		TeamService:balance() -- in a match the teams stay as they are (MatchService)
	end
	joinable = true
	-- before anyone spawns, so they can't do anything early
	buyEnds = workspace:GetServerTimeNow() + (if QUICK then Config.QuickBuyTime else Config.BuyTime)
	roundEnds = buyEnds + Config.RoundTime
	GrenadeService:lockUntil(buyEnds)
	self.networker:fireAll("buying", buyEnds)
	self.networker:fireAll("started")
	if self.onStart then
		self.onStart(buyEnds, roundEnds) -- MatchService
	end
	open = true
	spawnAll()
	BombService:handOut(Config.BombDelay)
	playing = true

	local wallsUp = true
	while not BombService:isOver() do
		local now = workspace:GetServerTimeNow()
		if wallsUp and now >= buyEnds then
			wallsUp = false
			joinable = false
			setWalls(false)
		end
		if not BombService:isPlanted() and now >= roundEnds then
			BombService:finish("timeUp") -- nobody planted it in time
		elseif not BombService:isPlanted() and eliminated("Attackers") then
			BombService:finish("attackersDead")
		elseif eliminated("Defenders") then -- planted or not: nobody is left to defuse it (it ticks on: BombService)
			BombService:finish("defendersDead")
		end
		task.wait(0.1)
	end
	playing = false
	joinable, open = false, false
	self.networker:fireAll("ended") -- the round is over: no more watching the bomb
	if self.onEnd then
		self.onEnd(BombService:outcome()) -- MatchService
	end
	task.wait(Config.NextRound)
end

-- Quickplay: whether someone who comes in now still plays this round.
function RoundService.canJoin(_self): boolean
	return open and not BombService:isOver() and not BombService:isPlanted() and workspace:GetServerTimeNow() < buyEnds + Config.QuickJoin
end

-- Quickplay: they have chosen a side and who to be (MatchService). They get their life for this round if it has only just
-- begun, or else the next one's.
function RoundService.join(self, player: Player)
	if self:canJoin() and not player:GetAttribute("Alive") then
		task.spawn(spawnPlayer, player)
	end
end

-- The match was called off in the middle of a round (MatchService.halt, which has stopped the thread playing it).
function RoundService.stop(self)
	playing, joinable, open = false, false, false
	buyEnds, roundEnds = 0, 0
	GrenadeService:lockUntil(0)
	GrenadeService:reset()
	AbilityService:reset()
	InventoryService:clear()
	BombService:clear()
	setWalls(true)
	self.networker:fireAll("buying", 0)
	self.networker:fireAll("ended")
end

function RoundService.init(self)
	if not FLAGS.TEAMS_ENABLED then
		setWalls(false)
		return
	end
	self.networker = Networker.server.new("RoundService", self, { self.ready, self.watch, self.watchBomb })
	-- one life; spawnPlayer does it (Roblox makes no bodies at all: Modules/Spawner)
	setWalls(true)
	Players.PlayerAdded:Connect(function(player)
		if QUICK then
			return -- (they choose a side first: join)
		end
		waitForTeam(player)
		if not player.Team then
			return
		end
		if joinable then
			if not player.Character then
				spawnPlayer(player)
			end
		elseif playing and not fielded[player.Team.Name] and not BombService:isOver() then
			BombService:finish("restart") -- there was nobody on their side to play against
		end
	end)
	if FLAGS.MATCHES_ENABLED then
		return -- MatchService plays the rounds
	end
	task.spawn(function()
		while true do
			repeat
				task.wait() -- at least once, so every service has started
			until #Players:GetPlayers() > 0
			self:play()
		end
	end)
end

return RoundService
