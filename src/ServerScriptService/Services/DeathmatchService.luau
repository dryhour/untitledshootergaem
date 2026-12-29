-- Deathmatch: no teams, no matches and no gun game (the menu's Practice). Everyone's kills are counted, and the first to
-- DeathmatchConfig.Target wins. From then on nobody can be hurt or comes back; jets fly over and bomb the whole map
-- (AgentAbilities.finale), killing everyone but the winner, who won is shown, and everyone goes back to the menu.
-- Each one begins with everyone held where they spawned: until all have loaded in (ready), then for a countdown.
-- Clients read how it is going (DeathmatchController): each player's or bot's DeathmatchKills, and on the folder
-- Phase ("waiting", "countdown", "playing", "finale" or "ended"), Starts (the server time the countdown ends), Target,
-- Leader and LeaderKills, and WinnerId.
-- Everyone spawns with DeathmatchConfig.Armor of shield and a short force field (see protect; attacking ends it), and while it is up can
-- take a main gun from the armory (pick). The server
-- keeps its listing up to date so that the menu's queue (QueueService) can send more players in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MemoryStoreService = game:GetService("MemoryStoreService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared.Held)
local Config = require(Shared.DeathmatchConfig)
local FLAGS = require(Shared.FLAGS)
local Modules = script.Parent.Parent.Modules
local AgentAbilities = require(Modules.AgentAbilities)
local Roster = require(Modules.Roster)
local Spawner = require(Modules.Spawner)
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local AbilityService = require(script.Parent.AbilityService)
local DamageService = require(script.Parent.DamageService)
local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local LoadoutService = require(script.Parent.LoadoutService)
local LobbyService = require(script.Parent.LobbyService)
local SpawnService = require(script.Parent.SpawnService)

local COUNTED = "DeathmatchKills"
local STATS = { "Kills", "Deaths", "Assists" } -- ReplayService's
local LIST_EVERY, LIST_TTL = 10, 30 -- seconds: the server's listing for the menu's queue
local NO_JOINING = 5 -- kills from the end, no more players are sent in

local DeathmatchService = { networker = nil :: any }

local live = false -- the countdown is over
local loaded: { [Player]: boolean } = {} -- their game and its assets are in (ready)
local joined = 0 -- os.clock() of the last to join
local picked: { [any]: string } = {} -- the gun each took from the armory
local fields: { [Model]: { ends: number, at: Vector3? } } = {} -- force fields that are up

local state: Configuration
local over = false -- someone has won, until the next one starts

local function killsOf(who: any): number
	return (who:GetAttribute(COUNTED) or 0) :: number
end

local function showLeader()
	local leader: any, most = nil, 0
	for _, who in Roster.all() do
		if killsOf(who) > most then
			leader, most = who, killsOf(who)
		end
	end
	state:SetAttribute("Leader", if leader then leader.DisplayName else nil)
	state:SetAttribute("LeaderId", if leader then leader.UserId else nil)
	state:SetAttribute("LeaderKills", most)
end

-- The force field's clock starts (again) now.
local function time(character: Model, at: Vector3?)
	fields[character] = { ends = os.clock() + Config.FieldTime, at = at }
	character:SetAttribute(Config.FieldAttribute, workspace:GetServerTimeNow() + Config.FieldTime)
end

local function freeze(character: Model, frozen: boolean)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		root:SetAttribute(Config.FrozenAttribute, frozen or nil)
	end
end

-- Whether everyone in the server has loaded in. False with nobody here.
local function everyoneLoaded(): boolean
	local players = Players:GetPlayers()
	for _, player in players do
		local ok, presence = pcall(function()
			return (player :: any).Presence -- (still Loading while an ad before the game plays)
		end)
		if not loaded[player] or (ok and presence ~= Enum.PlayerPresence.Connected) then
			return false
		end
	end
	return #players > 0
end

local function protect(character: Model)
	if not live then
		freeze(character, true)
	end
	local field = Instance.new("ForceField") -- DamageService and the rest leave its owner alone
	field.Parent = character
	time(character, nil) -- from where it is put, once SpawnService has (SpawnService.placed)
end

local function unprotect(character: Model)
	fields[character] = nil
	local field = character:FindFirstChildOfClass("ForceField")
	if field then
		field:Destroy()
	end
	character:SetAttribute(Config.FieldAttribute, nil)
end

local function checkFields()
	if not live then
		return -- their clock starts when the countdown is over
	end
	for character, field in fields do
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local done = os.clock() >= field.ends or not root
		if not done and root and field.at then
			local moved = root.Position - field.at
			done = Vector3.new(moved.X, 0, moved.Z).Magnitude > Config.FieldRadius
		end
		if done then
			unprotect(character)
		end
	end
end

-- Tells the menu's queue how full we are and whether more may come. The listing is the queue's (it has the access
-- code); without one there is nothing to keep up.
local function list()
	if RunService:IsStudio() or game.PrivateServerId == "" then
		return
	end
	-- (nor to an empty one: whoever plays next gets a new server, with the latest update)
	local open = not over and #Players:GetPlayers() > 0 and ((state:GetAttribute("LeaderKills") or 0) :: number) < Config.Target - NO_JOINING
	local ok, problem = pcall(function()
		MemoryStoreService:GetSortedMap("Deathmatches"):UpdateAsync(game.PrivateServerId, function(old: any, sort)
			if not old then
				return nil
			end
			old.players, old.open, old.version = #Players:GetPlayers(), open, game.PlaceVersion
			return old, sort
		end, LIST_TTL)
	end)
	if not ok then
		warn(`Couldn't list the deathmatch: {problem}`)
	end
end

-- Everyone from none again, in one piece, on a whole map.
local function start()
	for _, who in Roster.all() do
		who:SetAttribute(COUNTED, 0)
		local stats = who:FindFirstChild("leaderstats")
		for _, name in STATS do
			who:SetAttribute(name, 0)
			local value = stats and stats:FindFirstChild(name)
			if value and value:IsA("IntValue") then
				value.Value = 0
			end
		end
	end
	showLeader()
	state:SetAttribute("WinnerId", nil)
	state:SetAttribute("Phase", "waiting")
	live = false
	Spawner.held = false
	over = false
end

-- Waits for everyone to load in, counts down, and lets them go.
local function begin()
	live = false
	DamageService.ceasefire = true
	GrenadeService:lockUntil(math.huge)
	state:SetAttribute("Phase", "waiting")
	local began: number? = nil -- when the first player was here
	while true do
		task.wait(0.25)
		if #Players:GetPlayers() == 0 then
			began = nil
			continue
		end
		began = began or os.clock()
		if (everyoneLoaded() and os.clock() - joined >= Config.Gather) or os.clock() - (began :: number) >= Config.LoadTime then
			break
		end
	end
	local starts = workspace:GetServerTimeNow() + Config.Countdown
	GrenadeService:lockUntil(starts)
	state:SetAttribute("Starts", starts)
	state:SetAttribute("Phase", "countdown")
	task.wait(Config.Countdown)
	live = true
	DamageService.ceasefire = false
	for _, who in Roster.all() do
		local character = who.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root then
			freeze(character, false)
			if fields[character] then
				time(character, root.Position)
			end
		end
	end
	state:SetAttribute("Phase", "playing")
end

local function finish(winner: any)
	over = true
	DamageService.ceasefire = true
	Spawner.held = true
	state:SetAttribute("WinnerId", winner.UserId)
	state:SetAttribute("Phase", "finale")
	task.spawn(list)
	AgentAbilities.finale(winner) -- (until the last bomb has landed)
	task.wait(Config.Settle)
	state:SetAttribute("Phase", "ended")
	task.wait(Config.EndTime)
	if not RunService:IsStudio() then
		LobbyService:send(Players:GetPlayers())
		task.wait(Config.Restart)
	end
	if #Players:GetPlayers() == 0 then
		return
	end
	GrenadeService:reset() -- cover whole again
	AbilityService:reset()
	start()
	for _, who in Roster.all() do
		task.spawn(Spawner.spawn, who)
	end
	begin()
end

-- Called by the Shop screen: takes gun `index` of the armory, in hand now and again every life.
function DeathmatchService.pick(_self, player: Player, index: any)
	local entry = if type(index) == "number" then Config.Armory[index] else nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not entry or over or not character or not fields[character] or not humanoid or humanoid.Health <= 0 then
		return
	end
	picked[player] = entry.Gun
	local tool = LoadoutService:give(player, entry.Gun)
	if tool then
		Held.equip(player, tool) -- (not Humanoid:EquipTool: what is in hand goes by Held)
	end
end

-- Called by DeathmatchController once their game has loaded in, assets and all.
function DeathmatchService.ready(_self, player: Player)
	loaded[player] = true
end

function DeathmatchService.init(self)
	if FLAGS.TEAMS_ENABLED or FLAGS.MATCHES_ENABLED or FLAGS.GUN_GAME or FLAGS.testing() or FLAGS.MODE == "tutorial" then
		return
	end
	state = Instance.new("Configuration")
	state.Name = Config.FolderName
	state:SetAttribute("Target", Config.Target)
	state:SetAttribute("LeaderKills", 0)
	state:SetAttribute("Phase", "waiting")
	state.Parent = ReplicatedStorage
	Shared.FLAGS:SetAttribute("SPAWN_SHIELD", Config.Armor)
	for _, player in Players:GetPlayers() do -- anyone who spawned before this
		if player.Character then
			player.Character:SetAttribute("Shield", Config.Armor)
		end
	end
	LoadoutService.main = function(player: any): string?
		return picked[player]
	end
	self.networker = Networker.server.new("DeathmatchService", self, { self.pick, self.ready })
	SpawnService.placed = function(character: Model)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if fields[character] and root then
			time(character, root.Position)
		end
	end
	local function onPlayer(who: any)
		who.CharacterAdded:Connect(protect)
		if who.Character then
			protect(who.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	Roster.onAdded(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	RunService.Heartbeat:Connect(checkFields)
	DamageService.attacked = function(character: Model) -- their first shot, throw or stab ends it
		if live and fields[character] then
			unprotect(character)
		end
	end
	task.spawn(function()
		while true do
			list()
			task.wait(LIST_EVERY)
		end
	end)
	KillFeedService:onKilled(function(victim: any, killer: any)
		if over or not victim or not killer or killer == victim or not killer.Parent then
			return
		end
		killer:SetAttribute(COUNTED, killsOf(killer) + 1)
		showLeader()
		if killsOf(killer) >= Config.Target then
			finish(killer)
		end
	end)
	Players.PlayerAdded:Connect(function()
		joined = os.clock()
	end)
	task.spawn(begin)
	Players.PlayerRemoving:Connect(function(player)
		picked[player], loaded[player] = nil, nil
		task.defer(showLeader)
	end)
end

return DeathmatchService
