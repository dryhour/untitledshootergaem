-- Mouse sensitivity, set in Settings (client only, and saved by SettingsService). It multiplies Roblox's own mouse
-- sensitivity (Settings > Camera Mouse Sensitivity), it doesn't replace it. `hip` multiplies turning all
-- the time; `aim` multiplies it again while aiming down sights, on top of the slower turning each gun already
-- has there (GunConfig.AimSensitivity). `map` is how fast the cursor crosses a placement map (Fire Crackers).
-- `scale` is what turning is multiplied by right now; SensitivityController applies it to the camera when it changes.
local SettingState = require(script.Parent:WaitForChild("SettingState"))

local Sensitivity = {
	MinHip = 0.05,
	MaxHip = 5,
	MinAim = 0.1,
	MaxAim = 3,
	MinMap = 0.5,
	MaxMap = 10,
	hip = 1,
	aim = 1,
	map = 4,
	scale = 1,
	-- Radians of turn per pixel of mouse at sensitivity 1 (x, y): Roblox's own camera, so a drone or a camera
	-- turns exactly like walking around does
	PerPixel = Vector2.new(1, 0.77) * math.rad(0.5),
}

-- What the turning should be multiplied by: `gunAim` is the gun's own aiming factor, `alpha` how far into
-- aiming we are (0 to 1).
function Sensitivity.mouse(gunAim: number, alpha: number): number
	return Sensitivity.hip * (1 + (gunAim * Sensitivity.aim - 1) * alpha)
end

-- Turning for a drone or a camera we steer ourselves with Look.delta(), as the normal camera. That
-- has Roblox's own mouse sensitivity in it already, so only ours is added: with both, it counted twice.
function Sensitivity.look(): number
	return Sensitivity.hip
end

-- Back to the hip sensitivity (when no gun is in hand to set it every frame).
function Sensitivity.apply()
	Sensitivity.scale = Sensitivity.hip
end

Sensitivity = SettingState.new(Sensitivity) -- (the functions above use it too)

return Sensitivity
