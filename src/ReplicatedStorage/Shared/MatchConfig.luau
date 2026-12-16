-- Tuning for matches, with FLAGS.MATCHES_ENABLED (MatchService). Times in seconds.
-- How long a round lasts is RoundConfig's.
return {
	StartWord = "start", -- typed in chat, in the lobby, starts a match

	SelectTime = 30, -- to pick and lock in an agent; whoever hasn't by then gets one
	LockedDelay = 3, -- once everyone has locked in, this long before the match starts

	-- The first team to win RoundsToWin rounds wins. Sides swap after HalfTime rounds. When both teams are one
	-- round short, it is overtime: sides swap every round, and it takes a lead of OvertimeLead to win.
	RoundsToWin = 5,
	HalfTime = 4,
	OvertimeLead = 2,

	EndTime = 10, -- showing who won, before going back to the lobby

	Credits = {
		Start = 800, -- at the start of the match and of the second half
		Max = 9000,
		Kill = 200,
		Plant = 300, -- for every attacker, when the bomb goes down
		Win = 3000,
		Loss = 1900,
		LossBonus = 500, -- more for each round in a row the team has lost before
		MaxLoss = 2900,
		Overtime = 5000, -- everyone has exactly this at the start of each overtime round
	},
}
