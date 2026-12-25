-- The quality of GI (GI (Experimental) in Settings, client only, saved by SettingsService as "gi"): 1 low, 2 medium, 3 high.
-- It sets how many light probes TPGI spawns and how many frames it takes to update them all (Controllers/TPGIController).
local SettingState = require(script.Parent:WaitForChild("SettingState"))

return SettingState.new({
	quality = 1, -- high is what TPGI comes with: 864 lights, which is a lot
})
