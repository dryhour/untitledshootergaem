return {
	Name = "freeabilities",
	Description = "For testing: your abilities never run out, have no cooldowns and work in the buy phase. "
		.. "false puts everything back to normal, and a match gives you your agent's abilities again when you next spawn.",
	Group = "Admin",
	Args = {
		{ Type = "boolean", Name = "on", Description = "true or false" },
	},
}
