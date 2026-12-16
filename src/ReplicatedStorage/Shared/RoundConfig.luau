-- Tuning for rounds, with FLAGS.TEAMS_ENABLED. Times in seconds.
return {
	BuyTime = 30, -- at the start of each round; the TeamWalls go away when it ends
	WallTransparency = 0.4, -- while they are up
	BombDelay = 2, -- into the round, before a random attacker gets the bomb
	NextRound = 8, -- after the bomb explodes or is defused
}
