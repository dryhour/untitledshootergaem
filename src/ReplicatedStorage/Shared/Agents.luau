-- The agents everyone picks from at the start of a match (MatchService). A team can't have the same one twice.
--   Short = their initials, shown where there is no room for (or no) Icon
--   Icon = their picture, for agent select and the top bar
--   Character = their model in Assets.Characters, for what they wear (AgentLooks)
--   Guns = three models in Assets.Models.Guns, in the order the shop sells them. The first is free every round,
--     with iron sights; the others cost Price credits. Kind is what the shop calls it.
--   Passive = what they can do without buying anything (Shared/Passives), if there is something
--   Gadget = what goes in inventory slot 4. Ability (Q) and Expensive (E) are used with those keys.
--     Item says what each one is (AbilityService does them). Buying one gives one use. Taken: it can't be bought.
--   Color = their role's
local CLASS = {
	Fragger = Color3.fromRGB(235, 70, 70),
	Smokes = Color3.fromRGB(145, 95, 230),
	Anchor = Color3.fromRGB(65, 130, 235),
	Scanner = Color3.fromRGB(240, 200, 60),
}

return {
	Order = { "Fragger1", "Fragger2", "Scanner1", "Smokes1", "Anchor1", "Striker1", "Anchor2", "Smokes2", "Scanner2" },

	All = {
		Fragger1 = {
			Name = "Jumper", -- (wears no model from Assets.Characters: his body is his own, PlayerBody's "Jumper")
			Short = "JP",
			Icon = "rbxassetid://116310509085473",
			Kit = "Electricity",
			Role = "Fragger",
			Color = CLASS.Fragger,
			Guns = {
				{ Gun = "Charlie and Satina USP .45", Kind = "Pistol" },
				{ Gun = "Klobb M4-A1 TACTICAL", Kind = "Rifle", Price = 700 },
				{ Gun = "U-100 MK II", Kind = "LMG", Price = 1000 },
			},
			Gadget = { Name = "Grenade", Item = "Grenade", Price = 150 },
			Ability = { Name = "Shock", Item = "Shock", Price = 150 }, -- Q
			Expensive = { Name = "Voltage Rift", Item = "Rift", Price = 300 }, -- E, the signature
		},
		Fragger2 = {
			Name = "Recruit", -- (wears no model from Assets.Characters: his body is his own, PlayerBody's "Recruit")
			Short = "RC",
			Icon = "rbxassetid://87855454844472",
			Kit = "Fire",
			Passive = { Id = "OrbHeal", Name = "Feed the Fire", Text = "Shooting out an enemy's flame armor ball heals you" },
			Role = "Fragger",
			Color = CLASS.Fragger,
			Guns = {
				{ Gun = "Klobb M1911", Kind = "Pistol" },
				{ Gun = "M1014", Kind = "Shotgun", Price = 600 },
				{ Gun = "Forge Tac SCAR H", Kind = "Heavy Rifle", Price = 900 },
			},
			Gadget = { Name = "Flashbang", Item = "Flash", Price = 125 },
			Ability = { Name = "Flame Wall", Item = "FlameWall", Price = 150 }, -- Q
			Expensive = { Name = "Flame Armor", Item = "FlameArmor", Price = 300 }, -- E
		},
		Scanner1 = {
			Name = "Zemlya", -- (wears no model from Assets.Characters: her body is her own, PlayerBody's "Zemlya")
			Voice = "Female", -- which cries of pain it has; without one, the male ones
			Short = "ZM",
			Icon = "rbxassetid://88806590525101",
			Kit = "Earth",
			Passive = { Id = "ScanSlow", Name = "Aftershock", Text = "Whoever your scan catches moves and shoots slower" },
			Role = "Scanner",
			Color = CLASS.Scanner,
			Guns = {
				{ Gun = "Bloxxing Hi-Power", Kind = "Pistol" },
				{ Gun = "Bloxchester 1894", Kind = "Single Shot Rifle", Price = 400 },
				{ Gun = "Kalash-200", Kind = "Rifle", Price = 900 },
			},
			Gadget = { Name = "Shootable Drone", Item = "Drone", Price = 200 },
			Ability = { Name = "Earthquake", Item = "Mud", Price = 150 }, -- Q
			Expensive = { Name = "Scan", Item = "Scan", Price = 300 }, -- E
		},
		Smokes1 = {
			Name = "Sailor", -- (was Puffo) a boat crewman, with a body of his own (PlayerBody)
			Short = "SR",
			Icon = "rbxassetid://95333877009506",
			Kit = "Water",
			Role = "Smokes",
			Color = CLASS.Smokes,
			Guns = {
				{ Gun = "Hawk & Little P226", Kind = "Pistol" },
				{ Gun = "1887", Kind = "Shotgun", Price = 500 },
				{ Gun = "C8-Tactical", Kind = "Rifle", Price = 900 },
			},
			Gadget = { Name = "Smoke", Item = "Smoke", Price = 100 },
			Ability = { Name = "Water Wall", Item = "WaterWall", Price = 150 }, -- Q
			Expensive = { Name = "Stim Pistol", Item = "Soothe", Price = 300 }, -- E
		},
		Anchor1 = {
			Name = "Pigeon", -- (was Reze) a SWAT demolition expert, with a body of her own (PlayerBody)
			Short = "PG",
			Icon = "rbxassetid://129461628142027",
			Kit = "Explosion",
			Role = "Anchor",
			Color = CLASS.Anchor,
			Guns = {
				{ Gun = "Tecci", Kind = "Machine Pistol" },
				{ Gun = "E22", Kind = "Rifle", Price = 700 },
				{ Gun = "AWPer", Kind = "Sniper", Price = 1400 },
			},
			Gadget = { Name = "C4", Item = "C4", Price = 200 },
			Ability = { Name = "Fire Crackers", Item = "Crackers", Price = 150 }, -- Q
			Expensive = { Name = "Dropcam", Item = "Dropcam", Price = 300 }, -- E
		},
		Striker1 = { -- a robot, with a body of its own instead of a Character (PlayerBody)
			Name = "Ace",
			Steps = "Robot", -- its own footsteps and jump (FootstepConfig.Own); without them, everyone's
			Metal = true, -- shot, it sparks and rings instead of bleeding (EffectsController.wound)
			Short = "AC",
			Icon = "rbxassetid://117263645229098",
			Kit = "Military",
			Passive = { Id = "SelfDestruct", Name = "Self-Destruct", Text = "Press fire just after you die to blow up. Electricity hurts you more" },
			Role = "Fragger",
			Color = CLASS.Fragger,
			Guns = {
				{ Gun = "Bernadetta M92FS", Kind = "Pistol" },
				{ Gun = "Charlie and Satina MP-5", Kind = "SMG", Price = 500 },
				{ Gun = "Klobb M-16-A1", Kind = "Battle Rifle", Price = 900 },
			},
			Gadget = { Name = "Flashbang", Item = "Flash", Price = 125 },
			Ability = { Name = "Grapple", Item = "Grapple", Price = 150 }, -- Q
			Expensive = { Name = "Airstrike", Item = "Airstrike", Price = 300 }, -- E
		},
		Anchor2 = {
			Name = "Graverobber", -- a prisoner in an iron mask, with a body of her own (PlayerBody)
			Voice = "Female",
			Short = "GR",
			Icon = "rbxassetid://132840917945610",
			Kit = "Theft",
			Passive = { Id = "Reinforce", Name = "Reinforce", Text = "Hold the pick up key at cover to armor it" },
			Role = "Anchor",
			Color = CLASS.Anchor,
			Guns = {
				{ Gun = "Makarova", Kind = "Pistol" },
				{ Gun = "Charlie and Satina UMP-45 LW", Kind = "SMG", Price = 550 },
				{ Gun = "FAL", Kind = "Battle Rifle", Price = 900 },
			},
			Gadget = { Name = "Bear Trap", Item = "BearTrap", Price = 200 },
			Ability = { Name = "Coffin", Item = "Coffin", Price = 150 }, -- Q
			Expensive = { Name = "Snatch", Item = "Graverob", Price = 300 }, -- E
		},
		Smokes2 = {
			Name = "Reaper", -- a beggar in a cloth cloak, with a body of his own (PlayerBody)
			Short = "RP",
			Icon = "rbxassetid://106033050828548",
			Kit = "Smoke",
			Passive = { Id = "SmokeSight", Name = "Smoke Sight", Text = "You see much further through smoke" },
			Role = "Smokes",
			Color = CLASS.Smokes,
			Guns = {
				{ Gun = "L35", Kind = "Pistol" },
				{ Gun = "1887", Kind = "Shotgun", Price = 500 },
				{ Gun = "Forge Tac SCAR L", Kind = "Rifle", Price = 900 },
			},
			Gadget = { Name = "Grenade", Item = "Grenade", Price = 150 },
			Ability = { Name = "Mist", Item = "Fog", Price = 150 }, -- Q
			Expensive = { Name = "Smokescreen", Item = "Shroud", Price = 300 }, -- E
		},
		Scanner2 = {
			Name = "Ghost", -- a French soldier in a white tank top, with a body of his own (PlayerBody)
			Short = "GH",
			Icon = "rbxassetid://99048832352046",
			Kit = "Spirit",
			Role = "Scanner",
			Color = CLASS.Scanner,
			Guns = {
				{ Gun = "Geist 17", Kind = "Pistol" },
				{ Gun = "Charlie & Satina MP-7", Kind = "SMG", Price = 500 },
				{ Gun = "Klobb XR177", Kind = "Battle Rifle", Price = 900 },
			},
			Gadget = { Name = "Flashbang", Item = "Flash", Price = 125 },
			Ability = { Name = "Experience", Item = "Experience", Price = 150 }, -- Q
			Expensive = { Name = "Eye", Item = "Eye", Price = 300 }, -- E
		},
	} :: { [string]: any },
	-- Abilities no agent has yet: only for testing (the `ability` command and the AbilityTest screen)
	Unassigned = {} :: { { Name: string, Item: string } },
}
