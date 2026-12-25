-- Volumetric fog (ReplicatedFirst/VolumetricFog), by its setting (Shared/ComfortSettings). The module isn't required until it
-- is turned on for the first time, so it costs nothing for those who never do.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ComfortSettings = require(Shared:WaitForChild("ComfortSettings"))
local SettingState = require(Shared:WaitForChild("SettingState"))

local VolumetricFogController = {}

local fog: any = nil

local function apply()
	if not fog then
		if not ComfortSettings.volumetricfog then
			return
		end
		fog = require(ReplicatedFirst:WaitForChild("VolumetricFog") :: ModuleScript)
	end
	fog.set(ComfortSettings.volumetricfog) -- as it is by now: requiring it may have taken a moment
end

function VolumetricFogController.start(_self)
	SettingState.watch(function()
		local _ = ComfortSettings.volumetricfog -- (read here, so that this runs again when it changes)
		task.spawn(apply)
	end)
end

return VolumetricFogController
