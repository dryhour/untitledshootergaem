return {
	Name = "flag",
	Description = "Turns one of the game's FLAGS on or off, or sets a number one such as AI_DIFFICULTY (see `flags`).",
	Group = "Admin",
	Args = {
		{ Type = "string", Name = "name", Description = "e.g. RANDOM_GUNS_ENABLED" },
		{ Type = "string", Name = "value", Description = "true or false, or a number" },
	},
}
