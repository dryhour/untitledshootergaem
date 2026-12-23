-- The menu's music, and the player's volumes: they set them in a match (Interface/Game/Settings) and they count here
-- too. The music is the Sound called Music in SoundService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Volume = require(Shared:WaitForChild("Volume"))

local VOLUMES = { volume = "Master", music = "Music", sfx = "SFX", ambient = "Ambient", ui = "UI" } -- as SettingsService keeps them
local LONGEST_WAIT = 4 -- seconds the music waits for the volumes

local Sounds = {}

local loaded = false

-- Called by SettingsService.
function Sounds.loaded(_self, saved: { [string]: any })
	for key, name in VOLUMES do
		if type(saved[key]) == "number" then
			Volume.set(name, saved[key])
		end
	end
	loaded = true
end

function Sounds.start(self)
	task.spawn(function() -- it waits for SettingsService
		Networker.client.new("SettingsService", self):fire("ready")
	end)
	local music = SoundService:WaitForChild("Music", 10)
	if not (music and music:IsA("Sound")) then
		return
	end
	music:Stop() -- in case it starts by itself
	local deadline = os.clock() + LONGEST_WAIT
	while not loaded and os.clock() < deadline do
		task.wait()
	end
	Audio.play("MenuMusic", nil, { Sound = music, Loop = true })
end

return Sounds
