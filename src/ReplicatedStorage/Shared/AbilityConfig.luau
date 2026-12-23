-- Tuning for the agents' abilities and gadgets (AbilityService, and AgentAbilities for the ones with a Cooldown).
-- Times in seconds, distances in studs. Buying an ability gives one use. Only a Signature ability recharges: once
-- bought it can be used again and again in the round, each time after its Cooldown.
-- Q or E takes an ability out (an orb in hand); the left button uses it, the right button or a weapon puts it away.
return {
	-- Fragger 1
	-- Voltage Rift: Range from the feet to the landing, Rise = most it can go up or down (one tower level).
	-- Travel grows from TravelMin to TravelMax with the distance; the entrance stays Open that long.
	Rift = { Signature = true, Range = 80, Rise = 16, Cooldown = 30, TravelMin = 0.2, TravelMax = 0.8, Open = 5, Recover = 0.1, Fov = 120, NoFire = 0.5 },
	-- Shock is thrown like a grenade (Throw studs a second where you look, Lift up, falling at Gravity, for at
	-- most Flight seconds; right click lobs it, LobThrow and LobLift, higher and nearer) and sticks to the first
	-- thing it touches: wall, floor or ceiling. There it charges, then for Time seconds a spark runs from it to
	-- anyone who comes within Radius in its sight (the thrower too; again after Again seconds): they are stunned,
	-- slowed to Slow of their speed for SlowTime, their view swaying and blurred for Daze. Then it shorts out for
	-- Fuse seconds and blows up: Damage to enemies right at it, falling to 0.3 of that at Blast studs.
	Shock = { Throw = 110, Lift = 14, LobThrow = 17, LobLift = 34, Gravity = 60, Flight = 4, Radius = 12, Charge = 0.5, Time = 4, Again = 2, Slow = 0.25, SlowTime = 1.25, Daze = 2, Fuse = 0.8, Blast = 9, Damage = 30, Cooldown = 18 },
	Breach = { Reach = 45, Delay = 0.9, Damage = 0.4 }, -- Damage: share of a grenade's
	-- Fragger 2
	Flash = { Fuse = 1.3, Reach = 90, Facing = 2.5, FacingDot = 0.3 }, -- seconds blind, and how far in front of you it has to be (1 is dead ahead, 0.3 is about 70 degrees off); looking away, nothing
	-- Flame Wall: the left button rolls the ball out underhand (TossSpeed forward, TossUp up, for at most Toss
	-- seconds; it bounces off walls) and where it lands it runs on along the floor at Speed, turning at most
	-- Turn radians a second toward where its caster looks while the button is held, for Length studs of path
	-- or until it hits a wall, saved every Piece studs. Delay seconds later the wall rises from the near end at
	-- Rise studs a second, Height tall and Thickness thick, and burns Time seconds from the first flame: enemies
	-- in it lose Damage a second (checked Every seconds); its caster, touching it, heals Heal over HealTime once
	-- a cast. Teammates aren't hurt. The cooldown starts on the click.
	FlameWall = { Length = 60, Speed = 35, Turn = 4, Piece = 1.5, Height = 14, Thickness = 2, Rise = 150, Time = 8, Damage = 30, Every = 0.2, Heal = 50, HealTime = 8, Cooldown = 22, Toss = 0.8, TossSpeed = 14, TossUp = 3, Delay = 0.1 },
	FlameArmor = { Time = 5, OrbHeight = 3, OrbSize = 2.5, OrbTime = 3 }, -- blocks one hit; each kill leaves an orb to shoot for it back
	-- Scanner 1
	-- Drone: walks along the floor for Time seconds at Speed (WASD, any way), jumps at Jump studs a second
	-- (falling at Gravity) once every JumpEvery seconds, and sees only Vision studs (fog for its pilot, and the
	-- minimap). Health: how much shooting breaks it. When its time is up, or its pilot clicks, it goes off: at
	-- most Blast damage, none past BlastReach, and the cover round it blown out. Look: how much faster the mouse
	-- turns it than it turns us.
	Drone = { Time = 8, Look = 2, Speed = 20, Health = 40, Jump = 30, JumpEvery = 5, Gravity = 100, Vision = 45, Blast = 25, BlastReach = 14 },
	-- Mud Puddle (an earthquake): a stone thrown at most Range; the ground in Radius splits and shakes for Time
	-- from landing, a tremor every Tremor seconds; enemies standing in it move at Slow of their speed and their
	-- steps crunch every Squelch seconds, heard Hearing studs away. Throw: Speed, Lift, Gravity.
	Mud = { Range = 75, Radius = 12, Time = 6, Slow = 0.6, Squelch = 0.6, Tremor = 0.45, Hearing = 40, Cooldown = 18, Speed = 90, Lift = 4, Gravity = 80 },
	-- Scan: a lane MinRange long on a tap, MaxRange after Charge seconds held; Width and Height around chest
	-- height. The wave leaves Warn seconds after release at Speed; an enemy moving faster than Moving (or in the
	-- air) as it passes is outlined for Reveal seconds.
	Scan = { MinRange = 60, MaxRange = 210, Charge = 1, Width = 16, Height = 12, Warn = 0.4, Speed = 90, Moving = 0.5, Reveal = 2, Cooldown = 22 },
	-- Smokes 1
	-- Supply = seconds it can stand raised; Life = seconds from the cast, lowered or not; Toggle = least time
	-- between lowering and raising. The cooldown starts once it is gone.
	WaterWall = { Length = 80, Height = 26, Thickness = 1, Piece = 1.5, Supply = 8, Life = 15, Toggle = 1, Cooldown = 20, Speed = 60, Climb = 0.5, Fall = 0.45 },
	-- The Stim Pistol: one use is a pistol with Shots darts in it, one at a time, Reload seconds after each (the
	-- last Swap of them changing the cartridge). A dart heals whoever it hits, teammate or enemy, by Heal health up to
	-- full, at most Range studs away. Dart: how fast it is seen to fly, studs a second (it hits at once).
	Soothe = { Shots = 3, Reload = 1.8, Swap = 1.6, Heal = 40, Range = 200, Dart = 320 },
	-- Anchor 1
	-- A small underhand toss: Speed along the aim and Lift up, falling at Gravity, plus Carry of how fast the thrower is
	-- moving. Aimed level it comes down about 14 studs away. It sticks where it first hits.
	C4 = { Damage = 1, Speed = 14, Lift = 20, Gravity = 60, Carry = 0.5 },
	-- Placed on a map, like a called-in strike: up to Marks spots at once, each at most Reach studs away (flat)
	-- and Climb studs above or below; each drops in from at most Drop studs up, Launch seconds after the last.
	-- Bursts of #Pops pops, Gap apart, Pause between bursts; each pop hurts enemies in Radius by its amount.
	-- The first pop blows out the cover around it, like a grenade. On landing it scatters into Pieces
	-- crackers across the ring, and the pops go off among them.
	Crackers = {
		Reach = 60,
		Climb = 40,
		Marks = 2,
		Drop = 25,
		Launch = 0.35,
		Radius = 10,
		Warn = 0.5,
		Bursts = 12,
		Pieces = 9,
		Pops = { 15, 15, 20 },
		Gap = 0.2,
		Pause = 0.6,
		Cooldown = 18,
	},
	-- Dropcam: mounted Reach away at most; Fuse = seconds from its first landing; on the ground it drives on at
	-- Speed, turning (at most Turn radians a second) to where its owner looks. It goes off as a grenade's blast
	-- times Damage: cover breaks, and close up it kills.
	Dropcam = { Reach = 35, Fuse = 6, Damage = 1, Speed = 14, Turn = 8, Cooldown = 25 },
}
