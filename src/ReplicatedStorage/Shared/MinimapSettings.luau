-- How the minimap is drawn, set in Settings (client only, and saved by SettingsService). `zoomed` follows the
-- player and shows `zoom` studs across; otherwise (fixed) it is the whole map, held still. `size` scales the
-- minimap in the corner (1 is the design's size); the open map (M) is always the same size.
local MinimapSettings = {
	MinZoom = 40,
	MaxZoom = 300,
	MinSize = 0.6,
	MaxSize = 1.8,
	zoom = 110,
	zoomed = false,
	size = 1,
}

return MinimapSettings
