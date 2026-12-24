-- Tuning for deathmatch (the menu's Practice: everyone for themselves). The first to Target kills wins; then jets fly over,
-- the whole map is bombed (AgentAbilities.finale) and it is over (DeathmatchService). Times in seconds, distances in studs.
return {
	FolderName = "Deathmatch", -- in ReplicatedStorage: how it is going, in its attributes
	Target = 40, -- kills
	Armor = 50, -- the shield everyone spawns with, each life

	-- Before it begins: nobody can move until everyone has loaded in and the countdown is over
	Countdown = 5,
	Gather = 3, -- seconds with nobody new joining before the countdown, so a group arriving together all makes it
	LoadTime = 30, -- it begins without anyone who still hasn't loaded in this long after the wait began
	FrozenAttribute = "Frozen", -- on a body's root while it can't move (MovementSimulation, BotMover)

	-- The spawn force field: nothing hurts them, until FieldTime is up, they are FieldRadius from where they spawned, or
	-- they shoot, throw or stab
	FieldTime = 5,
	FieldRadius = 8, -- along the ground
	FieldAttribute = "SpawnField", -- on the body while it is up: the server time it ends

	-- The armory (Interface/Game/Shop): free, only while the force field is up. It opens by itself on spawning. The one
	-- taken is their main gun every life.
	Armory = {
		{ Gun = "AWPer", Kind = "Sniper" },
		{ Gun = "Klobb M4-A1 TACTICAL", Kind = "Rifle" },
		{ Gun = "1887", Kind = "Shotgun" },
	},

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
