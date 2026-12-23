-- Tuning for matches, with FLAGS.MATCHES_ENABLED (MatchService). Times in seconds.
-- How long a round lasts is RoundConfig's.
return {
	StartWord = "start", -- typed in chat, in the lobby, starts a match
	LoadTime = 30, -- everyone has this long to load in; if someone hasn't by then, everyone goes back to the menu

	SelectTime = 30, -- to pick and lock in an agent; whoever hasn't by then gets one
	LockedDelay = 3, -- once everyone has locked in, this long before the match starts

	-- The first team to win RoundsToWin rounds wins. Sides swap after HalfTime rounds. When both teams are one
	-- round short, it is overtime: sides swap every round, and it takes a lead of OvertimeLead to win.
	RoundsToWin = 5,
	HalfTime = 4,
	OvertimeLead = 2,

	EndTime = 10, -- showing who won, before going back to the lobby

	Credits = {
		-- VALORANT's economy, scaled to our prices: their amounts × about 0.42, as their full buy (rifle, heavy
		-- armor and 400 of abilities: 4,300) is about 1,800 here (a 900 rifle, the 500 shield, 400 of abilities).
		Start = 350, -- at the start of the match and of the second half: the free gun, a 25 shield and an ability
		Max = 3800, -- the most anyone can have
		Kill = 75, -- for each enemy killed
		Plant = 125, -- for every attacker when the bomb goes down, even if they lose the round
		Win = 1250, -- for everyone on the team that wins
		Loss = { 800, 1000, 1200 }, -- the team's first, second, and third (and more) loss in a row; a win resets it
		-- instead of the loss pay: an attacker alive when time runs out with no plant, or a defender alive when
		-- the bomb goes off (they could have saved the round, and keep their guns)
		Survivor = 425,
		Overtime = 2100, -- everyone has exactly this at the start of each overtime round
	},
}
