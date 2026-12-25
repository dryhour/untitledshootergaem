-- Whether the dark edge shading (Vignette) is on, set in Settings (client only, and saved by SettingsService).
local SettingState = require(script.Parent:WaitForChild("SettingState"))

return SettingState.new({
	enabled = true,
})
