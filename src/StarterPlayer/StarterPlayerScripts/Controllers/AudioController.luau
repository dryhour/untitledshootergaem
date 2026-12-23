-- Starts the audio off: the mixer has to be there before the server plays anything, and the map has to be told apart
-- from what sounds should go through. Playing them is Shared/Audio; the sliders are in Interface/Game/Settings.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Volume = require(Shared:WaitForChild("Volume"))

local AudioController = {}

function AudioController.init(_self)
	Volume.start()
	Acoustics.start()
end

return AudioController
