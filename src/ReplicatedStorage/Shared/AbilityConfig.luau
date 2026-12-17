-- Tuning for the agents' abilities and gadgets (AbilityService, and TowerAbilities for the ones with a Cooldown).
-- Times in seconds, distances in studs. An ability with a Cooldown can be used again and again in a round once bought.
-- Q or E takes an ability out (an orb in hand); the left button uses it, the right button or a weapon puts it away.
return {
	-- Fragger 1
	-- Voltage Rift: Range from the feet to the landing, Rise = most it can go up or down (one tower level).
	-- Travel grows from TravelMin to TravelMax with the distance; the entrance stays Open that long.
	Rift = { Range = 80, Rise = 16, Cooldown = 25, TravelMin = 0.2, TravelMax = 0.8, Open = 5, Recover = 0.1, Fov = 100 },
	-- Shock sticks to a wall Reach away at most, charges, then pulses; everyone in Radius is slowed to
	-- Slow of their speed until SlowTime after the last hit (the thrower too). No damage.
	Shock = { Reach = 60, Speed = 140, Radius = 12, Charge = 0.5, Pulses = 2, Every = 1, Slow = 0.65, SlowTime = 1.25, Cooldown = 18 },
	Breach = { Reach = 45, Delay = 0.9, Damage = 0.4 }, -- Damage: share of a grenade's
	-- Fragger 2
	Flash = { Fuse = 1.3, Reach = 90, Facing = 2.5, Away = 0.5 }, -- seconds blind, looking at it or not
	FlameWall = { Length = 44, Height = 10, Time = 8, Damage = 5, Every = 0.25 },
	FlameArmor = { Time = 12, OrbHeight = 3, OrbSize = 2.5, OrbTime = 3 }, -- blocks one hit; each kill leaves an orb to shoot for it back
	-- Scanner 1
	Drone = { Time = 8, Speed = 34, Health = 40 },
	-- Mud Puddle: thrown at most Range, Radius across, lasts Time from landing; enemies touching it move at
	-- Slow of their speed and squelch every Squelch seconds, heard Hearing studs away. Throw: Speed, Lift, Gravity.
	Mud = { Range = 60, Radius = 12, Time = 6, Slow = 0.6, Squelch = 0.6, Hearing = 40, Cooldown = 18, Speed = 62, Lift = 6, Gravity = 70 },
	-- Scan: a lane MinRange long on a tap, MaxRange after Charge seconds held; Width and Height around chest
	-- height. The wave leaves Warn seconds after release at Speed; an enemy moving faster than Moving (or in the
	-- air) as it passes is outlined for Reveal seconds.
	Scan = { MinRange = 25, MaxRange = 90, Charge = 1, Width = 16, Height = 12, Warn = 0.4, Speed = 90, Moving = 0.5, Reveal = 2, Cooldown = 22 },
	-- Smokes 1
	-- Supply = seconds it can stand raised; Life = seconds from the cast, lowered or not; Toggle = least time
	-- between lowering and raising. The cooldown starts once it is gone.
	WaterWall = { Length = 80, Height = 16, Thickness = 1, Piece = 2, Supply = 8, Life = 15, Toggle = 1, Cooldown = 20 },
	-- Heals everyone in Radius but the caster by Heal of their max health, Pulses times, Every seconds apart.
	Soothe = { Radius = 14, Pulses = 10, Every = 0.5, Heal = 0.1, Cooldown = 25 },
	-- Anchor 1
	C4 = { Damage = 1 },
	-- Bursts of #Pops pops, Gap apart, Pause between bursts; each pop hurts enemies in Radius by its amount.
	Crackers = { Reach = 60, Radius = 10, Warn = 0.5, Bursts = 3, Pops = { 15, 15, 20 }, Gap = 0.2, Pause = 0.6, Cooldown = 18 },
	-- Dropcam: mounted Reach away at most; Fuse = seconds from its first landing; on the ground it drives on at
	-- Speed, turning (at most Turn radians a second) to where its owner looks.
	Dropcam = { Reach = 35, Fuse = 6, Radius = 10, Damage = 60, Speed = 14, Turn = 8, Cooldown = 25 },
}
