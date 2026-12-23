-- The game modes a career keeps matches of, in the order the menu shows them. Id is the mode's name in FLAGS.MODE (and
-- MapPools). To add one: a line here, and have the game tell HistoryService how each match of it ends.
-- Practice isn't here: nobody wins it.
return {
	{ Id = "match", Name = "MATCH" },
	{ Id = "duel", Name = "1V1" },
	{ Id = "gungame", Name = "GUN GAME" },
}
