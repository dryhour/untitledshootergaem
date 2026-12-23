-- Tuning for pings. The effect is Assets.Effects.Ping and the sound is Ping in SoundConfig.
return {
	Keys = { "Ping", Enum.KeyCode.DPadRight } :: { any },
	Effect = "Ping",
	Range = 500, -- studs; where the camera is looking has to be this near
	Duration = 3, -- seconds it stays up

	-- Up to MaxPings in a row (each within ResetAfter of the one before), then none for Lockout.
	MaxPings = 5,
	ResetAfter = 5, -- seconds
	Lockout = 5, -- seconds
}
