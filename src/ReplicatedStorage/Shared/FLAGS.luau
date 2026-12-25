-- Switches for features of the game. These are the defaults; an admin can change one while the game
-- runs (the "flag" command in Cmdr, [). The change is kept as an attribute on this module, so clients
-- see it too. TEAMS_ENABLED, MATCHES_ENABLED and ABILITY_TEST_MODE are only read as the server starts.
local RunService = game:GetService("RunService")

local DEFAULTS = {
	TEAMS_ENABLED = true, -- Attackers with a bomb to plant against Defenders; each team spawns at its own end (over RANDOM_SPAWNS_ENABLED)
	RANDOM_SPAWNS_ENABLED = true, -- spawn somewhere random on the map instead of at a SpawnLocation
	RANDOM_GUNS_ENABLED = true, -- spawn with a random main weapon and a random sidearm, instead of Modules/Loadout
	MATCHES_ENABLED = true, -- whole matches (MatchService): a lobby until someone types "start", agent select, a shop and
	-- rounds until a team has won enough; with TEAMS_ENABLED, and over RANDOM_GUNS_ENABLED
	ABILITY_TEST_MODE = false, -- in Studio only (pressing Play): no teams or matches, so you spawn straight onto the
	-- map with random guns and respawn when you die; every ability is free, a list on the left puts any of them on
	-- Q or E, and dummies stand and walk around the map. Off, Studio plays the real game.
	TUTORIAL_TEST_MODE = false, -- in Studio only (pressing Play): straight into the tutorial, as in its own server (Server.server)
	GUNS_DROP = true, -- the dead drop their gun for others to pick up; off in practice
	SPAWN_SHIELD = 0, -- shield everyone spawns with each life, outside matches (a 1v1 gives 25)
	HEAL_ON_KILL = false, -- a kill gives the killer their health back (a 1v1 does)
	GUN_GAME = false, -- one gun at a time, a new one with every kill, a kill with the last wins: the menu's gun game 1v1
	SPAWN_APART = false, -- random spawns keep away from living players, as far as the map allows (a 1v1 does)
	KILL_CAM = false, -- after dying, a replay of how: set by the menu's 1v1 button (Server.server)
	GUN_THROWING = true, -- you can drop the gun in hand with G (thrown the way you look); off in practice
	MODE = "match", -- which game mode this is, for the maps it can be played on (MapPools): match, practice, duel or gungame
	MAP = "", -- the name of the map to play (in Assets.Maps), or empty for a random one
	AI_ENABLED = true, -- with TEAMS_ENABLED: bots fill every slot people haven't taken (five a side), for the
	-- whole match: they buy, carry and plant the bomb, hold angles, defuse and use their abilities (BotService)
	BLOCK_FAKE_SHOTS = false, -- shots fired without pulling the trigger do nothing (Modules/TriggerCheck); off, they are only noted
	FOG_OF_WAR = true, -- each player is sent only the enemies their side could see (VisibilityService, Modules/Pvs); off, everyone
	-- is sent everyone
	CORRECT_SPREAD = true, -- shots said to be more accurate than they can be get the spread they should have (Modules/SpreadCheck)
	SERVER_AUTHORITY = true, -- the server checks where everyone says they are, and puts back whoever couldn't have got there
	-- (SelfService); off, it believes anyone, so speed and wall cheats go unseen: for testing. The "fly" command needs it off
	PUNISH_CHEATERS = true, -- someone with enough hidden flags is banned for an hour and the match ends (PunishService); off, it
	-- is only written in the server's log
	AI_DIFFICULTY = 3, -- how good the bots are: 1 easy, 2 normal, 3 hard (read when the bots are made)
	PLAYER_BODIES = true, -- everyone is drawn with the new uniformed bodies (PlayerBody); off, the old ones. Only looks
}

local TEST_OFF = { TEAMS_ENABLED = true, MATCHES_ENABLED = true } -- what test mode turns off

local function read(name: string): any
	local changed = script:GetAttribute(name)
	if changed ~= nil then
		return changed
	end
	return DEFAULTS[name]
end

-- Whether this is Studio's test mode (ABILITY_TEST_MODE).
local function testing(): boolean
	return RunService:IsStudio() and read("ABILITY_TEST_MODE") == true
end

return setmetatable({ DEFAULTS = DEFAULTS, testing = testing }, {
	__index = function(_, name: string): any
		if TEST_OFF[name] and testing() then
			return false
		end
		return read(name)
	end,
}) :: any
