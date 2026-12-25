-- How far to the right what is in our hands is held, set in Settings (client only, and saved by SettingsService): studs
-- from where each gun, knife and gadget is held by itself, less than 0 to the left. ViewmodelController moves it; aiming
-- down the sights always brings a gun to the middle.
local SettingState = require(script.Parent:WaitForChild("SettingState"))

local ViewmodelSettings = SettingState.new({
	MinSide = -0.8,
	MaxSide = 0.8,
	side = 0,
})

return ViewmodelSettings
