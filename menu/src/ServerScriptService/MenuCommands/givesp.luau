return {
	Name = "givesp",
	Description = "Gives Seige Points to you, or to the players named. They are saved.",
	Group = "Admin",
	Args = {
		{ Type = "positiveInteger", Name = "amount", Description = "how many" },
		{ Type = "players", Name = "players", Description = "who; you, without it", Optional = true },
	},
}
