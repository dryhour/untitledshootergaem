-- The on/off extras in Settings (client only, and saved by SettingsService under the same names). What is here is what
-- they are until the player changes them.
local SettingState = require(script.Parent:WaitForChild("SettingState"))

return SettingState.new({
	hudsway = true, -- the ammo, the loadout and so on drift as the camera turns (Interface/Game/HudSway)
	hudglitch = true, -- the flicker as parts of the HUD come and go (Interface/Game/Glitch)
	hitmarker = true, -- the X when a shot hits (Interface/Game/GunHud)
	headflash = true, -- the white flash of a headshot kill (Interface/Game/Vignette)
	fadeloadout = true, -- the loadout fades away until the weapon changes (Interface/Game/InventoryHud)
	performance = false, -- the frame rate and the ping (Interface/Game/Performance)
	autoreload = false, -- an empty gun reloads by itself (GunController)
	scrollswap = true, -- the mouse wheel changes weapon (InventoryController)
	mutefocus = false, -- no sound while the window isn't the one in front (Interface/Game/Settings)
	globalillum = false, -- light from the map bounces around, through light probes (Controllers/TPGIController); costs frame rate
	muzzlelight = false, -- a muzzle flash lights up what is around it, with shadows (EffectsController)
	lamplight = false, -- the lamps nearest to us shine brighter and cast shadows (Controllers/LightingExtrasController)
	richcolors = false, -- more contrast and colour (the same)
	farblur = false, -- what is far away is a little out of focus (the same)
	volumetricfog = false, -- fog in the air that lights show up in (Controllers/VolumetricFogController)
})
