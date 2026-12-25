-- The sounds of guns and of being shot, in terms of what happens. Which recording a gun uses for what is the Sounds table
-- of its GunConfig entry: Fire, Reload, ReloadTactical, Shell, Cycle, Equip and Rack.
local Players = game:GetService("Players")

local Shared = script.Parent
local Agents = require(Shared:WaitForChild("Agents"))
local Audio = require(Shared:WaitForChild("Audio"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))

local SCREAM_CHANCE = 0.35 -- of a death having a scream (being blown up always does)

local rng = Random.new()

local GunSounds = {}

-- Each shot of automatic fire is a little different, so it doesn't sound like one recording on repeat.
function GunSounds.pitch(cfg: any, kind: string): { number }
	return if kind == "Fire" then { 1 - cfg.FirePitch, 1 + cfg.FirePitch } else SoundConfig.Reload.Pitch
end

-- What `cfg` uses for `kind`: the entry of SoundConfig and the options for Audio, or nil if it has none.
local function describe(cfg: any, kind: string): (string?, Audio.Options?)
	local name = cfg.Sounds and cfg.Sounds[kind]
	if not name then
		return nil, nil
	end
	if kind ~= "Fire" then
		return "Reload", { Sound = name }
	end
	return "Gunshot", {
		Sound = name,
		Volume = cfg.FireVolume or cfg.Loudness, -- FireVolume: a recording that is quiet already
		Far = SoundConfig.Gunshot.Far * cfg.Loudness,
		Pitch = GunSounds.pitch(cfg, kind),
	}
end

-- One to keep for the gun in our own hands, in `parent`. We hear it from the camera: the muzzle may be poking into a
-- wall, which would muffle it.
function GunSounds.own(cfg: any, kind: string, parent: Instance): AudioPlayer?
	local entry, options = describe(cfg, kind)
	if not entry or not options then
		return nil
	end
	options.From = workspace.CurrentCamera
	return Audio.new(entry, parent, options)
end

-- Plays `cfg`'s sound for `kind` from a place, or from a part it moves with.
function GunSounds.play(cfg: any, kind: string, at: Vector3 | Instance): AudioPlayer?
	local entry, options = describe(cfg, kind)
	return if entry then Audio.play(entry, at, options) else nil
end

-- Tells the shooter they hit a head, at `position`. Fades much less over distance than other sounds, so it is still
-- heard on a long shot.
function GunSounds.playHeadshot(position: Vector3)
	Audio.play("Headshot", position)
end

-- We were hit by a bullet. Only we hear it, in our agent's voice (Agents: Voice).
function GunSounds.playPain()
	local id = Players.LocalPlayer:GetAttribute("Agent")
	local agent: any = id and Agents.All[id]
	Audio.play("Pain", nil, if agent and agent.Voice == "Female" then { Sound = "PlayerSounds/Hurt/FemaleHurt" } else nil)
end

-- The trigger was pulled with nothing in the magazine. Only we hear it.
function GunSounds.playDry()
	Audio.play("NoAmmo")
end

-- A dropped gun hits the floor.
function GunSounds.playDrop(part: BasePart)
	local sound = Audio.play("GunDrop", part)
	if sound then
		ReplayLog.sound(sound, part.Position)
	end
end

-- A bullet flying along `direction` goes past us in `seconds`, closest at `position`.
function GunSounds.playWhizz(position: Vector3, direction: Vector3, seconds: number)
	task.delay(math.max(seconds - Audio.FlyBefore, 0), Audio.flyBy, "Whizz", position, direction)
end

-- Somebody has died, heard from `part` of their body.
function GunSounds.playDeath(part: BasePart, exploded: boolean)
	if not exploded and rng:NextNumber() > SCREAM_CHANCE then
		return
	end
	local sound = Audio.play(if exploded then "Exploded" else "Death", part)
	if sound then
		ReplayLog.sound(sound, part.Position)
	end
end

return GunSounds
