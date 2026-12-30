-- Tuning for the bomb, with FLAGS.TEAMS_ENABLED. Times in seconds, distances in studs.
return {
	PlantTime = 3, -- holding the button
	Fuse = 45, -- from planted to the explosion
	QuickFuse = 25, -- the same in quickplay
	DefuseTime = 7, -- holding the button
	DefuseRange = 7, -- how near the bomb a defender has to be
	PickupRange = 5, -- how near a dropped one a bot has to walk to take it
	BotWait = 4, -- seconds bots leave a dead carrier's bomb hovering before one of them may take it
	PressRange = 8, -- how near one a player has to be to pick it up with F
	Float = 1.5, -- studs a dropped one hovers off the ground
	Bob = 0.25, -- and how far it bobs up and down (clients only)
	Spin = 1.2, -- radians a second it turns (clients only)
	Settle = 0.3, -- seconds a dropped one lies where it landed before it rises to hover
	Rise = 0.6, -- and how long that takes (clients only)
	StartInset = 1, -- studs in from the front edge of the attackers' spawn, where it waits at the start of a round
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
