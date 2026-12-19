-- How the minimap is drawn, set in Settings (client only, and saved by SettingsService). `zoomed` follows the
-- player and shows `zoom` studs across; otherwise (fixed) it is the whole map, held still.
local MinimapSettings = {
	MinZoom = 40,
	MaxZoom = 300,
	zoom = 110,
	zoomed = false,
}

return MinimapSettings
