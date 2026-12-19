-- How the crosshair is drawn, set in Settings (client only, and saved by SettingsService): GunHud draws the
-- four lines from these. The colour is one of COLORS, picked by number.
local CrosshairSettings = {
	MinLength = 2,
	MaxLength = 20,
	MinThickness = 1,
	MaxThickness = 6,
	MinGap = 0,
	MaxGap = 20,
	length = 8, -- of each line, in pixels
	thickness = 2,
	gap = 0, -- extra space in the middle, on top of what the spread opens up
	opacity = 1, -- 0 to 1
	dot = false, -- a dot in the middle
	color = 1, -- which of COLORS
}

CrosshairSettings.COLORS = {
	{ "WHITE", Color3.fromRGB(255, 255, 255) },
	{ "GREEN", Color3.fromRGB(80, 255, 110) },
	{ "CYAN", Color3.fromRGB(0, 230, 255) },
	{ "BLUE", Color3.fromRGB(90, 140, 255) },
	{ "YELLOW", Color3.fromRGB(255, 225, 60) },
	{ "PINK", Color3.fromRGB(255, 110, 200) },
	{ "RED", Color3.fromRGB(255, 70, 70) },
}

return CrosshairSettings
