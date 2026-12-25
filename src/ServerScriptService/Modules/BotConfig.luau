-- Everything about how the bots (BotService) play that is meant to be tweaked. Times in seconds, distances in studs,
-- angles in degrees.
--
-- A weight is how much a bot likes one thing next to the others in the same list: at 2 it is picked twice as often as
-- something at 1, and at 0 (or taken out) never. Only the sizes next to each other matter. A chance is from 0 (never)
-- to 1 (always).
local BotConfig = {}

---------------------------------------------------------------------
-- Sneaking (the walk key: no footsteps). A bot sneaks near where enemies may be, as long as they don't know where it
-- is. They know once it has fought, shot, been hurt or been scanned: from that moment it moves at full speed.
---------------------------------------------------------------------
BotConfig.Sneak = {
	Near = 45, -- it sneaks within this far of where enemies were heard or seen, or come in; further off it runs
	RevealedFor = 5, -- after the last thing that gave it away, before it may sneak again
	Suspect = 8, -- it remembers for this long that it heard or saw someone
	MaxTime = 9, -- it gives up sneaking toward something after this long, and runs
	QuietAttack = 0.35, -- chance that attackers sneak onto the site together instead of running (until one is found out)
}

-- In a gunfight at range, the chance that a bot whose level has `crouchSpray` crouches and stays put for it, instead of
-- stepping from side to side.
BotConfig.CrouchFight = 0.25

-- Once it has won a gunfight and nobody else is in sight: goes quiet again, or goes after the next one.
BotConfig.AfterWin = {
	Sneak = 1, -- weight of going back to sneaking, from another angle
	Fight = 1, -- weight of running at the nearest enemy it knows of (with none, it always sneaks)
	LowHealth = 45, -- at this much health or less...
	LowHealthFight = 0.25, -- ...Fight is multiplied by this
	OutnumberedFight = 0.6, -- and by this when there are more enemies left than teammates
	FightReach = 90, -- how far off an enemy it goes after can be
	SneakTime = 8, -- how long it sneaks for, wherever it is going
}

---------------------------------------------------------------------
-- What attackers do once the bomb is planted. Each picks one, and picks again every Rethink.
---------------------------------------------------------------------
BotConfig.AfterPlant = {
	Bomb = 1, -- a spot that sees the bomb, looking round at the ways in too
	Flank = 1, -- watches their backs: the way the attackers came in themselves
	Path = 1.4, -- watches a way in from the other sites or the defenders' spawn
	Push = 0.7, -- goes out along one of those ways, to meet them before they get there
	Hide = 0.4, -- a corner of the site
}
BotConfig.AfterPlantAlone = { Bomb = 1, Flank = 0.2, Path = 0.8, Push = 0.3, Hide = 1 } -- the same for the last one alive
BotConfig.AfterPlantRules = {
	Rethink = NumberRange.new(10, 18), -- between picks
	Crowded = 1.5, -- the higher, the less they pick what a teammate is already doing
	NobodyOnBomb = 3, -- Bomb is multiplied by this while no other bot is watching it
	PushOut = NumberRange.new(38, 60), -- how far from the site a push goes
	PushHold = 5, -- how long it waits out there
	Glance = NumberRange.new(1.5, 3.5), -- between looking from one thing to the next, watching the bomb
}

