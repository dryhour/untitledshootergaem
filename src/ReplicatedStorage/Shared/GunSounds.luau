-- Finds a gun's sounds in ReplicatedStorage.Assets.Sounds. Which one it uses for what is the
-- Sounds table of its GunConfig entry: Fire, Reload, ReloadTactical, Shell, Cycle and Equip.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Volume = require(script.Parent:WaitForChild("Volume"))

local HEADSHOT = "Headshot" -- in Assets.Sounds
local HEADSHOT_PITCH = 0.1 -- each one sounds up to this much higher or lower (0.1 = 10%)

local rng = Random.new()

local GunSounds = {}

local function copy(name: string): Sound?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Sounds")
	local source = folder and folder:FindFirstChild(name)
	if not source or not source:IsA("Sound") then
		warn(`No sound called "{name}" in Assets.Sounds`)
		return nil
	end
	local sound = source:Clone()
	sound.SoundGroup = Volume.group() -- the master volume (Settings)
	return sound
end

-- A fresh copy of the sound `cfg` uses for `kind`, or nil if it has none.
function GunSounds.new(cfg: any, kind: string): Sound?
	local name = cfg.Sounds and cfg.Sounds[kind]
	return if name then copy(name) else nil
end

-- Plays a Fire sound from the start at a slightly different pitch each time, so automatic fire
-- doesn't sound like one recording on repeat. `speed` is the sound's own PlaybackSpeed.
function GunSounds.playShot(sound: Sound, cfg: any, speed: number)
	sound.PlaybackSpeed = speed * (1 + rng:NextNumber(-cfg.FirePitch, cfg.FirePitch))
	sound.TimePosition = 0
	sound:Play()
end

-- Client: tells the shooter they hit a head. Not placed in the world, so it's as loud at any range.
function GunSounds.playHeadshot()
	local sound = copy(HEADSHOT)
	if sound then
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-HEADSHOT_PITCH, HEADSHOT_PITCH)
		sound.Parent = SoundService
		sound:Play()
		Debris:AddItem(sound, 5)
	end
end

return GunSounds
