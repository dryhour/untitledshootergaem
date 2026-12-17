-- Tuning for the bomb, with FLAGS.TEAMS_ENABLED. Times in seconds, distances in studs.
return {
	PlantTime = 3, -- holding the button
	Fuse = 45, -- from planted to the explosion
	DefuseTime = 7, -- holding the button
	DefuseRange = 7, -- how near the bomb a defender has to be
	PickupRange = 5, -- how near a dropped one an attacker has to walk
	Drift = 5, -- moving further than this while planting or defusing stops it

	-- Ticking: once a second, then faster and faster for the last RushTime
	TickTime = 1,
	RushTime = 12,
	FastestTick = 0.1, -- right before it explodes

	-- The explosion kills everyone within KillRadius of it, and nobody further off
	KillRadius = 70,
	GoreRadius = 40, -- torn apart this close
	Knock = 60,
	LimbSpeed = 55,
}
