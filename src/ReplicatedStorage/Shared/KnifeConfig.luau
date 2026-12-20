-- Tuning for the knife, in slot 3 of everyone's inventory. Times in seconds, distances in studs.
return {
	Model = "Default", -- which model in Assets.Models.Knives; the blade points along -X
	Scale = 0.55, -- how big it is in the world, next to the model

	Damage = 55,
	BackDamage = 200, -- from behind: enough for anyone
	BackAngle = 60, -- how far off straight behind them still counts, degrees
	Range = 7, -- from the eyes
	Width = 14, -- a swing also catches what is this many degrees to either side, or above and below
	Interval = 0.55, -- between swings
	Knock = 18, -- how hard a killed body is thrown

	SwingSound = "GrenadeThrow", -- in Assets.Sounds
	SoundNear = 8, -- full volume up to here
	SoundFar = 35, -- and silent past here
}
