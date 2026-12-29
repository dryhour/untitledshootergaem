-- The game modes a career keeps matches of, in the order the menu shows them. Id is the mode's name in FLAGS.MODE (and
-- MapPools). To add one: a line here, and have the game tell HistoryService how each match of it ends.
-- Practice (deathmatch, DeathmatchService) isn't here: a win against bots isn't kept.
-- Ranked: sitting out rounds in it (AfkService) gets a ban from its queue.
return {
	{ Id = "match", Name = "UNRATED", Ranked = true },
	{ Id = "quickplay", Name = "QUICKPLAY" },
	{ Id = "duel", Name = "1V1" },
	{ Id = "gungame", Name = "GUN GAME" },
}
