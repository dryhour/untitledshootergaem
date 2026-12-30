-- Tuning for the agents' abilities and gadgets (AbilityService, and AgentAbilities for the ones with a Cooldown).
-- Times in seconds, distances in studs. Buying an ability gives one use. Only a Signature ability recharges: once
-- bought it can be used again and again in the round, each time after its Cooldown.
-- Q or E takes an ability out (an orb in hand); the left button uses it, the right button or a weapon puts it away.
return {
	-- What defenders may already put down in the buy phase. It does nothing until the phase is over: the Water Wall lies
	-- lowered, the Shock sticks but doesn't charge, the C4 can't be set off, a bear trap catches nobody and the fog stays in
	-- its canister. (The Dropcam is like that for both sides.)
	PlacedEarly = { WaterWall = true, Shock = true, C4 = true } :: { [string]: boolean },
	-- The same, but for both sides.
	AnyoneEarly = { BearTrap = true, Fog = true, Coffin = true } :: { [string]: boolean },
	-- Taking back what was put down (Modules/PickUps): from at most Reach studs away. An ability taken back outside the buy
	-- phase can be used again after Cooldown.
	PickUp = { Reach = 9, Cooldown = 15 },
	-- The agents' passives (Agents, their Passive; PassiveService for Reinforce and SelfDestruct)
	-- Reinforce: holding the pick up key for Hold seconds at whole cover at most Reach studs away armors it. Bullets don't go
	-- through it any more, it takes Health damage before it is ordinary cover again, and the first blast only takes the
	-- armor off. At most Max a round.
	Reinforce = { Hold = 1.2, Reach = 10, Health = 800, Max = 3 },
	-- SelfDestruct: pressing fire within Time seconds of dying blows up where they fell, once it has charged up for Windup
	-- seconds, with lightning running from the body to the ground (SelfDestructFx). Damage: share of a grenade's. A
	-- bot does it with an enemy within Near studs.
	SelfDestruct = { Time = 3, Windup = 1.1, Damage = 0.8, Near = 14 },
	-- SmokeSight: how much there is to them of the puffs of a smoke cloud, and of the grey inside one. A bot sees Bot studs through one.
	SmokeSight = { Puffs = 0.4, Fog = 0.3, Bot = 30 },
	-- Fragger 1
	-- Voltage Rift: Range from the feet to the landing, Rise = most it can go up or down (one tower level).
	-- Travel grows from TravelMin to TravelMax with the distance; the entrance stays Open that long.
	Rift = { Signature = true, Range = 80, Rise = 16, Cooldown = 30, TravelMin = 0.2, TravelMax = 0.8, Open = 5, Recover = 0.1, Fov = 120, NoFire = 0.5 },
	-- Shock is thrown like a grenade (Throw studs a second where you look, Lift up, falling at Gravity, for at
	-- most Flight seconds; right click lobs it, LobThrow, LobLift and LobGravity, higher and nearer) and sticks to the first
	-- thing it touches: wall, floor or ceiling. There it charges, then for Time seconds a spark runs from it to
	-- anyone who comes within Radius in its sight (the thrower too; again after Again seconds): they are stunned,
	-- slowed to Slow of their speed for SlowTime, their view swaying and blurred for Daze. Then it shorts out for
	-- Fuse seconds and blows up: Damage to enemies right at it, falling to 0.3 of that at Blast studs.
	Shock = { Throw = 110, Lift = 10, LobThrow = 17, LobLift = 34, Gravity = 115, LobGravity = 60, Flight = 4, Radius = 12, Charge = 0.5, Time = 4, Again = 2, Slow = 0.25, SlowTime = 1.25, Daze = 2, Fuse = 0.8, Blast = 9, Damage = 30, Cooldown = 18,
		-- the same, for a machine (Agents, Metal)
		OnMetal = { Slow = 0.15, SlowTime = 2.25, Daze = 3.2, Damage = 1.75 }, -- Damage: times as much
	},
	Breach = { Reach = 45, Delay = 0.9, Damage = 0.4 }, -- Damage: share of a grenade's
	-- Fragger 2
	Flash = { Fuse = 1.3, Reach = 90, Facing = 2.5, FacingDot = 0.3 }, -- seconds blind, and how far in front of you it has to be (1 is dead ahead, 0.3 is about 70 degrees off); looking away, nothing
	-- Flame Wall: the left button rolls the ball out underhand (TossSpeed forward, TossUp up, for at most Toss
	-- seconds; it bounces off walls) and where it lands it runs on along the floor at Speed, turning at most
	-- Turn radians a second toward where its caster looks while the button is held, for Length studs of path
	-- or until it hits a wall, saved every Piece studs. The wall rises behind it as it goes, Delay seconds after each
	-- piece is laid, Height tall and Thickness thick, and burns Time seconds more once the ball has stopped: enemies
	-- in it lose Damage a second (checked Every seconds); its caster, touching it, heals Heal over HealTime once
	-- a cast. Teammates aren't hurt. The cooldown starts on the click.
	FlameWall = { Length = 60, Speed = 35, Turn = 4, Piece = 1.5, Height = 14, Thickness = 2, Time = 8, Damage = 30, Every = 0.2, Heal = 50, HealTime = 8, Cooldown = 22, Toss = 0.8, TossSpeed = 14, TossUp = 3, Delay = 0.1 },
	FlameArmor = { Time = 5, OrbHeight = 3, OrbSize = 2.5, OrbTime = 3, OrbHeal = 40 }, -- blocks one hit; each kill leaves an orb to shoot for it back; OrbHeal: what shooting out an enemy's gives a Recruit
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
	Scan = { MinRange = 60, MaxRange = 210, Charge = 1, Width = 16, Height = 12, Warn = 0.4, Speed = 90, Moving = 0.5, Reveal = 2, Cooldown = 22,
		SlowTime = 3, SlowMove = 0.7, SlowFire = 0.7, -- Zemlya's passive: whoever hers catches, for that long, times as fast
	},
	-- Smokes 1
	-- Supply = seconds it can stand raised on a full tank, from when it is all poured; lowered, an empty one fills again in Recharge seconds. Dry, it
	-- lowers itself, and can be raised again from Least seconds of water. Toggle = least time between lowering and
	-- raising. It stays where it is for the round; once its owner has died it goes with its last water, or on lowering.
	WaterWall = { Length = 120, Height = 26, Thickness = 1, Piece = 1.5, Supply = 8, Recharge = 20, Least = 2, Toggle = 1, Cooldown = 20, Speed = 60, Climb = 0.5, Fall = 0.45 },
	-- The Stim Pistol: one use is a pistol with Shots darts in it, one at a time, Reload seconds after each (the
	-- last Swap of them changing the cartridge). A dart heals whoever it hits, teammate or enemy, by Heal health up to
	-- full, at most Range studs away. Dart: how fast it is seen to fly, studs a second (it hits at once). The right button
	-- puts one in ourselves. For BoostTime seconds it also makes us, or the teammate it hits, move BoostSpeed and fire
	-- BoostFire times as fast (Shared/StimBoost).
	Soothe = { Shots = 3, Reload = 1.8, Swap = 1.6, Heal = 40, Range = 200, Dart = 320, BoostTime = 5, BoostSpeed = 1.12, BoostFire = 1.12 },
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
	-- Airstrike: marked on the same map as Fire Crackers, one spot, one use a round. After Delay a jet (Assets.Models
	-- .FighterJet, Scale times its size) comes into being Approach studs short of the spot and High above its lowest,
	-- flies in slowly (Slow) for everyone to shoot at, and is over it Height above the floor (or Clear above the map's roofs, if that is higher), then
	-- on for Exit. Lead seconds before it is over the spot it lets go its Bombs, which fall for Fall seconds and land Stagger
	-- apart; with the last of them gone it speeds off, up to Fast over Boost seconds. Enemies within Radius lose Damage, falling
	-- from the edge of Full (share of Radius) to Edge of it, once; walls keep them safe. Hits bullets from the other
	-- side bring the jet down; before its first bomb lands, there is no strike. It comes down (at FallSpeed) Margin outside the map and
	-- hurts nobody. Where a map has a skyline round it, it turns up to Turn degrees or goes higher to miss it. Shake: how near it has to pass to shake someone's view, and how hard (1 is a grenade at their feet).
	Airstrike = {
		Reach = 110,
		Climb = 40,
		Marks = 1,
		NoFloors = true, -- its map has no list of floors: it hits whatever is on top
		Radius = 25, -- (a grenade reaches 32)
		Damage = 100,
		Full = 0.45,
		Edge = 0.35,
		Delay = 0.4,
		Slow = 150,
		Fast = 330,
		Boost = 1.4,
		FallSpeed = 160,
		Approach = 560,
		High = 170,
		Height = 60,
		Clear = 28,
		Exit = 560,
		Scale = 3.2,
		Bombs = 4,
		Lead = 0.5,
		Fall = 1.4,
		Stagger = 0.09,
		Hits = 10,
		Margin = 70,
		Turn = 36,
		Shake = 190,
		ShakeMost = 0.75,
	},
	-- Grapple: a hook thrown from the left hand Windup seconds after the press, up to Range studs, flying at HookSpeed and
	-- falling at HookDrop studs/second a second on the way, so a far hold has to be aimed over. It
	-- takes hold of the first surface it meets (Shared/GrappleRules: not people, team walls or anything loose, nor closer
	-- than Nearest) and pulls at up to Pull studs/second, taken up over PullEase seconds; Response: how sharply the pull
	-- turns what speed they had. It lets go Arrive studs from the end, slowed to about ArriveSpeed, with a Hop up. Letting go
	-- on the way keeps the speed (HopMost of it upwards), which fades over Tail seconds. SoftLanding: seconds after it in
	-- which falling doesn't count. MissCooldown: when it takes hold of nothing.
	-- Swinging (left and right held while it pulls): it reels in at only Reel studs/second and swings them round the hook,
	-- pushed SwingPush studs/second faster each second up to SwingSpeed; SwingWeight: share of their weight that hangs on the
	-- rope meanwhile. SwingFade: how fast the swing dies once let go of the keys. SwingTime: extra seconds it may all take.
	Grapple = {
		Signature = true,
		Range = 90,
		Nearest = 7,
		Windup = 0.12,
		HookSpeed = 170,
		HookDrop = 80,
		Pull = 62,
		PullEase = 0.22,
		Response = 13,
		Reel = 12,
		SwingPush = 130,
		SwingSpeed = 50,
		SwingWeight = 0.6,
		SwingFade = 2.5,
		SwingTime = 2.5,
		Arrive = 2.5,
		ArriveSpeed = 16,
		Hop = 27,
		HopMost = 40,
		Tail = 1.2,
		SoftLanding = 1.5,
		Cooldown = 18,
		MissCooldown = 4,
	},
	-- Dropcam: mounted Reach away at most; Fuse = seconds from its first landing; on the ground it drives on at
	-- Speed, turning (at most Turn radians a second) to where its owner looks. It goes off as a grenade's blast
	-- times Damage: cover breaks, and close up it kills.
	Dropcam = { Reach = 35, Fuse = 6, Damage = 1, Speed = 14, Turn = 8, Cooldown = 25 },
	-- Sentinel 2 (Graverobber)
	-- Graverob: takes every ability a dead enemy within Reach studs had. They take its own place on the key, one after the other;
	-- each can be used once, the next one Between seconds after the last. It is back when they have all been used, and only
	-- then can she take more.
	Graverob = { Signature = true, Reach = 9, Cooldown = 1, Between = 15 },
	-- The bear trap: Open seconds from being put down until it is open (she is held there that long). An enemy whose feet
	-- come within Wide and Deep studs of its middle, along its jaws and across them, and no more than High over the floor,
	-- loses Damage and is stuck until they have pulled it off, Pry seconds of holding Use. A bullet sets it off. Shut on
	-- nobody it lies there Fade seconds more.
	-- It goes Ahead studs in front of her, or nearer with a wall or an edge there.
	BearTrap = { Ahead = 2.2, Open = 1.1, Wide = 1.7, Deep = 1.4, High = 1.3, Damage = 25, Pry = 2, Fade = 4 },
	-- Coffin: a wall of grave dirt that comes up out of the floor in Rise seconds, at most Reach studs away and no nearer than
	-- Near: Wide, High and Deep studs (lower under a ceiling, but not under Least; it goes on into walls beside it). Enemies' bullets take its Health; a blast
	-- within Blast studs breaks it.
	Coffin = { Reach = 14, Near = 4.5, Wide = 20, High = 7.7, Deep = 1.8, Least = 3, Rise = 0.7, Health = 350, Blast = 9 },
	-- Initiator 3 (Ghost)
	-- Eye: a white orb that floats off the way they look for Time seconds at Speed studs a second, hangs there Stay seconds and
	-- is gone. At the end of its way it scans once: every enemy it can see within Reach studs is highlighted for Reveal seconds.
	Eye = { Signature = true, Speed = 32, Time = 1, Stay = 0.7, Reach = 90, Reveal = 0.5, Cooldown = 35 },
	-- Experience: they leave their body where it stands for Time seconds and look round as a ghost, which only goes forward, at
	-- Speed (running is 25), and comes round to where they look a little late (Lag: how quickly it takes up a turn) and no faster than (at most
	-- Turn radians a second). Shooting the ghost hurts them, as shooting their body does. Size: what is shot at; Up: its middle and Eyes: its eyes, over
	-- where it walks. It floats Hover studs over the floor; looking up it climbs, as fast as Climb studs a second, to Rise studs over
	-- the floor, and from there it comes down slowly (Sink), or quickly looking down.
	Experience = { Time = 4, Speed = 38, Turn = 3.8, Lag = 10, Look = 1, Hover = 0.8, Rise = 5, Climb = 14, Sink = 2, Size = Vector3.new(2.2, 5, 1.6), Up = 2.4, Eyes = 4.2 },
	-- Controller 2 (Reaper)
	-- Shroud: one smoke grenade's cloud (GrenadeConfig), marked on the map as Fire Crackers are; it goes up Delay seconds after.
	-- Anywhere: only the middle of it needs room, however narrow it is round that.
	Shroud = { Anywhere = true, Reach = 100, Climb = 40, Marks = 1, Radius = 13, Delay = 0.7 },
	-- Fog: a canister stood on the floor at most Reach studs away, which takes Health damage. After Delay a low white fog runs
	-- out of it at Speed, up to Radius studs along the floor, round walls; it is High studs deep (whoever stands in it that
	-- low is in it) and drawn in patches Cell studs apart. Supply = seconds it can be pink on a full tank, when it shows
	-- the enemies in it; white, an empty one fills again in Recharge seconds. Least and Toggle as the Water Wall's.
	Fog = { Reach = 12, Health = 80, Delay = 0.6, Radius = 20, Cell = 5, Speed = 12, High = 3.5, Supply = 5, Recharge = 20, Least = 2, Toggle = 1 },
}
