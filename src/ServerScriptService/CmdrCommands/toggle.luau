return {
	Name = "toggle",
	Description = "For testing: turns something on for you, or off again. These are cheats to try the cheat checks on (see `suspects`).",
	Group = "Admin",
	Args = {
		function(context)
			return {
				Type = context.Cmdr.Util.MakeEnumType("thing", { "aimbot", "esp", "triggerbot", "triggerbot2", "nospread", "derek" }),
				Name = "thing",
				Description = "aimbot, esp (enemies show through walls), triggerbot (fires the remote), triggerbot2 (pulls the trigger), nospread, or derek (aimbot, esp and nospread at once, with the anticheat leaving you alone meanwhile)",
			}
		end,
	},
}
