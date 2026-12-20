-- Finds a gun's sounds in ReplicatedStorage.Assets.Sounds. Which one it uses for what is the
-- Sounds table of its GunConfig entry: Fire, Reload, ReloadTactical, Shell, Cycle, Equip and Rack.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundConfig = require(script.Parent:WaitForChild("SoundConfig"))

local Volume = require(script.Parent:WaitForChild("Volume"))
local Echo = require(script.Parent:WaitForChild("Echo"))
local ReplayLog = require(script.Parent:WaitForChild("ReplayLog"))

local HEADSHOT = "Headshot" -- in Assets.Sounds
local HEADSHOT_PITCH = 0.1 -- each one sounds up to this much higher or lower (0.1 = 10%)

local DROP = "GrenadeBounce" -- a gun landing on the floor; a metal thunk, in Assets.Sounds
local DROP_PITCH = 0.1
local WHIZZ = "BulletWhizz" -- a bullet going past your head
local WHIZZ_PITCH = 0.15
local WHIZZ_SKIP = 0.15 -- seconds; the recording is silent to begin with
local WHIZZ_VOLUME = 4 -- times its own Volume: it has to be heard over the shot it came from
local SCREAM = "DeathScream"
local EXPLODED = "GoreExplode" -- instead of the scream, for someone blown up
local DEATH_PITCH = 0.1
local SCREAM_CHANCE = 0.35 -- of a death having a scream (being blown up always does)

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
	sound.SoundGroup = Volume.group() -- so Settings and blasts can turn it down
	return sound
end

-- A fresh copy of the sound `cfg` uses for `kind`, or nil if it has none.
function GunSounds.new(cfg: any, kind: string): Sound?
	local name = cfg.Sounds and cfg.Sounds[kind]
	local sound = if name then copy(name) else nil
	if sound and kind == "Fire" then
		sound.Volume *= cfg.FireVolume or cfg.Loudness -- FireVolume: a recording that is quiet already
	end
	return sound
end

-- Plays a Fire sound from the start at a slightly different pitch each time, so automatic fire
-- doesn't sound like one recording on repeat. `speed` is the sound's own PlaybackSpeed.
function GunSounds.playShot(sound: Sound, cfg: any, speed: number)
	sound.PlaybackSpeed = speed * (1 + rng:NextNumber(-cfg.FirePitch, cfg.FirePitch))
	sound.TimePosition = 0
	sound:Play()
end

-- Client, for the kill cam: plays `cfg`'s sound for `kind` from a place in the world.
function GunSounds.playAt(cfg: any, kind: string, position: Vector3)
	local sound = GunSounds.new(cfg, kind)
	if not sound then
		return
	end
	local shot = kind == "Fire"
	local carries = if shot then SoundConfig.Gunshot else SoundConfig.Reload
	local at = Instance.new("Attachment")
	at.Position = position
	at.Parent = workspace.Terrain
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = carries.Near
	sound.RollOffMaxDistance = carries.Far * (if shot then cfg.Loudness else 1)
	sound.Parent = at
	if shot then
		Echo.apply(sound, position, {})
		GunSounds.playShot(sound, cfg, sound.PlaybackSpeed)
	else
		sound:Play()
	end
	Debris:AddItem(at, 6)
end

-- Client: tells the shooter they hit a head, at `position`. Fades much less over distance than other
-- sounds, so it is still heard on a long shot.
function GunSounds.playHeadshot(position: Vector3)
	local sound = copy(HEADSHOT)
	if sound then
		local at = Instance.new("Attachment")
		at.Position = position
		at.Parent = workspace.Terrain
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-HEADSHOT_PITCH, HEADSHOT_PITCH)
		sound.RollOffMode = Enum.RollOffMode.Linear
		sound.RollOffMinDistance = SoundConfig.Headshot.Near
		sound.RollOffMaxDistance = SoundConfig.Headshot.Far
		sound.Parent = at
		sound:Play()
		Debris:AddItem(at, 5)
	end
end

local PAIN = "Pain" -- you have been shot
local PAIN_PITCH = 0.12

-- Client: we were hit by a bullet. Only we hear it.
function GunSounds.playPain()
	local sound = copy(PAIN)
	if sound then
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-PAIN_PITCH, PAIN_PITCH)
		sound.Parent = game:GetService("SoundService")
		sound:Play()
		Debris:AddItem(sound, 5)
	end
end

-- Client: the trigger was pulled with nothing in the magazine. Only we hear it.
function GunSounds.playDry()
	local sound = copy("NoAmmo")
	if sound then
		sound.Parent = game:GetService("SoundService")
		sound:Play()
		Debris:AddItem(sound, 3)
	end
end

-- Client: a dropped gun hits the floor.
function GunSounds.playDrop(part: BasePart)
	local sound = copy(DROP)
	if sound then
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-DROP_PITCH, DROP_PITCH)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = SoundConfig.GunDrop.Near
		sound.RollOffMaxDistance = SoundConfig.GunDrop.Far
		sound.Parent = part
		sound:Play()
		ReplayLog.sound(sound, part.Position)
		Debris:AddItem(sound, 5)
	end
end

-- Client: a bullet has just gone past, closest at `position`.
function GunSounds.playWhizz(position: Vector3)
	local sound = copy(WHIZZ)
	if sound then
		local at = Instance.new("Attachment")
		at.Position = position
		at.Parent = workspace.Terrain
		sound.Volume *= WHIZZ_VOLUME
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-WHIZZ_PITCH, WHIZZ_PITCH)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = SoundConfig.Whizz.Near
		sound.RollOffMaxDistance = SoundConfig.Whizz.Far
		sound.Parent = at
		sound.TimePosition = WHIZZ_SKIP
		sound:Play()
		Debris:AddItem(at, 3)
	end
end

-- Client: somebody has died, heard from `part` of their body.
function GunSounds.playDeath(part: BasePart, exploded: boolean)
	if not exploded and rng:NextNumber() > SCREAM_CHANCE then
		return
	end
	local sound = copy(if exploded then EXPLODED else SCREAM)
	if sound then
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-DEATH_PITCH, DEATH_PITCH)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = SoundConfig.Death.Near
		sound.RollOffMaxDistance = SoundConfig.Death.Far
		sound.Parent = part
		sound:Play()
		ReplayLog.sound(sound, part.Position)
		Debris:AddItem(sound, 6)
	end
end

return GunSounds