---------------------------------------------------------------------
-- Abilities and gadgets: how much a bot likes each one in each situation, before how well it would work from where it
-- stands is counted in. What each does:
--   WaterWall, FlameWall, Smoke   cut off sight. Put where they stand between enemies and what is being hidden.
--                                 (a bot without a line to cut doesn't use one)
--   Flash                         blinds whoever looks at it
--   Scan                          shows enemies that move
--   Mud, Shock                    slow whoever is in them
--   Shroud, Fog                   Reaper's: a smoke called down on the map, and the low fog that shows who is in it
--   Crackers, Grenade, Breach     hurt, and drive people off a spot
--   FlameArmor                    takes one hit
--   Soothe                        the Stim Pistol: heals the teammate it shoots
-- Nothing is keeping it for later.
---------------------------------------------------------------------
BotConfig.Abilities = {
	-- attackers, at the way into the site: hide from the spots defenders watch it from
	Attack = { WaterWall = 1.5, FlameWall = 1.2, Smoke = 1.5, Shroud = 1.5, Flash = 1, Scan = 0.8, Crackers = 0.7, Grenade = 0.5, Breach = 0.5, FlameArmor = 0.6, Nothing = 0.2 },
	-- attackers, while the bomb is being planted: hide the planter
	Plant = { WaterWall = 2, FlameWall = 1.5, Smoke = 2, Shroud = 2, Fog = 0.8, Nothing = 0.3 },
	-- attackers, while someone is defusing: never anything that hides them
	StopDefuse = { Crackers = 2, Grenade = 2, Breach = 1.5, Flash = 0.7, Shock = 0.2 },
	-- defenders, with attackers coming in: hold them up
	Hold = { Mud = 1.5, Fog = 1.5, Shroud = 0.5, Crackers = 1.2, FlameWall = 1, WaterWall = 0.7, Shock = 0.7, Smoke = 0.5, Flash = 0.8, Grenade = 1, Breach = 0.6, Scan = 0.6, Nothing = 0.4 },
	-- defenders, on their way to the planted bomb
	Retake = { Flash = 1.3, Scan = 1.2, Smoke = 0.8, Shroud = 0.9, WaterWall = 0.8, FlameWall = 0.8, Grenade = 0.8, Crackers = 1, Breach = 0.6, FlameArmor = 0.8, Nothing = 0.3 },
	-- defenders, about to defuse: hide from where attackers watch the bomb
	Defuse = { WaterWall = 2, Smoke = 2, Shroud = 2, FlameWall = 1.5, Nothing = 0.2 },
	-- anyone, in a gunfight
	Fight = { FlameArmor = 1.5, Shock = 1, Grenade = 0.8, Flash = 0.7, Crackers = 0.6, Mud = 0.5, Breach = 0.5, Nothing = 1.5 },
	-- anyone, in a gunfight with LowHealth or less
	Losing = { Smoke = 2, FlameArmor = 2, Flash = 1.2, Shock = 0.5, Nothing = 0.5 },
	-- anyone, with hurt teammates close by
	Heal = { Soothe = 1 },
}
BotConfig.AbilityRules = {
	-- how often it thinks about each. It then acts with the chance `utility` of its level.
	Every = { Attack = 5, Plant = 4, StopDefuse = 1.5, Hold = 6, Retake = 5, Defuse = 8, Fight = 2.5, Losing = 1.5, Heal = 2 },
	MinCut = 0.3, -- the least share of the lines of sight a wall or smoke has to cut to be worth it
	Again = 0.15, -- hiding a place is multiplied by this when a teammate just did...
	AgainTime = 7, -- ...this recently
	LowHealth = 45, -- for Losing
	HealRange = 45, -- studs from which it shoots them with the Stim Pistol
	HurtTeammate = 0.7, -- a teammate with less than this share of their health is worth healing
}

-- Things with a moment of their own, each done at most once a round: the chance, multiplied by the level's `utility`.
BotConfig.Chances = {
	DroneAhead = 0.8, -- attackers look ahead with a drone before going in
	RiftAttack = 0.7, -- through a rift straight onto the site
	RiftRetake = 0.7, -- and to the planted bomb
	Dropcam = 0.9, -- defenders put a camera on the way in (the Scout always does)
	DroneOut = 0.8, -- and send a drone out along it (the Scout always does)
	C4Choke = 1, -- C4 on the way in
	C4Bomb = 1, -- attackers, by the planted bomb, for whoever comes to defuse
}

---------------------------------------------------------------------
-- How good they are: 1 easy, 2 normal, 3 hard (FLAGS.AI_DIFFICULTY)
---------------------------------------------------------------------
BotConfig.Levels = {
	{ -- easy
		reaction = 0.65, -- from seeing someone to the first shot
		aimError = 4, -- the cone every shot is off by, at most
		spray = 1.5, -- how far off a long burst goes, compared with normal
		burst = 3, -- shots in a burst at range, before a pause
		headChance = 0.12, -- of going for the head in a fight
		aimTime = 0.38, -- seconds its aim takes to settle onto someone; more is smoother and slower
		turnSpeed = 170, -- degrees a second it turns onto them, at most
		tracking = 0.5, -- how well its aim keeps up with someone moving (1 = doesn't trail behind)
		fireCone = 10, -- shoots once turned this close to them
		trackLag = 0.25, -- aims where a moving target was this long ago
		vision = 150, -- studs
		fov = 55, -- half the cone it notices people in
		memory = 1.5, -- how long it keeps aiming where someone was last seen
		counterStrafe = false, -- stops to shoot
		strafe = false, -- steps side to side between bursts
		crouchSpray = false,
		ratChance = 0.05,
		lastRat = 0.3, -- the last one alive hides
		lurkChance = 0.1,
		flankChance = 0.15, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.3, -- how readily it uses abilities and gadgets
		rotateDelay = 7, -- before rotating to the site where attackers were seen
		executeDelay = NumberRange.new(14, 28), -- attackers wait this long at the staging point, at most
		reposition = false, -- moves to another angle after a long quiet hold
		crouchHold = false,
	},
	{ -- normal
		reaction = 0.38,
		aimError = 2,
		spray = 1,
		burst = 4,
		headChance = 0.3,
		aimTime = 0.26,
		turnSpeed = 260,
		tracking = 0.75,
		fireCone = 7,
		trackLag = 0.12,
		vision = 210,
		fov = 65,
		memory = 2.5,
		counterStrafe = true,
		strafe = false,
		crouchSpray = false,
		ratChance = 0.12,
		lastRat = 0.5,
		lurkChance = 0.3,
		flankChance = 0.35, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.65,
		rotateDelay = 4,
		executeDelay = NumberRange.new(10, 22),
		reposition = true,
		crouchHold = false,
	},
	{ -- hard
		reaction = 0.2,
		aimError = 0.9,
		spray = 0.6,
		burst = 5,
		headChance = 0.55,
		aimTime = 0.17,
		turnSpeed = 420,
		tracking = 0.95,
		fireCone = 5,
		trackLag = 0.04,
		vision = 280,
		fov = 75,
		memory = 3.5,
		counterStrafe = true,
		strafe = true,
		crouchSpray = true,
		ratChance = 0.2,
		lastRat = 0.75,
		lurkChance = 0.45,
		flankChance = 0.5, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.9,
		rotateDelay = 2,
		executeDelay = NumberRange.new(6, 18),
		reposition = true,
		crouchHold = true,
	},
}

return BotConfig
