-- Tuning for deathmatch (the menu's Practice: everyone for themselves). The first to Target kills wins; then jets fly over,
-- the whole map is bombed (AgentAbilities.finale) and it is over (DeathmatchService). Times in seconds, distances in studs.
return {
	FolderName = "Deathmatch", -- in ReplicatedStorage: how it is going, in its attributes
	Target = 20, -- kills

	-- The finale
	Speed = 1.8, -- times as fast as the Airstrike ability's: the jets and their falling bombs
	Flyby = 0.5, -- until the formation that only flies over sets off
	Wing = 7, -- jets in it
	Apart = 48, -- between them, across; each pair is also a little behind the last (Behind)
	Behind = 0.13,
	Bombing = 1.4, -- until the first jet with bombs sets off
	Strikes = 18, -- the most places that are hit, spread evenly over the map
	Spacing = 42, -- the least between them
	Gap = 0.15, -- between one and the next, from one end of the map to the other
	Kill = 34, -- how near a strike kills, walls or not; the last one kills whoever is left but the winner

	Settle = 1.8, -- after the last bomb, until who won is shown
	EndTime = 9, -- showing it, before everyone goes back to the menu
	Restart = 20, -- anyone still here this long after that (the teleport failed) plays another; in Studio, at once
}
