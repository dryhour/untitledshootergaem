-- Tuning for rounds, with FLAGS.TEAMS_ENABLED. Times in seconds.
return {
	BuyTime = 30, -- at the start of each round; the TeamWalls go away when it ends
	QuickBuyTime = 10, -- the same in quickplay, where they can go on buying until they leave their spawn (MatchService)
	QuickJoin = 20, -- quickplay: seconds after that in which whoever comes in still plays the round
	RoundTime = 100, -- after buy time; if the bomb isn't planted by then, the defenders win
	WallTransparency = 0.4, -- while they are up
	BombDelay = 2, -- into the round, before a random attacker gets the bomb
	NextRound = 4, -- after a round is over (RoundResult's banner has to be gone by then)
}
