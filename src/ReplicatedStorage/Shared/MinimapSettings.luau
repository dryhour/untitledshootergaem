-- How the minimap is drawn, set in Settings (client only, and saved by SettingsService). `zoomed` follows the
-- player and shows `zoom` studs across; otherwise (fixed) it is the whole map, held still. `size` scales the
-- minimap in the corner (1 is the design's size); the open map (M) is always the same size.
local SettingState = require(script.Parent:WaitForChild("SettingState"))

local MinimapSettings = SettingState.new({
	MinZoom = 40,
	MaxZoom = 300,
	MinSize = 0.6,
	MaxSize = 1.8,
	zoom = 180,
	zoomed = true, -- the default: following you, zoomed in
	size = 1,
	callouts = false, -- the names of the places on it ("A Main", "Mid", the spawns); the sites' are always there
})

return MinimapSettings
