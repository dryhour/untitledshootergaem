-- How far every sound in the world carries, in studs: full volume up to Near from the listener, then fading to
-- nothing at Far.
return {
	Gunshot = { Near = 15, Far = 200 }, -- others' shots; Far is times the gun's Loudness
	Reload = { Near = 8, Far = 90 },
	Footstep = { Near = 8, Far = 70 },
	Headshot = { Near = 50, Far = 1000 },
	GunDrop = { Near = 10, Far = 70 },
	Whizz = { Near = 6, Far = 40 }, -- a bullet passing by
	Death = { Near = 12, Far = 110 },

	BombPlanted = { Near = 1000, Far = 2000 }, -- the whole map hears it
	BombPlanting = { Near = 8, Far = 60 }, -- someone starting to plant it: only heard close by
	BombDefuse = { Near = 60, Far = 300, Volume = 2 }, -- carries further and louder than the tick
	BombTick = { Near = 15, Far = 140 },
	BombExplosion = { Near = 30, Far = 1000 },

	GrenadeExplosion = { Near = 30, Far = 220 },
	GrenadeBounce = { Near = 10, Far = 80 },
	SmokePop = { Near = 15, Far = 120 },

	TeslaLoop = { Near = 6, Far = 45, Volume = 0.25 }, -- the buzz of the team barriers: only heard close up
	TeslaEnd = { Near = 10, Far = 90, Volume = 0.5 }, -- when they go

	CoverHit = { Near = 10, Far = 80 }, -- a falling chunk landing
	CoverBreak = { Near = 30, Far = 180 },
}
