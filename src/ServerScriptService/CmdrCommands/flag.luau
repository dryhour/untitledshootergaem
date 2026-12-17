return {
	Name = "flag",
	Description = "Turns one of the game's FLAGS on or off (see `flags`).",
	Group = "Admin",
	Args = {
		{ Type = "string", Name = "name", Description = "e.g. RANDOM_GUNS_ENABLED" },
		{ Type = "boolean", Name = "on", Description = "true or false" },
	},
}
