-- What the menu says about the agents and what they carry (Lobby/Roster). Shared/Agents has the rest: names, prices, guns.
-- Keep it true to what they do (Shared/AbilityConfig in the game place).
return {
	-- by their id in Agents
	Agents = {
		Fragger1 = "Steps through rifts to be first in, and stuns whoever is waiting.",
		Fragger2 = "Cuts a site in half with fire, and wears it to walk in.",
		Scanner1 = "Shakes enemies out of cover, then shows the team where they are.",
		Smokes1 = "A boat crewman who shuts lanes with water and keeps the team alive.",
		Anchor1 = "Holds a site with explosives, and watches the rest of it on camera.",
		Striker1 = "Swings in on a hook, and calls a jet down on the site.",
		Anchor2 = "Traps the way in, and takes the abilities of the dead.",
		Smokes2 = "Covers the team in smoke, and sees who walks through the mist.",
		Scanner2 = "Leaves his body to look round the corner first.",
	} :: { [string]: string },

	-- by Item. Stopped: what puts an end to it, if there is something
	Items = {
		Grenade = { Text = "Throw it, and it blows up a moment later. It breaks weak cover." },
		Flash = { Text = "Blinds everyone who has it on their screen. Close up, it lasts longer.", Stopped = "LOOKING AWAY" },
		Smoke = { Text = "Throw it to fill a spot with smoke." },
		Drone = { Text = "Drive it along the floor to look ahead. It blows up when you say so, or when its time is up.", Stopped = "BULLETS" },
		C4 = { Text = "Toss it on a wall or the floor, and set it off when you like.", Stopped = "BULLETS" },
		BearTrap = { Text = "Set it on the floor. Whoever steps in it is hurt, and stuck until they pull it off.", Stopped = "BULLETS" },
		Shock = { Text = "It sticks where you throw it and stuns everyone it can see nearby. Then it blows up.", Stopped = "WALLS" },
		FlameWall = { Text = "Roll a ball of fire and steer it where you look. A burning wall rises behind it.", Stopped = "SHOOTING THE BALL" },
		Mud = { Text = "Throw a stone that shakes the ground. Enemies on it are slow and loud." },
		WaterWall = { Text = "Roll out a ball. A wall of water rises behind it, up or down as you like.", Stopped = "RUNNING DRY" },
		Crackers = { Text = "Mark two spots on the map. Fire crackers drop there and go off in bursts." },
		Grapple = { Text = "A hook that pulls you to what it catches. Let go early to keep your speed." },
		Coffin = { Text = "A wall of grave dirt rises in front of you and blocks the way.", Stopped = "BULLETS AND BLASTS" },
		Fog = { Text = "A canister of low mist. Turn it pink to see the enemies standing in it.", Stopped = "BULLETS" },
		Experience = { Text = "Leave your body and look round as a ghost. Shots at either one hurt you.", Stopped = "TIME" },
		Rift = { Text = "Aim at a spot and step through to it. Aim up, and it opens in the air." },
		FlameArmor = { Text = "Flames that take one hit for you. Every kill leaves a ball of fire to shoot for more.", Stopped = "ONE HIT" },
		Scan = { Text = "Hold it to send a wave further. Enemies who move as it passes light up." },
		Soothe = { Text = "Three darts that heal a teammate and speed them up, or you with right click." },
		Dropcam = { Text = "Stick a camera to a wall. Then drop it, drive it in and blow it up." },
		Airstrike = { Text = "Mark a spot on the map. A jet flies in and drops its bombs there.", Stopped = "SHOOTING THE JET DOWN" },
		Graverob = { Text = "Take every ability a dead enemy had. Each can be used once." },
		Shroud = { Text = "Mark a spot on the map, and it fills with smoke." },
		Eye = { Text = "A white orb floats off ahead. Where it stops, it marks every enemy it can see.", Stopped = "WALLS" },
	} :: { [string]: { Text: string, Stopped: string? } },

	Recharges = { Rift = true, Grapple = true, Graverob = true, Eye = true } :: { [string]: boolean }, -- the rest is one use for each buy
}
