-- Switches for features of the game.
return {
	TEAMS_ENABLED = true, -- Attackers with a bomb to plant against Defenders; each team spawns at its own end (over RANDOM_SPAWNS_ENABLED)
	RANDOM_SPAWNS_ENABLED = true, -- spawn somewhere random on the map instead of at a SpawnLocation
	RANDOM_GUNS_ENABLED = true, -- spawn with a random main weapon and a random sidearm, instead of Modules/Loadout
	MATCHES_ENABLED = true, -- whole matches (MatchService): a lobby until someone types "start", agent select, a shop and
	-- rounds until a team has won enough; with TEAMS_ENABLED, and over RANDOM_GUNS_ENABLED
}
