-- Tuning for pings. The effect is Assets.Effects.Ping and the sound is in Assets.Sounds.
return {
	Keys = { Enum.KeyCode.Z, Enum.KeyCode.DPadRight },
	Effect = "Ping",
	Sound = "Machine notification/ ping",
	Range = 500, -- studs; where the camera is looking has to be this near
	Duration = 3, -- seconds it stays up
	HearRange = 2000, -- studs off a ping can be heard

	-- Up to MaxPings in a row (each within ResetAfter of the one before), then none for Lockout.
	MaxPings = 5,
	ResetAfter = 5, -- seconds
	Lockout = 5, -- seconds
}
