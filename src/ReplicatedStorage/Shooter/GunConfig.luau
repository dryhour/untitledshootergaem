-- Tuning for every gun. A Tool picks its entry with the "GunType" attribute.
-- Angles are in degrees, times in seconds, distances in studs.
return {
	TommyGun = {
		DisplayName = "TOMMY GUN",

		-- Firing
		FireInterval = 0.085, -- ~700 rounds per minute
		MagSize = 30,
		Reserve = 120,
		ReloadTime = 2.2,
		Range = 600,

		-- Damage
		Damage = 26,
		HeadMultiplier = 2.5,
		LimbMultiplier = 0.85,

		-- Accuracy (cone half-angle)
		HipSpread = 1.6,
		AimSpread = 0.12,
		MoveSpread = 2.2, -- added at full run speed (halved while aiming)
		JumpSpread = 4,
		HipBloomPerShot = 0.12, -- hip fire gets looser during a spray
		HipBloomMax = 1.5,

		-- Aiming down sights
		AimFov = 48,
		AimTime = 0.2,
		AimSensitivity = 0.6,
		AimWalkSpeed = 10,

		-- Recoil: each shot kicks the camera up and sideways, and the player has to pull down.
		Recoil = {
			Vertical = 0.95, -- first shot
			VerticalDecay = 0.05, -- less per following shot...
			VerticalMin = 0.5, -- ...down to this
			Horizontal = 0.3, -- side-to-side drift of the pattern
			HorizontalFreq = 0.55,
			HorizontalRandom = 0.12,
			HipMultiplier = 1.25,
			AimMultiplier = 1,
			KickSpeed = 28, -- how fast a kick is applied
			RecoverDelay = 0.14, -- after the last shot
			RecoverSpeed = 7,
			ResetTime = 0.35, -- pause that restarts the pattern
		},

		-- Where the rear sight sits relative to the camera
		HipOffset = CFrame.new(0.8, -0.65, -2),
		AimOffset = CFrame.new(0, -0.01, -0.75),
	},
}
