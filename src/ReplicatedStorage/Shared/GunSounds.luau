-- Finds a gun's sounds in ReplicatedStorage.Assets.Sounds. Which one it uses for what is the
-- Sounds table of its GunConfig entry: Fire, Reload, ReloadTactical, Shell, Cycle and Equip.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Volume = require(script.Parent:WaitForChild("Volume"))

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

-- The one sound in Assets.Sounds that every suppressed shot uses, going by its name.
local function suppressedShot(): string?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Sounds")
	for _, sound in if folder then folder:GetChildren() else {} do
		local name = sound.Name:lower()
		if sound:IsA("Sound") and (name:find("suppress") or name:find("silence")) then
			return sound.Name
		end
	end
	return nil
end

-- A fresh copy of the sound `cfg` uses for `kind`, or nil if it has none.
function GunSounds.new(cfg: any, kind: string): Sound?
	local name = cfg.Sounds and cfg.Sounds[kind]
	local quiet = if kind == "Fire" and cfg.Suppressed then suppressedShot() else nil
	local sound = if quiet or name then copy(quiet or name) else nil
	if sound and kind == "Fire" and not quiet then
		sound.Volume *= cfg.Loudness -- without its own sound, the normal one turned down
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
		sound.RollOffMinDistance = 50
		sound.RollOffMaxDistance = 1000
		sound.Parent = at
		sound:Play()
		Debris:AddItem(at, 5)
	end
end

-- Client: a dropped gun hits the floor.
function GunSounds.playDrop(part: BasePart)
	local sound = copy(DROP)
	if sound then
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-DROP_PITCH, DROP_PITCH)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 70
		sound.Parent = part
		sound:Play()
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
		sound.RollOffMinDistance = 6
		sound.RollOffMaxDistance = 40
		sound.Parent = at
		sound.TimePosition = WHIZZ_SKIP
		sound:Play()
		Debris:AddItem(at, 3)
	end
end

-- Client: somebody has died, heard from `part` of their body.
function GunSounds.playDeath(part: BasePart, exploded: boolean)
	local sound = copy(if exploded then EXPLODED else SCREAM)
	if sound then
		sound.PlaybackSpeed *= 1 + rng:NextNumber(-DEATH_PITCH, DEATH_PITCH)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 12
		sound.RollOffMaxDistance = 110
		sound.Parent = part
		sound:Play()
		Debris:AddItem(sound, 6)
	end
end

return GunSounds
