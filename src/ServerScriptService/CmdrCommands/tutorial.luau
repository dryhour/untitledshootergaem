return {
	Name = "tutorial",
	Description = "Takes you to the tutorial map and starts the tutorial (again, if you are in it). Name players to send them.",
	Group = "Admin",
	Args = {
		{ Type = "players", Name = "players", Description = "who goes: you, if left out", Optional = true },
	},
}
