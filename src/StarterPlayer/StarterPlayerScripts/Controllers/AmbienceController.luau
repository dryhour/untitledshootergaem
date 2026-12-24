-- What a map sounds like with nothing going on: wind, all the time, and now and then birds, somewhere around us.
-- The Ambient slider in Settings turns both down. How loud they are is in SoundConfig (Wind and Birds).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local ContentController = require(script.Parent:WaitForChild("ContentController"))

local BIRDS_EVERY = { 15, 40 } -- seconds between one song and the next
local AWAY, UP = 45, 25 -- studs from the camera

local rng = Random.new()

local AmbienceController = {}

function AmbienceController.start(_self)
	ContentController:wait()
	Audio.play("Wind", nil, { Loop = true })
	while true do
		task.wait(rng:NextNumber(BIRDS_EVERY[1], BIRDS_EVERY[2]))
		local map = CurrentMap.get()
		if map and map:GetAttribute("Weather") then
			continue -- no birds in a storm (StormController)
		end
		local way = CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0).LookVector
		Audio.play("Birds", workspace.CurrentCamera.CFrame.Position + way * AWAY + Vector3.yAxis * UP)
	end
end

return AmbienceController
