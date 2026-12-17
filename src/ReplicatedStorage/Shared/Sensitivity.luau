-- Mouse sensitivity, set in Settings (client only). `hip` multiplies turning all the time; `aim` multiplies the
-- slower turning of aiming down sights, which each gun already has (GunConfig.AimSensitivity).
-- `scale` is what turning is multiplied by right now; SensitivityController applies it to the camera.
local Sensitivity = {
	MinHip = 0.1,
	MaxHip = 3,
	MinAim = 0.2,
	MaxAim = 2,
	hip = 1,
	aim = 1,
	scale = 1,
}

-- What the turning should be multiplied by: `gunAim` is the gun's own aiming factor, `alpha` how far into
-- aiming we are (0 to 1).
function Sensitivity.mouse(gunAim: number, alpha: number): number
	return Sensitivity.hip * (1 + (gunAim * Sensitivity.aim - 1) * alpha)
end

-- Back to the hip sensitivity (when no gun is in hand to set it every frame).
function Sensitivity.apply()
	Sensitivity.scale = Sensitivity.hip
end

return Sensitivity
