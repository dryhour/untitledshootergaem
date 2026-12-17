-- Switches for features of the game. These are the defaults; an admin can change one while the game
-- runs (the "flag" command in Cmdr, F2). The change is kept as an attribute on this module, so clients
-- see it too. TEAMS_ENABLED and MATCHES_ENABLED are only read as the server starts.
local DEFAULTS = {
	TEAMS_ENABLED = true, -- Attackers with a bomb to plant against Defenders; each team spawns at its own end (over RANDOM_SPAWNS_ENABLED)
	RANDOM_SPAWNS_ENABLED = true, -- spawn somewhere random on the map instead of at a SpawnLocation
	RANDOM_GUNS_ENABLED = true, -- spawn with a random main weapon and a random sidearm, instead of Modules/Loadout
	MATCHES_ENABLED = true, -- whole matches (MatchService): a lobby until someone types "start", agent select, a shop and
	-- rounds until a team has won enough; with TEAMS_ENABLED, and over RANDOM_GUNS_ENABLED
}

return setmetatable({ DEFAULTS = DEFAULTS }, {
	__index = function(_, name: string): any
		local changed = script:GetAttribute(name)
		if changed ~= nil then
			return changed
		end
		return DEFAULTS[name]
	end,
}) :: any
