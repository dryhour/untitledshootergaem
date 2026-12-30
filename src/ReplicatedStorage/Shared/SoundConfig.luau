-- Every sound the game makes, by what it is for. Audio.play(name, ...) looks it up here; nothing else decides how a
-- sound behaves. Each entry may have:
--   Sound      the recording, in ReplicatedStorage.Assets.Sounds ("Cover/WoodHit" goes into folders); without one it is
--              the entry's own name, or what the caller says (a gun's shot, a footstep). The name of a folder is any of
--              the Sounds in it, and "Shoot" is Shoot, Shoot2, Shoot3...: a different one each time
--   Asset      instead: the id of a recording in Roblox's audio library, for one that isn't in Assets.Sounds
--   Group      which slider in Settings turns it down: "Music", "SFX", "Ambient" or "UI"
--   Pitch      { lowest, highest }: each time, it sounds somewhere between these, times its own speed. Without it the
--              sound is the same every time, for what has to be recognised (the bomb, the timers) and for loops
--   Volume     times the recording's own
--   Near, Far  studs: full volume up to Near from the listener, then fading to nothing at Far
--   Rolloff    how it fades between them (Enum.DistanceAttenuationMode)
--   Acoustics  false for what walls and rooms leave alone: signals meant for the player, not things in the world
--   Skip       seconds left out at the start of the recording
--   SkipIn     the same for some of its takes only, by name
--   VolumeIn   times the volume of some of its takes only, by name
return {
	Default = { Group = "SFX", Near = 10, Far = 140, Volume = 1, Rolloff = "InverseTapered", Acoustics = true, Skip = 0 },

	-- Guns
	Gunshot = { Near = 15, Far = 200 }, -- others' shots; Far is times the gun's Loudness, and Pitch is its FirePitch
	Reload = { Near = 8, Far = 90, Pitch = { 0.97, 1.03 } }, -- and drawing it, loading a shell, working the bolt
	Headshot = { Near = 50, Far = 1000, Pitch = { 0.9, 1.1 }, Rolloff = "Linear", Acoustics = false }, -- tells the shooter
	GunDrop = { Sound = "GrenadeBounce", Near = 10, Far = 70, Pitch = { 0.9, 1.1 } },
	NoAmmo = { Pitch = { 0.97, 1.03 } },
	Whizz = { -- a bullet passing by (Audio.flyBy)
		Sound = "BulletWhizz",
		Near = 5,
		Far = 40,
		Pitch = { 0.9, 1.1 },
		Volume = 1.5,
		Acoustics = false, -- it is right by your ear
		SkipIn = { ["Bullet Miss 2"] = 0.16 }, -- silent until then
		VolumeIn = { ["Bullet Miss 2"] = 2.5, ["SCP:CB Bullet Miss"] = 4 }, -- far quieter recordings than the rest
	},
	BulletHit = { Near = 8, Far = 90, Pitch = { 0.9, 1.1 }, Volume = 0.8 }, -- a bullet hitting a wall or floor; the recording goes by which
	Casing = { Near = 8, Far = 70, Pitch = { 0.85, 1.15 } },
	CoverShot = { Near = 20, Far = 130, Pitch = { 0.8, 1.2 } }, -- a bullet hitting cover
	KnifeSwing = { Asset = "rbxassetid://9120704978", Near = 8, Far = 35, Pitch = { 0.95, 1.1 }, Volume = 2.3 }, -- it slices through the air
	KnifeEdge = { Asset = "rbxassetid://9113454836", Near = 8, Far = 35, Pitch = { 1, 1.15 }, Volume = 1.4 }, -- and the thin swish of the blade with it
	KnifeFlesh = { Asset = "rbxassetid://9125619646", Near = 8, Far = 60, Pitch = { 0.95, 1.1 }, Volume = 1.7, Skip = 0.04 }, -- it cuts someone
	KnifeDeep = { Asset = "rbxassetid://9125619609", Near = 8, Far = 60, Pitch = { 0.85, 0.92 }, Volume = 1.9, Skip = 0.06 }, -- a kill, or from behind
	KnifeDraw = { Sound = "GunSounds/Equip", Near = 6, Far = 30, Pitch = { 1.25, 1.35 }, Volume = 0.6 },
	-- looking it over (Shared/InspectPose), only for whoever is; all but the first: Pro Sound Effects
	KnifeSpin = { Sound = "GrenadeThrow", Pitch = { 1.45, 1.6 }, Volume = 0.45 }, -- each time it goes round
	KnifeFlick = { Asset = "rbxassetid://9113451892", Pitch = { 1.1, 1.2 }, Volume = 1.6, Skip = 0.04 }, -- sent off: a thin ring
	KnifeCatch = { Asset = "rbxassetid://9116672300", Pitch = { 1.35, 1.45 }, Volume = 0.5, Skip = 0.03 }, -- into the hand
	KnifeToss = { Asset = "rbxassetid://9119696828", Pitch = { 1, 1.1 }, Volume = 0.4, Skip = 0.35 }, -- the hand flicks it up
	KnifeWhirl = { Asset = "rbxassetid://9120704709", Pitch = { 1.25, 1.35 }, Volume = 2, Skip = 0.05 }, -- the blade going round in the air
	KnifePalm = { Asset = "rbxassetid://9125586589", Pitch = { 0.95, 1.05 }, Volume = 2.3 }, -- the handle hits the palm
	KnifeGrip = { Asset = "rbxassetid://9125586200", Pitch = { 0.9, 1.05 }, Volume = 2.6 }, -- fingers closing on it, or it is laid in the hand
	KnifeSleeve = { Asset = "rbxassetid://9113823418", Pitch = { 0.95, 1.1 }, Volume = 1.8, Skip = 0.27 }, -- the arm moves; loudest 0.13 s in
	KnifeWall = { Near = 8, Far = 60, Pitch = { 1.15, 1.35 }, Volume = 0.8 }, -- it cuts into a wall; the recording goes by the wall

	-- People
	-- jumps and landings too. (The robot's two steps start with this much silence)
	Footstep = {
		Near = 8,
		Far = 150,
		Pitch = { 0.85, 1.15 },
		SkipIn = { Walk = 0.15, Walk2 = 0.19 },
		VolumeIn = { Step1 = 2, Step2 = 2.4 }, -- the ones in water: as loud over all as Footsteps/Normal (they last longer, and overlap)
	},
	Flesh = { Near = 8, Far = 140, Pitch = { 0.9, 1.1 } }, -- the blood of someone hit
	BodyHit = { Sound = "GunSounds/GunHits/Hit", Near = 8, Far = 120, Pitch = { 0.92, 1.08 } }, -- and the bullet going in
	MetalHit = { Sound = "GunSounds/GunHits/HitMetal", Near = 8, Far = 120, Pitch = { 0.92, 1.08 } }, -- both of those, for a robot
	Pain = { Sound = "PlayerSounds/Hurt/Hurt", Pitch = { 0.88, 1.12 } }, -- we were hit
	Death = { Sound = "PlayerSounds/Death", Near = 12, Far = 110, Pitch = { 0.9, 1.1 } },
	Exploded = { Sound = "GoreExplode", Near = 12, Far = 110, Pitch = { 0.9, 1.1 } },
	EarRinging = { Volume = 3, SkipIn = { Ring1 = 3 } }, -- that one takes about this long to build up

	-- The bomb
	-- it is down: an alarm, just as loud all over the map (Pro Sound Effects)
	BombPlanted = { Asset = "rbxassetid://9118805673", Near = 5000, Far = 10000, Volume = 2, Acoustics = false },
	BombPlanting = { Sound = "BombPlanted", Near = 8, Far = 60 }, -- someone typing its code in, planting it: only heard close by
	BombDefuse = { Near = 60, Far = 300, Volume = 2 }, -- carries further and louder than the tick
	BombTick = { Near = 15, Far = 140 },
	BombSet = { Sound = "CoverHit", Near = 15, Far = 120, Pitch = { 0.6, 0.65 }, Volume = 1.2 }, -- its stakes going into the floor
	BombDefused = { Sound = "TeslaEnd", Near = 60, Far = 600, Volume = 1.5 }, -- it shorts out
	BombTaken = { Sound = "GunSounds/Equip", Pitch = { 0.85, 0.9 } }, -- we picked it up
	BombDropped = { Sound = "GrenadeBounce", Near = 10, Far = 90, Pitch = { 0.6, 0.7 }, Volume = 1.3 },
	BombKey = { Sound = "Interface/minimal-pop-click-ui", Pitch = { 1.1, 1.3 }, Volume = 0.6 }, -- typing its code, planting it
	DefuseKey = { Sound = "UITick", Pitch = { 0.9, 1.1 }, Volume = 0.6 }, -- the kit's, taking it apart
	BombExplosion = { Sound = "Explosions", Near = 30, Far = 1000, Pitch = { 0.92, 1.08 } },

	-- Grenades and cover
	GrenadeExplosion = { Sound = "Explosions", Near = 30, Far = 220, Pitch = { 0.92, 1.08 } },
	GrenadePin = { Asset = "rbxassetid://9113451892", Pitch = { 1.35, 1.45 }, Volume = 1.8, Skip = 0.04 }, -- ours coming out; the ring of KnifeFlick
	GrenadeToss = { Sound = "GrenadeThrow", Pitch = { 0.95, 1.05 }, Volume = 0.8 }, -- our arm, throwing it (or the C4)
	GrenadeBounce = { Near = 10, Far = 80, Pitch = { 0.9, 1.1 } },
	SmokePop = { Sound = "FireWhoosh", Near = 15, Far = 120, Pitch = { 0.9, 1.1 } },
	SmokeHiss = { Group = "Ambient", Near = 15, Far = 120, Pitch = { 0.95, 1.05 } },
	CoverHit = { Sound = "RockHit", Near = 10, Far = 80, Pitch = { 0.85, 1.15 } }, -- a falling chunk landing
	CoverBreak = { Sound = "RockBreak", Near = 30, Far = 180, Pitch = { 0.85, 1.15 } },

	-- Abilities. A one-off names its own recording, volume and reach (Shared/AbilityFx); the loops are listed.
	Ability = { Near = 8, Far = 140, Pitch = { 0.96, 1.04 } },
	FireBurn = { Group = "Ambient", Near = 6, Far = 80 },
	WaterFlow = { Group = "Ambient", Near = 6, Far = 80 },
	DroneSet = { Sound = "GrenadeBounce", Pitch = { 0.6, 0.7 }, Volume = 0.8 }, -- ours put on the floor
	C4Press = { Sound = "NoAmmo", Pitch = { 1.15, 1.25 } }, -- the detonator's button
	DroneHum = { Near = 6, Far = 80 },
	TeslaLoop = { Near = 6, Far = 80 }, -- the Shock's buzz: a warning, so not Ambient
	SelfDestructCharge = { Sound = "TeslaLoop", Near = 12, Far = 130, Volume = 1.6 }, -- Ace about to blow up; it climbs (SelfDestructFx)
	CrackerFizz = { Near = 6, Far = 80 },
	-- Graverobber's bear trap (BearTrapController) and the smoke out of a body (GraverobberController); Reaper's canister
	TrapSet = { Sound = "GrenadeBounce", Pitch = { 0.5, 0.6 }, Volume = 0.8 }, -- ours on the floor
	TrapOpen = { Asset = "rbxassetid://9118043651", Near = 8, Far = 60, Pitch = { 0.9, 1 }, Volume = 0.7 }, -- its springs
	TrapSnap = { Asset = "rbxassetid://9113756960", Near = 15, Far = 140, Pitch = { 0.8, 0.9 }, Volume = 2 },
	TrapPry = { Asset = "rbxassetid://9118043651", Near = 8, Far = 60, Pitch = { 0.7, 0.8 }, Volume = 0.6 },
	TrapOff = { Sound = "GrenadeBounce", Near = 8, Far = 70, Pitch = { 0.5, 0.6 } },
	-- reinforcing cover (Shared/ReinforceFx)
	ReinforcePlate = { Asset = "rbxassetid://9113756960", Near = 10, Far = 110, Pitch = { 0.95, 1.1 }, Volume = 1 }, -- a plate folding shut
	ReinforceDrill = { Asset = "rbxassetid://9117693899", Near = 8, Far = 90, Pitch = { 1.2, 1.35 }, Volume = 0.8 },
	ReinforceIron = { Asset = "rbxassetid://9116773463", Near = 10, Far = 110, Pitch = { 0.95, 1.05 }, Volume = 0.9 },
	ReinforceDone = { Asset = "rbxassetid://9116888605", Near = 12, Far = 140, Pitch = { 0.95, 1 }, Volume = 1.2 },
	ReinforceOff = { Asset = "rbxassetid://9116644054", Near = 12, Far = 140, Pitch = { 0.9, 1 }, Volume = 1.2 },
	GraveTake = { Asset = "rbxassetid://9120735973", Near = 10, Far = 80, Pitch = { 0.75, 0.85 }, Volume = 1.2 },
	FogHiss = { Asset = "rbxassetid://9116496074", Near = 10, Far = 90, Pitch = { 0.8, 0.9 }, Volume = 0.9 },
	GrappleFire = { Near = 8, Far = 200, Pitch = { 0.97, 1.03 } },
	GrappleHit = { Sound = "CoverHit", Near = 10, Far = 200, Pitch = { 0.75, 0.85 }, Volume = 1.3 },
	GrappleLoop = { Near = 8, Far = 120 }, -- while it pulls
	GrappleOff = { Sound = "NoAmmo", Near = 6, Far = 70, Pitch = { 0.8, 0.9 } },
	-- the ziplines (ZiplineController)
	ZipOn = { Sound = "CoverHit", Near = 8, Far = 90, Pitch = { 1.2, 1.3 }, Volume = 0.7 }, -- taking hold
	ZipLoop = { Sound = "GrappleLoop", Near = 10, Far = 120, Pitch = { 1.15, 1.2 } }, -- the trolley running
	-- the Airstrike: heard all over the map
	AirstrikeStart = { Acoustics = false }, -- as it is called in: everyone hears it, from nowhere in particular (it doesn't give the spot away)
	JetApproach = { Sound = "FireBurn", Near = 120, Far = 800, Pitch = { 0.55, 0.55 }, Volume = 1.5 }, -- its engine, over and over, as it comes in
	JetFlyby = { Near = 90, Far = 900, Volume = 2 },
	AirstrikeBlast = { Sound = "Explosions", Near = 60, Far = 800, Pitch = { 0.8, 0.9 }, Volume = 1.6 },
	JetHit = { Sound = "Explosions", Near = 60, Far = 600, Pitch = { 1, 1.1 } },
	JetCrash = { Sound = "Explosions", Near = 90, Far = 1200, Pitch = { 0.65, 0.75 }, Volume = 1.6 },

	-- The team barriers
	BarrierHum = { Sound = "TeslaLoop", Group = "Ambient", Near = 6, Far = 45, Volume = 0.25 }, -- only heard close up
	BarrierEnd = { Sound = "TeslaEnd", Near = 10, Far = 90, Volume = 0.5 }, -- when they go

	-- The parked cars, when landed on (CarController); both Pro Sound Effects
	CarCreak = { Asset = "rbxassetid://9113969124", Near = 8, Far = 80, Pitch = { 0.95, 1.15 }, Volume = 0.8, Skip = 0.25 }, -- its springs
	CarHorn = { Asset = "rbxassetid://9113019382", Near = 20, Far = 260, Pitch = { 0.72, 0.72 }, Volume = 1.2 }, -- lower than the car it was recorded from: a truck

	-- The map itself (AmbienceController): quiet, so that footsteps are still heard over it
	Wind = { Sound = "Enviroment/Ambientind", Group = "Ambient", Volume = 0.3 },
	Birds = { Sound = "Enviroment/birds-chirping", Group = "Ambient", Near = 30, Far = 160, Pitch = { 0.92, 1.08 }, Volume = 0.4, Acoustics = false },
	-- someone walking into a plant (WindController): a bush, and one with big leaves; both Pro Sound Effects
	LeafShake = { Asset = "rbxassetid://9114518386", Near = 5, Far = 50, Pitch = { 0.88, 1.15 }, Volume = 0.9 },
	LeafShakeBig = { Asset = "rbxassetid://9114576499", Near = 6, Far = 55, Pitch = { 0.9, 1.1 }, Volume = 0.8 },
	-- a map in a storm (StormController); all Pro Sound Effects
	StormRain = { Asset = "rbxassetid://9112853422", Group = "Ambient", Volume = 0.5 },
	StormSea = { Asset = "rbxassetid://9126201825", Group = "Ambient", Volume = 0.35 },
	StormWind = { Asset = "rbxassetid://9120610374", Group = "Ambient", Volume = 0.3 },
	Thunder = { Asset = "rbxassetid://9120015808", Group = "Ambient", Pitch = { 0.9, 1.05 }, Volume = 0.9 },
	ThunderFar = { Asset = "rbxassetid://9113169432", Group = "Ambient", Pitch = { 0.9, 1.05 }, Volume = 0.8 },

	-- For the player, from nowhere in particular
	Suspense = { Group = "Music" }, -- a round starts
	RoundWon = { Asset = "rbxassetid://1837945707", Group = "Music" }, -- Strategic Victory Stinger (these four: APM Music)
	RoundLost = { Asset = "rbxassetid://115055593775910", Group = "Music" }, -- Downfall
	MatchWon = { Asset = "rbxassetid://9042702890", Group = "Music", Volume = 1.2 }, -- Victory Slam
	MatchLost = { Asset = "rbxassetid://1837950427", Group = "Music", Volume = 1.2 }, -- Imminent Turmoil
	-- (what our kills of the round sound like is in KillSounds)
	MenuMusic = { Group = "Music" },
	-- the dogfight over the menu (Interface/Lobby/Dogfight): far off, under the music
	MenuJet = { Sound = "JetFlyby", Group = "Ambient", Near = 120, Far = 900, Pitch = { 0.85, 1 }, Volume = 0.5, Acoustics = false },
	MenuCrash = { Sound = "Explosions", Group = "Ambient", Near = 120, Far = 1200, Pitch = { 0.6, 0.72 }, Volume = 0.5, Acoustics = false },
	Ping = { Sound = "UI/Ping", Group = "UI", Near = 2000, Far = 4000, Acoustics = false },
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
