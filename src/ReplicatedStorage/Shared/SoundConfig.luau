-- Every sound the game makes, by what it is for. Audio.play(name, ...) looks it up here; nothing else decides how a
-- sound behaves. Each entry may have:
--   Sound      the recording, in ReplicatedStorage.Assets.Sounds ("Cover/WoodHit" goes into folders); without one it is
--              the entry's own name, or what the caller says (a gun's shot, a footstep)
--   Asset      instead: the id of a recording in Roblox's audio library, for one that isn't in Assets.Sounds
--   Group      which slider in Settings turns it down: "Music", "SFX", "Ambient" or "UI"
--   Pitch      { lowest, highest }: each time, it sounds somewhere between these, times its own speed. Without it the
--              sound is the same every time, for what has to be recognised (the bomb, the timers) and for loops
--   Volume     times the recording's own
--   Near, Far  studs: full volume up to Near from the listener, then fading to nothing at Far
--   Rolloff    how it fades between them (Enum.DistanceAttenuationMode)
--   Acoustics  false for what walls and rooms leave alone: signals meant for the player, not things in the world
--   Skip       seconds left out at the start of the recording
return {
	Default = { Group = "SFX", Near = 10, Far = 140, Volume = 1, Rolloff = "InverseTapered", Acoustics = true, Skip = 0 },

	-- Guns
	Gunshot = { Near = 15, Far = 200 }, -- others' shots; Far is times the gun's Loudness, and Pitch is its FirePitch
	Reload = { Near = 8, Far = 90, Pitch = { 0.97, 1.03 } }, -- and drawing it, loading a shell, working the bolt
	Headshot = { Near = 50, Far = 1000, Pitch = { 0.9, 1.1 }, Rolloff = "Linear", Acoustics = false }, -- tells the shooter
	GunDrop = { Sound = "GrenadeBounce", Near = 10, Far = 70, Pitch = { 0.9, 1.1 } },
	NoAmmo = { Pitch = { 0.97, 1.03 } },
	Whizz = { Sound = "BulletWhizz", Near = 6, Far = 40, Pitch = { 0.85, 1.15 }, Volume = 4, Skip = 0.15 }, -- a bullet passing by
	Casing = { Near = 8, Far = 70, Pitch = { 0.85, 1.15 } },
	CoverShot = { Near = 20, Far = 130, Pitch = { 0.8, 1.2 } }, -- a bullet hitting cover
	KnifeSwing = { Sound = "GrenadeThrow", Near = 8, Far = 35, Pitch = { 0.92, 1.08 }, Volume = 0.7 },
	KnifeDraw = { Sound = "Equip Secondary", Near = 6, Far = 30, Pitch = { 1.25, 1.35 }, Volume = 0.6 },
	-- looking it over (Shared/InspectPose), only for whoever is; the last two: Pro Sound Effects
	KnifeSpin = { Sound = "GrenadeThrow", Pitch = { 1.45, 1.6 }, Volume = 0.45 }, -- each time it goes round
	KnifeFlick = { Asset = "rbxassetid://9113451892", Pitch = { 1.1, 1.2 }, Volume = 1.6, Skip = 0.04 }, -- sent off: a thin ring
	KnifeCatch = { Asset = "rbxassetid://9116672300", Pitch = { 1.35, 1.45 }, Volume = 0.5, Skip = 0.03 }, -- into the hand
	KnifeWall = { Near = 8, Far = 60, Pitch = { 1.15, 1.35 }, Volume = 0.8 }, -- it cuts into a wall; the recording goes by the wall

	-- People
	Footstep = { Near = 8, Far = 70, Pitch = { 0.85, 1.15 } }, -- jumps and landings too
	Flesh = { Near = 8, Far = 70, Pitch = { 0.9, 1.1 } }, -- a bullet hitting someone
	Pain = { Pitch = { 0.88, 1.12 } }, -- we were hit
	Death = { Sound = "DeathScream", Near = 12, Far = 110, Pitch = { 0.9, 1.1 } },
	Exploded = { Sound = "GoreExplode", Near = 12, Far = 110, Pitch = { 0.9, 1.1 } },
	EarRinging = { Volume = 3, Skip = 3 }, -- it takes about this long to build up

	-- The bomb
	BombPlanted = { Near = 1000, Far = 2000, Acoustics = false }, -- the whole map hears it
	BombPlanting = { Sound = "BombTick", Near = 8, Far = 60 }, -- someone starting to plant it: only heard close by
	BombDefuse = { Near = 60, Far = 300, Volume = 2 }, -- carries further and louder than the tick
	BombTick = { Near = 15, Far = 140 },
	BombSet = { Sound = "CoverHit", Near = 15, Far = 120, Pitch = { 0.6, 0.65 }, Volume = 1.2 }, -- its stakes going into the floor
	BombDefused = { Sound = "TeslaEnd", Near = 60, Far = 600, Volume = 1.5 }, -- it shorts out
	BombTaken = { Sound = "Equip Secondary", Pitch = { 0.85, 0.9 } }, -- we picked it up
	BombDropped = { Sound = "GrenadeBounce", Near = 10, Far = 90, Pitch = { 0.6, 0.7 }, Volume = 1.3 },
	BombKey = { Sound = "Interface/minimal-pop-click-ui", Pitch = { 1.1, 1.3 }, Volume = 0.6 }, -- typing its code, planting it
	DefuseKey = { Sound = "UITick", Pitch = { 0.9, 1.1 }, Volume = 0.6 }, -- the kit's, taking it apart
	BombExplosion = { Sound = "GrenadeExplosion", Near = 30, Far = 1000, Pitch = { 0.92, 1.08 } },

	-- Grenades and cover
	GrenadeExplosion = { Near = 30, Far = 220, Pitch = { 0.92, 1.08 } },
	GrenadeBounce = { Near = 10, Far = 80, Pitch = { 0.9, 1.1 } },
	SmokePop = { Sound = "FireWhoosh", Near = 15, Far = 120, Pitch = { 0.9, 1.1 } },
	SmokeHiss = { Group = "Ambient", Near = 15, Far = 120, Pitch = { 0.95, 1.05 } },
	CoverHit = { Sound = "RockHit", Near = 10, Far = 80, Pitch = { 0.85, 1.15 } }, -- a falling chunk landing
	CoverBreak = { Sound = "RockBreak", Near = 30, Far = 180, Pitch = { 0.85, 1.15 } },

	-- Abilities. A one-off names its own recording, volume and reach (Shared/AbilityFx); the loops are listed.
	Ability = { Near = 8, Far = 140, Pitch = { 0.96, 1.04 } },
	FireBurn = { Group = "Ambient", Near = 6, Far = 80 },
	WaterFlow = { Group = "Ambient", Near = 6, Far = 80 },
	DroneHum = { Near = 6, Far = 80 },
	TeslaLoop = { Near = 6, Far = 80 }, -- the Shock's buzz: a warning, so not Ambient
	CrackerFizz = { Near = 6, Far = 80 },
	GrappleFire = { Near = 8, Far = 90, Pitch = { 0.97, 1.03 } },
	GrappleHit = { Sound = "CoverHit", Near = 10, Far = 130, Pitch = { 0.75, 0.85 }, Volume = 1.3 },
	GrappleLoop = { Near = 8, Far = 90 }, -- while it pulls
	GrappleOff = { Sound = "NoAmmo", Near = 6, Far = 60, Pitch = { 0.8, 0.9 } },
	-- the Airstrike: heard all over the map
	AirstrikeStart = { Acoustics = false }, -- as it is called in: everyone hears it, from nowhere in particular (it doesn't give the spot away)
	JetApproach = { Sound = "FireBurn", Near = 120, Far = 800, Pitch = { 0.55, 0.55 }, Volume = 1.5 }, -- its engine, over and over, as it comes in
	JetFlyby = { Near = 90, Far = 900, Volume = 2 },
	AirstrikeBlast = { Sound = "Explosion", Near = 60, Far = 800, Pitch = { 0.8, 0.9 }, Volume = 1.6 },
	JetHit = { Sound = "Explostion 2", Near = 60, Far = 600, Pitch = { 1, 1.1 } },
	JetCrash = { Sound = "Explosion", Near = 90, Far = 1200, Pitch = { 0.65, 0.75 }, Volume = 1.6 },

	-- The team barriers
	BarrierHum = { Sound = "TeslaLoop", Group = "Ambient", Near = 6, Far = 45, Volume = 0.25 }, -- only heard close up
	BarrierEnd = { Sound = "TeslaEnd", Near = 10, Far = 90, Volume = 0.5 }, -- when they go

	-- For the player, from nowhere in particular
	Suspense = { Group = "Music" }, -- a round starts
	RoundWon = { Asset = "rbxassetid://1837945707", Group = "Music" }, -- Strategic Victory Stinger (these four: APM Music)
	RoundLost = { Asset = "rbxassetid://115055593775910", Group = "Music" }, -- Downfall
	MatchWon = { Asset = "rbxassetid://9042702890", Group = "Music", Volume = 1.2 }, -- Victory Slam
	MatchLost = { Asset = "rbxassetid://1837950427", Group = "Music", Volume = 1.2 }, -- Imminent Turmoil
	MultiKill = { Sound = "Machine notification/ ping", Volume = 0.9 }, -- two kills in a round, or more
	MultiKillBoom = { Sound = "Explosion", Pitch = { 0.5, 0.5 }, Volume = 0.6 },
	MenuMusic = { Group = "Music" },
	Ping = { Sound = "Machine notification/ ping", Group = "UI", Near = 2000, Far = 4000, Acoustics = false },
	CameraNoise = { Sound = "VHSNoise", Group = "Ambient" }, -- the hiss of a camera view
	Aiming = { Group = "UI", Pitch = { 0.97, 1.03 } }, -- placing an ability
	Button = { Group = "UI", Pitch = { 0.97, 1.03 } },
	Glitch = { Group = "UI", Pitch = { 0.95, 1.05 } },
	UITick = { Group = "UI" },
	FinalTicksUI = { Group = "UI" },
	MatchFound = { Group = "UI" },
	IntroTick = { Sound = "Interface/UI - Hover 1", Group = "UI", Pitch = { 0.85, 1.2 }, Volume = 0.6 },
	Crate = { Group = "UI" },
}
