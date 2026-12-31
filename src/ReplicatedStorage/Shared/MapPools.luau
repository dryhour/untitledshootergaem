-- Which maps each game mode is played on. A mode's list holds names of maps in ReplicatedStorage.Assets.Maps; an empty
-- list means any map. A map can also name its modes itself, with an attribute "Modes" on it (e.g. "duel,gungame"):
-- either puts it in the pool. FLAGS.MAP, when set, still picks one map by name over all of this.
-- quickplay plays its own made smaller: only those there is a small one of (the game's Shared/SmallMaps).
-- The modes: match (the queue's normal game), practice (the menu's Practice), duel (1v1), gungame (the gun game 1v1).
return {
	-- Chorus is off for now: to have it back, add it here
	match = { "Nuked Town", "Oilrig", "La Vida" },
	quickplay = { "Nuked Town", "Oilrig", "La Vida" },
	practice = { "Nuked Town", "Oilrig", "La Vida" },
	duel = { "Scrims" },
	gungame = { "Scrims" },
} :: { [string]: { string } }
