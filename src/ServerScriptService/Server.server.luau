-- Starts every service in the Services folder.
-- The main menu place has no Assets or Map, so the game's services would error there. Only the menu's own run.
local MENU_PLACE = 90881652790568
local MENU_MODULES = { DataService = true, QueueService = true, MarketService = true, PointsService = true, CharacterService = true, CrateService = true, EquipService = true, PartyService = true, CareerService = true, CmdrService = true, AnnounceService = true, SettingsService = true }

-- Practice (the menu's button sends one player alone with { mode = "practice" }): no teams and no matches, random
-- spawns and guns, and bots at difficulty 2: gun game. The flags have to be set before the services start, so
-- the server waits for that first player to arrive and looks at where they came from.
if game.PlaceId ~= MENU_PLACE then
	local Players = game:GetService("Players")
	local deadline = os.clock() + 10
	while #Players:GetPlayers() == 0 and not game:GetService("RunService"):IsStudio() and os.clock() < deadline do
		task.wait()
	end
	local first = Players:GetPlayers()[1]
	local ok, data = pcall(function()
		return if first then first:GetJoinData() else nil
	end)
	local teleport = if ok and data then data.TeleportData else nil
	if type(teleport) == "table" and (teleport.mode == "duel" or teleport.mode == "gungame") then
		-- a 1v1: the same as practice (deathmatch: no teams or matches, random spawns and guns, nothing dropped), with
		-- no bots, on the map the menu named
		local flags = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS")
		flags:SetAttribute("TEAMS_ENABLED", false)
		flags:SetAttribute("MATCHES_ENABLED", false)
		flags:SetAttribute("RANDOM_SPAWNS_ENABLED", true)
		flags:SetAttribute("RANDOM_GUNS_ENABLED", true)
		flags:SetAttribute("GUNS_DROP", false)
		flags:SetAttribute("GUN_THROWING", false)
		flags:SetAttribute("AI_ENABLED", false)
		flags:SetAttribute("KILL_CAM", true)
		flags:SetAttribute("SPAWN_SHIELD", 25)
		flags:SetAttribute("HEAL_ON_KILL", true)
		flags:SetAttribute("SPAWN_APART", true)
		flags:SetAttribute("MODE", if teleport.mode == "gungame" then "gungame" else "duel")
		flags:SetAttribute("GUN_GAME", true) -- every 1v1 is a gun game: the same gun for both, a new one with each kill
		flags:SetAttribute("MAP", if type(teleport.map) == "string" then teleport.map else "")
	elseif type(teleport) == "table" and teleport.mode == "quickplay" then
		-- a match that never stops, with bots, on a smaller map (CurrentMap): people join a side of it at any time (MatchService)
		local flags = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS")
		flags:SetAttribute("AI_ENABLED", true)
		flags:SetAttribute("AI_DIFFICULTY", 1.5) -- between easy and normal: people come here to warm up
		flags:SetAttribute("MODE", "quickplay")
	elseif type(teleport) == "table" and teleport.mode == "match" and teleport.ai == true then
		-- the queue waited for people and nobody came: a normal match with bots in the empty places
		game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS"):SetAttribute("AI_ENABLED", true)
	elseif
		(type(teleport) == "table" and teleport.mode == "tutorial" and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0)
		or (game:GetService("RunService"):IsStudio() and (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS")) :: any).TUTORIAL_TEST_MODE)
	then
		-- the tutorial (TutorialService sent them): a server of their own, on its map, with nothing else going on. Only
		-- a reserved server can be one, so nobody can turn a public server into it by what their client says.
		local flags = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS")
		for _, name in { "TEAMS_ENABLED", "MATCHES_ENABLED", "RANDOM_SPAWNS_ENABLED", "RANDOM_GUNS_ENABLED", "GUNS_DROP", "GUN_THROWING", "AI_ENABLED", "ABILITY_TEST_MODE" } do
			flags:SetAttribute(name, false)
		end
		flags:SetAttribute("MODE", "tutorial")
		flags:SetAttribute("MAP", "Nuked Town")
	elseif type(teleport) == "table" and teleport.mode == "practice" then
		local flags = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS")
		flags:SetAttribute("TEAMS_ENABLED", false)
		flags:SetAttribute("MATCHES_ENABLED", false)
		flags:SetAttribute("RANDOM_SPAWNS_ENABLED", true)
		flags:SetAttribute("RANDOM_GUNS_ENABLED", true)
		flags:SetAttribute("GUNS_DROP", false)
		flags:SetAttribute("GUN_THROWING", false)
		flags:SetAttribute("AI_ENABLED", true)
		flags:SetAttribute("AI_DIFFICULTY", 2)
		flags:SetAttribute("MODE", "practice")
	end
	-- the map the menu chose, which they saw on their way here; FLAGS.MAP goes first when it names one, but not over a map
	-- an admin restarted the game on (mapChosen, RestartService)
	if type(teleport) == "table" and type(teleport.map) == "string" then
		local flags = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FLAGS")
		if teleport.mapChosen == true or (require(flags) :: any).MAP == "" then
			flags:SetAttribute("MAP", teleport.map)
		end
	end
end

-- First the map, picked at random (CurrentMap): the services read it.
if game.PlaceId ~= MENU_PLACE then
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CurrentMap")).load()
end

local services = {}
for _, module in script.Parent:WaitForChild("Services"):GetChildren() do
	if game.PlaceId ~= MENU_PLACE or MENU_MODULES[module.Name] then
		table.insert(services, require(module))
	end
end

for _, service in services do
	if service.init then
		service:init()
	end
end
