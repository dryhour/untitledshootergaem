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

	-- Quickplay: a match is QuickRounds rounds. Then who won is shown for QuickResult, and everyone votes for the next map for
	-- VoteTime (or only VoteHurry more once all of them have); the map that won is shown for VoteShown, and it starts over.
	QuickRounds = 10,
	QuickResult = 5,
	VoteTime = 15,
	VoteHurry = 3,
	VoteShown = 3,

	RejoinGrace = 60, -- a team whose last player lost their connection isn't given up on for this long: they may be on their way back

	-- Someone who does nothing for a whole round is AFK: they only watch, from the next round on, until they do something,
	-- and play again the round after that (AfkService). Each time counts, in ranked modes (GameModes), toward a ban from the queue,
	-- which starts as their match ends or they leave it.
	Afk = {
		Bans = { 0, 5 * 60, 15 * 60, 60 * 60, 6 * 60 * 60, 24 * 60 * 60 }, -- seconds, for the first time, the second...; the last goes on
		Forget = 7 * 24 * 60 * 60, -- after this long without another, it starts from none again
	},

	Credits = {
		-- VALORANT's economy, scaled to our prices: their amounts × about 0.56, as their full buy (rifle, heavy armor
		-- and abilities) is about 4,300, and ours up to 2,400 (a 900 rifle, the 500 shield, 450 of abilities, a gadget
		-- and attachments). So, as there: a win pays for most of a full buy, and saving for a round after a loss for all of it.
		Start = 450, -- at the start of the match and of the second half: the free gun, a 25 shield, an ability and a gadget
		Max = 5000, -- the most anyone can have
		Kill = 125, -- for each enemy killed
		Plant = 175, -- for every attacker when the bomb goes down, even if they lose the round
		Win = 1700, -- for everyone on the team that wins
		Loss = { 1100, 1350, 1600 }, -- the team's first, second, and third (and more) loss in a row; a win resets it
		-- instead of the loss pay: an attacker alive when time runs out with no plant, or a defender alive when
		-- the bomb goes off (they could have saved the round, and keep their guns)
		Survivor = 550,
		Overtime = 2800, -- everyone has exactly this at the start of each overtime round
	},
	-- Quickplay: the least anyone has in each round of a half, with their kills and plants on top (like VALORANT's
	-- Swiftplay, which pays everyone a set amount by round). From the third on it is a full buy, attachments too.
	QuickCredits = { 800, 1600, 2400, 2400 },
}
