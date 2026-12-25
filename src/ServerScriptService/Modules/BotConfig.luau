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

-- Mid: the middle of the map, on maps that have one (BotSpots finds it: the part called "Mid" in the map's Callouts folder).
BotConfig.Mid = {
	-- attackers, each round. What is left over is the usual: straight to the site
	AttackAll = 0.2, -- chance that they all go through mid, and from there onto the site
	AttackSome = 0.4, -- chance that only a few do, while the rest come in the usual way
	Few = 2, -- how many a few is, at most (never the one with the bomb)
	Reached = 12, -- studs from the middle of it that counts as having been through
	TimeLeft = 40, -- with less than this left in the round they go straight to the site
	-- defenders, each round, as long as that leaves one of them for every site
	Defend = 0.75, -- chance that one of them holds mid
	DefendSecond = 0.25, -- and then, that another does too
}

-- Defenders going to help at another site, when there is a gunfight there. They know of one from what they hear and from what
-- the team tells them: teammates shooting at someone, enemy shots any of them can hear, and people dying. All of that adds up
-- as heat, which cools down again, so a stray shot or a short burst moves nobody.
BotConfig.Rotate = {
	Near = 60, -- studs from a site (or 30 from the way in) that shots count as being there
	Shooter = 1, -- heat from someone shooting...
	ShooterEvery = 0.5, -- ...counted this often for each of them, however fast their gun is
	Death = 5, -- heat from a defender dying there
	Kill = 2.5, -- and from an attacker dying there
	Cools = 1, -- heat lost each second
	Most = 12, -- it never gets hotter than this
	Fight = 5, -- from this much on, it is a gunfight
	-- by job: Delay is times the level's rotateDelay before it sets off, Chance is of going at all, decided once for each fight.
	-- FightOnly: not for attackers merely seen or heard there, as the others do
	Jobs = {
		Rotator = { Delay = 0.4, Chance = 1 },
		Mid = { Delay = 0.5, Chance = 0.9 },
		Scout = { Delay = 1, Chance = 0.8 },
		Anchor = { Delay = 1.6, Chance = 0.7, FightOnly = true },
	},
	Vary = NumberRange.new(0.8, 1.4), -- and times something from this, so they don't all turn at once
	Same = 8, -- seconds without a sign of anyone there before the next one counts as a new fight
	Stay = 1, -- how many stay behind on a site, whatever happens elsewhere...
	AllIn = 0.6, -- ...unless at least this share of the attackers still alive has been seen or heard where the fight is
	Back = 12, -- seconds without a sign of anyone before they go back, if fewer are left where they came from
}

-- Ziplines. A bot rides one whenever that is quicker than walking. Getting to it is often a long way round though, so for
-- each place it sets off to it may also fancy one that takes longer: up to so many times as long as walking there. Never with
-- the bomb, once that is planted, or in a fight.
BotConfig.Ziplines = {
	Quicker = 0.9, -- of the time walking takes: what counts as quicker
	Sneaky = { Chance = 0.7, Longer = 3 }, -- lurking at the other site, or flanking: they come from where nobody looks
	Others = { Chance = 0.3, Longer = 1.7 },
	Again = 40, -- seconds after a ride before it fancies another
}

-- In a gunfight at range, the chance that a bot whose level has `crouchSpray` crouches and stays put for it, instead of
-- stepping from side to side.
BotConfig.CrouchFight = 0.25

-- Someone it was fighting goes behind a corner: it doesn't forget them. It stays on that corner for the level's `watch`, then
-- may go and look, and until `remember` is over it keeps glancing back there while it gets on with its job.
BotConfig.Remember = {
	Expected = 0.55, -- its reaction is this many times as long when they come out where it is looking
	ExpectedWithin = 20, -- degrees from where it is looking that counts as that
	Back = NumberRange.new(2, 3.5), -- how long each look back at the corner is...
	Away = NumberRange.new(0.7, 1.3), -- ...and each look at what it is doing in between
	Reached = 8, -- studs from the corner: it has been there, and they are gone
	Hurry = 30, -- with less than this left in the round, attackers don't stand and watch
}

-- Hearing enemies run, jump down and land: the same steps players hear (FootstepConfig), so walking and crouching are
-- silent. How far and how well is in the levels (hearSteps, stepBlur).
BotConfig.Footsteps = {
	Walls = 0.65, -- it hears them this many times as far through something solid
	Running = 0.75, -- and this many times while it is running itself
	Landing = 1.3, -- a landing is heard this many times as far as a step
	Every = 0.8, -- seconds between it placing the same enemy anew by their steps
	LookEvery = 6, -- and between deciding whether to go and see
	Curiosity = 0.35, -- how likely that is, next to a shot
}

-- Staying alive in a gunfight. How often they do each is in the levels (swapSidearm, coverReload, backOff).
BotConfig.Survive = {
	SwapWithin = 45, -- studs: with an empty gun and an enemy this close, the sidearm is quicker than reloading
	Reach = { 5, 9, 13, 17 }, -- how far off it looks for something to get behind
	LowHealth = 45, -- hurt with this much health or less, it may back off
	BackOffFrom = 14, -- but not with the enemy closer than this: turning to run would only get it killed
	BackOffEvery = 10, -- seconds before it may again
	Wait = NumberRange.new(2, 4), -- behind it, before it comes out or goes somewhere else
	TopUp = 0.7, -- behind it, it reloads with less than this share of its magazine left
}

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
-- Playing together. How often they do each is in the levels (teamRetake, trade, callOff).
---------------------------------------------------------------------
-- Defenders, once the bomb is planted: they gather outside the site and go in together. One defuses, the rest cover.
BotConfig.Retake = {
	Gather = { 45, 55, 65, 38 }, -- studs from the bomb to gather at: the first of these the bomb can't be seen from
	Close = 13, -- within this far of there counts as gathered
	Wait = 16, -- they wait for each other this long at most (less when the bomb is about to run out)
	ClearTime = 6, -- kept for fighting on the site, on top of getting there and defusing
	Lead = 1.5, -- the ones covering go in this long before the one who defuses
	Joined = 25, -- a person on their team this close to the bomb: they go in at once
	Glance = NumberRange.new(1.2, 2.5), -- between looking from one way in to the next, covering
}

-- A teammate is killed close by: the nearest ones go for whoever did it.
BotConfig.Trade = {
	Reach = 45, -- studs from the teammate who died
	KillerReach = 80, -- and from who killed them
	Most = 2, -- how many go
	Blur = 5, -- how far off they may be about where the killer is
	Delay = NumberRange.new(0.8, 1.6), -- times the level's `reaction`, before they go
	Time = 5, -- before they give up
}

-- Attackers going in who lose people for nothing pull out, and try another way in. Once a round.
BotConfig.CallOff = {
	Behind = 2, -- this many more of them dead than defenders, since they went in
	Least = 2, -- attackers left, at least
	TimeLeft = 40, -- seconds left in the round, at least
	Near = 80, -- studs from the site that a death counts as part of it (they start going in from about 55)
	OtherSite = 0.65, -- chance of going to another site, instead of another way into the same one
	Regroup = 18, -- seconds to gather again, at most
	PlantBy = 22, -- they go in with at least this much of the round left, gathered or not
	Close = 16, -- within this far of the new staging point counts as gathered
}

---------------------------------------------------------------------
-- Abilities and gadgets: how much a bot likes each one in each situation, before how well it would work from where it
-- stands is counted in. What each does:
--   WaterWall, FlameWall, Smoke   cut off sight. Put where they stand between enemies and what is being hidden.
--                                 (a bot without a line to cut doesn't use one)
--   Flash                         blinds whoever looks at it
--   Scan                          shows enemies that move
--   Mud, Shock                    slow whoever is in them
--   Eye, Coffin                   Ghost's eye, which shows whoever it sees; Graverobber's wall, that comes up in front of it
--   Shroud, Fog                   Reaper's: a smoke called down on the map, and the low fog that shows who is in it
--   Crackers, Grenade, Breach     hurt, and drive people off a spot
--   FlameArmor                    takes one hit
--   Soothe                        the Stim Pistol: heals the teammate it shoots
-- Nothing is keeping it for later.
---------------------------------------------------------------------
BotConfig.Abilities = {
	-- attackers, at the way into the site: hide from the spots defenders watch it from
	Attack = { WaterWall = 1.5, FlameWall = 1.2, Smoke = 1.5, Shroud = 1.5, Flash = 1, Scan = 0.8, Eye = 1.1, Crackers = 0.7, Grenade = 0.5, Breach = 0.5, FlameArmor = 0.6, Nothing = 0.2 },
	-- attackers, while the bomb is being planted: hide the planter
	Plant = { WaterWall = 2, FlameWall = 1.5, Smoke = 2, Shroud = 2, Fog = 0.8, Coffin = 1.5, Nothing = 0.3 },
	-- attackers, while someone is defusing: never anything that hides them
	StopDefuse = { Crackers = 2, Grenade = 2, Breach = 1.5, Flash = 0.7, Shock = 0.2 },
	-- defenders, with attackers coming in: hold them up
	Hold = { Mud = 1.5, Fog = 1.5, Coffin = 0.9, Eye = 0.8, Shroud = 0.5, Crackers = 1.2, FlameWall = 1, WaterWall = 0.7, Shock = 0.7, Smoke = 0.5, Flash = 0.8, Grenade = 1, Breach = 0.6, Scan = 0.6, Nothing = 0.4 },
	-- defenders, on their way to the planted bomb
	Retake = { Flash = 1.3, Scan = 1.2, Eye = 1.3, Smoke = 0.8, Shroud = 0.9, WaterWall = 0.8, FlameWall = 0.8, Grenade = 0.8, Crackers = 1, Breach = 0.6, FlameArmor = 0.8, Nothing = 0.3 },
	-- defenders, about to defuse: hide from where attackers watch the bomb
	Defuse = { WaterWall = 2, Smoke = 2, Shroud = 2, Coffin = 1.7, FlameWall = 1.5, Nothing = 0.2 },
	-- anyone, in a gunfight
	Fight = { FlameArmor = 1.5, Shock = 1, Grenade = 0.8, Flash = 0.7, Crackers = 0.6, Mud = 0.5, Breach = 0.5, Nothing = 1.5 },
	-- anyone, in a gunfight with LowHealth or less
	Losing = { Coffin = 1.5, Smoke = 2, FlameArmor = 2, Flash = 1.2, Shock = 0.5, Nothing = 0.5 },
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
-- Play styles. Each bot has one for as long as it is in the game, and a team's are all different while there are enough.
-- They change how a bot likes to play, not how good it is (the levels below), nor what its team does together. Every
-- number is how many times as much as normal; anything left out is normal.
--   Level:     its level's own numbers (the ones below)
--   Curiosity: how often it goes to see what a noise was
--   Fight:     how much it likes going after the next one when it has won a gunfight (AfterWin)
--   Crouch:    how often it crouches and stays put in a gunfight (CrouchFight)
--   Plant:     what it likes doing once the bomb is planted (AfterPlant)
--   Gadgets:   how quickly it thinks of using an ability again, and how seldom it keeps one for later (AbilityRules.Every, Nothing)
--   Range:     defending, places far from where they come in (1) or close to it (-1); 0 is no preference
---------------------------------------------------------------------
BotConfig.Styles = {
	Rusher = { -- wants the next fight: goes looking, and doesn't back off
		Level = { watch = 0.5, checkCorner = 1.8, backOff = 0.3, coverReload = 0.5, ratChance = 0.2, lastRat = 0.4, utility = 0.8 },
		Curiosity = 1.5,
		Fight = 3,
		Crouch = 0.4,
		Plant = { Push = 2.2, Hide = 0.2, Bomb = 0.8 },
		Gadgets = 0.8,
		Range = -1,
	},
	Anchor = { -- stays where it is, and lets them come
		Level = { watch = 1.6, remember = 1.3, checkCorner = 0.3, flankChance = 0.3, backOff = 1.3, coverReload = 1.3 },
		Curiosity = 0.45,
		Fight = 0.3,
		Crouch = 1.8,
		Plant = { Bomb = 1.6, Push = 0.3, Flank = 0.7 },
		Gadgets = 1,
		Range = 0,
	},
	Sneak = { -- goes round, hides, and waits for backs
		Level = { flankChance = 1.8, ratChance = 1.8, lastRat = 1.3, remember = 1.3, backOff = 1.3, utility = 0.8 },
		Curiosity = 0.8,
		Fight = 0.6,
		Crouch = 1,
		Plant = { Flank = 2.2, Hide = 2, Push = 0.8 },
		Gadgets = 0.8,
		Range = -0.6,
	},
	Marksman = { -- keeps its distance, in short careful bursts
		Level = { burst = 0.7, watch = 1.4, checkCorner = 0.5, flankChance = 0.6, backOff = 1.3 },
		Curiosity = 0.6,
		Fight = 0.5,
		Crouch = 1.6,
		Plant = { Path = 1.8, Push = 0.5 },
		Gadgets = 0.8,
		Range = 1,
	},
	Gadgeteer = { -- reaches for an ability first
		Level = { utility = 1.5, coverReload = 1.2 },
		Curiosity = 0.8,
		Fight = 0.8,
		Crouch = 1,
		Plant = { Bomb = 1.3 },
		Gadgets = 2,
		Range = 0,
	},
	Allrounder = { -- no habits
		Level = {},
		Curiosity = 1,
		Fight = 1,
		Crouch = 1,
		Plant = {},
		Gadgets = 1,
		Range = 0,
	},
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
		memory = 1.5, -- how long losing sight of someone stops it in its tracks, even in a hurry (half of this)
		watch = 2.5, -- how long it stands and watches the corner someone went behind
		remember = 6, -- how long it keeps looking back there
		checkCorner = 0.15, -- chance of going to look, once it has watched long enough
		counterStrafe = false, -- stops to shoot
		strafe = false, -- steps side to side between bursts
		crouchSpray = false,
		ratChance = 0.05,
		lastRat = 0.3, -- the last one alive hides
		lurkChance = 0.1,
		flankChance = 0.15, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.3, -- how readily it uses abilities and gadgets
		hearSteps = 32, -- studs it hears someone run from
		stepBlur = 0.3, -- how far off it places them, as a share of how far away they are
		swapSidearm = 0.3, -- chance of drawing its sidearm when its gun runs empty in someone's face
		coverReload = 0.3, -- of getting behind something to reload in a fight
		backOff = 0.15, -- of getting behind something when badly hurt
		teamRetake = 0.25, -- chance, each time the bomb is planted, that the defenders wait for each other
		trade = 0.3, -- of going for whoever just killed a teammate close by
		callOff = 0.2, -- that attackers pull out of an attack that is going badly
		rotateDelay = 7, -- before rotating to where the attackers are (times what is in Rotate.Jobs)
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
		watch = 5, -- how long it stands and watches the corner someone went behind
		remember = 12, -- how long it keeps looking back there
		checkCorner = 0.3, -- chance of going to look, once it has watched long enough
		counterStrafe = true,
		strafe = false,
		crouchSpray = false,
		ratChance = 0.12,
		lastRat = 0.5,
		lurkChance = 0.3,
		flankChance = 0.35, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.65,
		hearSteps = 46, -- studs it hears someone run from
		stepBlur = 0.2, -- how far off it places them, as a share of how far away they are
		swapSidearm = 0.7, -- chance of drawing its sidearm when its gun runs empty in someone's face
		coverReload = 0.65, -- of getting behind something to reload in a fight
		backOff = 0.45, -- of getting behind something when badly hurt
		teamRetake = 0.7, -- chance, each time the bomb is planted, that the defenders wait for each other
		trade = 0.65, -- of going for whoever just killed a teammate close by
		callOff = 0.6, -- that attackers pull out of an attack that is going badly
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
		watch = 8, -- how long it stands and watches the corner someone went behind
		remember = 20, -- how long it keeps looking back there
		checkCorner = 0.45, -- chance of going to look, once it has watched long enough
		counterStrafe = true,
		strafe = true,
		crouchSpray = true,
		ratChance = 0.2,
		lastRat = 0.75,
		lurkChance = 0.45,
		flankChance = 0.5, -- a defender goes round behind the attackers, if enough others stay
		utility = 0.9,
		hearSteps = 60, -- studs it hears someone run from
		stepBlur = 0.12, -- how far off it places them, as a share of how far away they are
		swapSidearm = 0.95, -- chance of drawing its sidearm when its gun runs empty in someone's face
		coverReload = 0.9, -- of getting behind something to reload in a fight
		backOff = 0.7, -- of getting behind something when badly hurt
		teamRetake = 0.95, -- chance, each time the bomb is planted, that the defenders wait for each other
		trade = 0.9, -- of going for whoever just killed a teammate close by
		callOff = 0.85, -- that attackers pull out of an attack that is going badly
		rotateDelay = 2,
		executeDelay = NumberRange.new(6, 18),
		reposition = true,
		crouchHold = true,
	},
}

return BotConfig
