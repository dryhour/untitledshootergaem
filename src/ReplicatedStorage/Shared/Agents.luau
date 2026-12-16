-- The agents everyone picks from at the start of a match (MatchService). A team can't have the same one twice.
--   Short = what their icon says
--   Guns = three models in Assets.Guns, in the order the shop sells them. The first is free every round,
--     with iron sights; the others cost Price credits. Kind is what the shop calls it.
--   Gadget, Ability = their other things in the shop. Item says what buying one gives ("Grenade");
--     without one there is nothing to buy yet.
return {
	Order = { "Fragger1", "Fragger2", "Scanner1", "Smokes1", "Anchor1" },

	All = {
		Fragger1 = {
			Name = "Fragger 1",
			Short = "F1",
			Role = "Duelist",
			Color = Color3.fromRGB(235, 95, 75),
			Guns = {
				{ Gun = "Charlie and Satina USP .45", Kind = "Pistol" },
				{ Gun = "Klobb M4-A1 TACTICAL", Kind = "Rifle", Price = 2050 },
				{ Gun = "U-100 MK II", Kind = "LMG", Price = 3200 },
			},
			Gadget = { Name = "Grenade", Item = "Grenade", Price = 300 },
			Ability = { Name = "Unnamed Ability" },
		},
		Fragger2 = {
			Name = "Fragger 2",
			Short = "F2",
			Role = "Duelist",
			Color = Color3.fromRGB(240, 140, 60),
			Guns = {
				{ Gun = "Klobb M1911", Kind = "Pistol" },
				{ Gun = "M1014", Kind = "Shotgun", Price = 1850 },
				{ Gun = "Forge Tac SCAR H", Kind = "Heavy Rifle", Price = 2900 },
			},
			Gadget = { Name = "Grenade", Item = "Grenade", Price = 300 },
			Ability = { Name = "Unnamed Ability" },
		},
		Scanner1 = {
			Name = "Scanner 1",
			Short = "S1",
			Role = "Initiator",
			Color = Color3.fromRGB(60, 175, 120),
			Guns = {
				{ Gun = "Bloxxing Hi-Power", Kind = "Pistol" },
				{ Gun = "Bloxchester 1894", Kind = "Single Shot Rifle", Price = 1100 },
				{ Gun = "Kalash-200", Kind = "Rifle", Price = 2900 },
			},
			Gadget = { Name = "Unnamed Gadget" },
			Ability = { Name = "Unnamed Ability" },
		},
		Smokes1 = {
			Name = "Smokes 1",
			Short = "C1",
			Role = "Controller",
			Color = Color3.fromRGB(130, 100, 220),
			Guns = {
				{ Gun = "Hawk & Little P226", Kind = "Pistol" },
				{ Gun = "1887", Kind = "Shotgun", Price = 1600 },
				{ Gun = "C8-Tactical", Kind = "Rifle", Price = 2900 },
			},
			Gadget = { Name = "Unnamed Gadget" },
			Ability = { Name = "Unnamed Ability" },
		},
		Anchor1 = {
			Name = "Anchor 1",
			Short = "A1",
			Role = "Sentinel",
			Color = Color3.fromRGB(70, 140, 230),
			Guns = {
				{ Gun = "Uzi", Kind = "Machine Pistol" },
				{ Gun = "E22", Kind = "Rifle", Price = 2050 },
				{ Gun = "AWPer", Kind = "Sniper", Price = 4700 },
			},
			Gadget = { Name = "Unnamed Gadget" },
			Ability = { Name = "Unnamed Ability" },
		},
	} :: { [string]: any },
}
