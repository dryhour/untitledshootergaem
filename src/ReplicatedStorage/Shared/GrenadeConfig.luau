-- Tuning for the grenade. Times in seconds, distances in studs.
return {
	PerLife = 1, -- grenades you spawn with
	SmokesPerLife = 1, -- and smoke grenades

	-- Throwing
	-- Fast, and falling at much less than the world's gravity, as in Counter-Strike and like the Shock: a long, flat
	-- arc. Aimed level it comes down about 37 studs away, aimed 20 degrees up about 86, before it bounces.
	Gravity = 80, -- studs a second a second
	ThrowSpeed = 90,
	ThrowLift = 4, -- extra upward speed
	LobSpeed = 17, -- a lob (right click) is an underhand toss: shorter (about 17 studs), and up in a high arc
	LobLift = 30, -- extra upward speed, so it arcs
	FlashFuse = 2, -- the same for a flashbang
	Fuse = 2.5, -- from pulling the pin (pressing the button) to the bang, thrown by then or not

	-- Bouncing
	Bounce = 0.35, -- how much of the speed into a surface comes back out
	Friction = 0.45, -- how much of the speed along the ground is kept per bounce
	RestSpeed = 6, -- a ground bounce weaker than this stops it dead
	BouncePitch = 0.1, -- GrenadeBounce sounds up to this much higher or lower

	-- Smoke: goes off once it comes to rest, or after SmokeFuse in the air
	SmokeFuse = 4,
	SmokeRadius = 13,
	SmokeRise = 4, -- how far above the grenade the middle of the cloud is
	SmokeGrowTime = 0.6,
	SmokeTime = 15, -- from going off until it has cleared
	SmokeFadeTime = 1.5, -- the last part of that, spent clearing
	SmokeBlowAway = 0.5, -- a blast near enough to the cloud blows it away, over this long
	SmokeBlowRadius = 9, -- how near, from the edge of the cloud

	-- The smoke of an explosion: outlines don't show through it while it is thick
	BlastSmokeRadius = 8,
	BlastSmokeTime = 7, -- seconds until it thins out

	-- Hurting people: full damage within FullRadius, none past DamageRadius, and walls and cover block it
	Damage = 120,
	FullRadius = 9,
	DamageRadius = 32,
	Knock = 35, -- how hard a killed body is thrown
	MinLimbsLost = 1, -- a grenade kill blows off between this many arms and legs
	MaxLimbsLost = 3, -- and this many (up to 4)
	LimbSpeed = 40, -- how hard they fly

	-- Breaking cover (the parts in Workspace.Map.Cover)
	BreakRadius = 10, -- how much of a block is blown out
	ShotBreakRadius = 4.5, -- the same, when it is shot out instead
	BreakLead = 0.12, -- how long before the flash and bang the cover bursts
	PieceSize = 3.5, -- rough width of the pieces; bigger means fewer of them
	PieceSpeed = 40,
	MaxPieces = 25, -- chunks thrown per blast at most; the smallest beyond that just vanish
	PieceLifetime = 4,
	PieceDistance = 250, -- further from a blast than this you see the hole but no chunks
	ShrinkTime = 1, -- the last part of that, spent shrinking away

	-- Breaking cover by shooting it: each bullet takes its (body) damage off the block, and when CoverHealth is
	-- gone the cover round that spot bursts like a grenade's. Wood and glass can't be shot out, only blown up.
	CoverHealth = 400,
	UnshootableMaterials = { Enum.Material.Wood, Enum.Material.WoodPlanks, Enum.Material.Glass },

	-- Sounds of the cover breaking: RockBreak with the blast, RockHit as chunks land
	HitSounds = 8, -- at most this many landings are heard per blast
	RockPitch = 0.15, -- each one sounds up to this much higher or lower (0.15 = 15%)

	-- Ears ringing, for anyone this close: they hear nothing else for RingTime
	RingRadius = 18,
	RingDelay = 0.15, -- how much of the bang is heard first
	RingTime = 2,
	RingRecovery = 1, -- then hearing fades back in over this long

	-- Blurry vision, for the same people
	BlurSize = 30, -- right next to the blast; half that at the edge of RingRadius
	BlurTime = 3, -- clearing slowly at first, then quickly

	-- Camera shake, on the screens of everyone near
	ShakeRadius = 80,
	ShakeAngle = 4, -- degrees, right next to the blast
	ShakeTime = 0.8,
}
