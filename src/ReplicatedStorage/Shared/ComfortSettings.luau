-- The on/off extras in Settings (client only, and saved by SettingsService under the same names). What is here is what
-- they are until the player changes them.
return {
	hudsway = true, -- the ammo, the loadout and so on drift as the camera turns (Interface/Game/HudSway)
	hudglitch = true, -- the flicker as parts of the HUD come and go (Interface/Game/Glitch)
	hitmarker = true, -- the X when a shot hits (Interface/Game/GunHud)
	headflash = true, -- the white flash of a headshot kill (Interface/Game/Vignette)
	fadeloadout = true, -- the loadout fades away until the weapon changes (Interface/Game/InventoryHud)
	performance = false, -- the frame rate and the ping (Interface/Game/Performance)
	autoreload = false, -- an empty gun reloads by itself (GunController)
	scrollswap = true, -- the mouse wheel changes weapon (InventoryController)
	mutefocus = false, -- no sound while the window isn't the one in front (Interface/Game/Settings)
}
