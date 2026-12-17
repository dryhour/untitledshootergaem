-- Tuning for the agents' abilities and gadgets (AbilityService). Times in seconds, distances in studs.
return {
	-- Fragger 1
	Shock = { Arm = 0.8, Pulses = 5, Every = 0.8, Radius = 14, Damage = 6, Slow = 0.5 },
	Breach = { Reach = 45, Delay = 0.9, Damage = 0.4 }, -- Damage: share of a grenade's
	-- Fragger 2
	Flash = { Fuse = 1.3, Reach = 90, Facing = 2.5, Away = 0.5 }, -- seconds blind, looking at it or not
	FlameWall = { Length = 44, Height = 10, Time = 8, Damage = 5, Every = 0.25 },
	FlameArmor = { Shield = 50, Time = 10 }, -- a kill leaves an orb; shoot it for the shield again
	-- Scanner 1
	Drone = { Time = 8, Speed = 34, Health = 40 },
	Mud = { Radius = 10, Time = 14, Slow = 0.45 },
	Scan = { Radius = 50, Pulses = 3, Every = 1.2, Moving = 3 }, -- sees only who is moving faster than this
	-- Smokes 1
	WaterWall = { Length = 56, Height = 12, Time = 12 },
	Soothe = { Reach = 70 },
	-- Anchor 1
	C4 = { Damage = 1 },
	Crackers = { Pops = 6, Every = 0.45, Spread = 9, Damage = 0.15, Arm = 0.7 },
	Camera = { Reach = 35, Time = 5, Speed = 30, Health = 40, Damage = 0.8 },
}
