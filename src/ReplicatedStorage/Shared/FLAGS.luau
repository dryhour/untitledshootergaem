-- Switches for features of the game. These are the defaults; an admin can change one while the game
-- runs (the "flag" command in Cmdr, F2). The change is kept as an attribute on this module, so clients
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
