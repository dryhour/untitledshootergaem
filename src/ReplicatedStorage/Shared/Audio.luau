-- Plays every sound. SoundConfig says how each one behaves, Volume where it goes, Acoustics what the world does to it.
--   Audio.play("BombTick", position)             in the world: a place, or a part or attachment it moves with
--   Audio.play("UITick")                         from nowhere in particular
--   Audio.play("Footstep", root, { Sound = "Footsteps/Wood", Volume = 0.5 })
-- Each sound is one AudioPlayer; its Wire and its AudioEmitter (where it is heard from) go when it does, so destroying
-- that is all there is to cleaning up. Those that end do it themselves. The recordings are the Sounds in Assets.Sounds: they are only read for
-- their asset, volume, speed and region, and never played.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SoundConfig = require(script.Parent:WaitForChild("SoundConfig"))
local Volume = require(script.Parent:WaitForChild("Volume"))
local Acoustics = require(script.Parent:WaitForChild("Acoustics"))

local CHECK = 10 -- seconds between looks at whether one that hasn't ended is still going (it may never have loaded)
local FADE = 1.1 -- seconds one that is too long takes to fade (Longest)

-- Audio.flyBy. A real bullet is past in a hundredth of a second, too soon to hear it move, so its sound goes slower.
local FLY_AHEAD, FLY_BEYOND = 14, 18 -- studs from where it passes that it starts and ends
local FLY_BEFORE, FLY_AFTER = 0.11, 0.2 -- seconds from its start until it passes, and from then to its end
local FLY_SIDE = 4 -- studs to the side it passes at least, so that it is clear which ear it was
local FLY_PITCH = 0.14 -- how much higher it is as it comes, and lower as it goes
-- Headphones pan left and right, but what is in front and what is behind sound alike: behind you it is duller too.
local FLY_BRIGHT, FLY_DULL = 20000, 2200 -- Hz

-- What a caller can say about one sound, over what SoundConfig says
export type Options = {
	Sound: (string | Sound)?, -- the recording, by name or itself
	Volume: number?, -- times the recording's own and the entry's
	Level: number?, -- instead of both: exactly this loud
	Speed: number?, -- times the recording's own
	Pitch: { number }?,
	Near: number?,
	Far: number?,
	From: Instance?, -- heard from here, though it belongs to `at`
	Loop: boolean?,
	Longest: number?, -- seconds; it has faded out by then
	InHead: boolean?, -- still heard while deafened
}
type Place = Vector3 | Instance

-- Everything needed to play one again just as it was (ReplayLog).
export type Memory = {
	Name: string,
	Asset: string,
	Volume: number,
	PlaybackSpeed: number,
	TimePosition: number,
	PlaybackRegion: NumberRange,
	Group: string,
	Near: number,
	Far: number,
	Rolloff: string,
	Acoustics: boolean,
}

local Audio = {}

local rng = Random.new()
local found: { [string]: { Sound } } = {} -- the recordings each name stands for
local lastOf: { [string]: Sound } = {} -- which of them was picked last
local missing: { [string]: boolean } = {}

-- What is at `path` ("Cover/WoodHit") under `parent`. A folder's own name may have a slash in it ("Light/MediumPistol").
local function at(parent: Instance, path: string): Instance?
	local whole = parent:FindFirstChild(path)
	if whole then
		return whole
	end
	local slash = string.find(path, "/", 1, true)
	while slash do
		local child = parent:FindFirstChild(string.sub(path, 1, slash - 1))
		local rest = child and at(child, string.sub(path, slash + 1))
		if rest then
			return rest
		end
		slash = string.find(path, "/", slash + 1, true)
	end
	return nil
end

-- A name without the number it ends in: Shoot2 is another take of Shoot.
local function plain(name: string): string
	return (string.gsub(name, "%s*%d+$", ""))
end

-- Every take of `name`: the Sounds in that folder, or that Sound and those beside it that differ only in the number
-- they end in. To add a take, put it there; nothing else has to know.
local function takesOf(name: string): { Sound }?
	local known = found[name]
	if known and known[1].Parent then
		return known
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	if not sounds then
		return nil
	end
	local source = at(sounds, name) or sounds:FindFirstChild(name, true)
	local takes: { Sound } = {}
	if source and source:IsA("Sound") then
		for _, other in (source.Parent :: Instance):GetChildren() do
			if other:IsA("Sound") and plain(other.Name) == plain(source.Name) then
				table.insert(takes, other)
			end
		end
	elseif source then
		for _, other in source:GetChildren() do
			if other:IsA("Sound") then
				table.insert(takes, other)
			end
		end
	end
	if #takes > 0 then
		if game:IsLoaded() then -- before that, some may still be on their way
			found[name] = takes
		end
		return takes
	end
	if not missing[name] then
		missing[name] = true
		warn(`No sound called "{name}" in Assets.Sounds`)
	end
	return nil
end

-- One of its takes, at random, but never the same one twice in a row.
local function recordingOf(name: string): Sound?
	local takes = takesOf(name)
	if not takes then
		return nil
	end
	local index = rng:NextInteger(1, #takes)
	if #takes > 1 and takes[index] == lastOf[name] then
		index = (index - 1 + rng:NextInteger(1, #takes - 1)) % #takes + 1
	end
	lastOf[name] = takes[index]
	return takes[index]
end

-- Keeps the recordings of these entries (the ones with an Asset) at hand. Otherwise each is fetched again whenever it
-- hasn't been heard for a while, and comes a quarter of a second late; preloading doesn't help, something has to hold it.
function Audio.keep(names: { string })
	for _, name in names do
		local entry = (SoundConfig :: any)[name]
		local holder = Instance.new("AudioPlayer") -- never played, wired to nothing
		holder.Name = `Kept{name}`
		holder.Asset = entry.Asset
		holder.Parent = SoundService
	end
end

local function between(range: { number }?): number
	return if range then rng:NextNumber(range[1], range[2]) else 1
end

-- The AudioPlayer and what it is wired into.
local function make(from: Memory, at: Place?, heardFrom: Instance?, inHead: boolean?): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = from.Name
	player.Archivable = false -- copies of what it is in (a gun, a body) are silent
	player.Asset = from.Asset
	player.Volume = from.Volume
	player.PlaybackSpeed = from.PlaybackSpeed
	player.PlaybackRegion = from.PlaybackRegion
	player.TimePosition = from.TimePosition
	player:SetAttribute("Group", from.Group)
	local wire = Instance.new("Wire")
	wire.SourceInstance = player

	if at == nil then
		wire.TargetInstance = Volume.input(from.Group, inHead)
		wire.Parent = player
		player.Parent = SoundService
		return player
	end
	local holder: Instance
	if typeof(at) == "Vector3" then
		local spot = Instance.new("Attachment")
		spot.Name = "Sound"
		spot.Position = at -- (the terrain is at the origin)
		spot.Parent = workspace.Terrain
		holder = spot
	else
		holder = at
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.Archivable = false
	emitter.AudioInteractionGroup = Volume.air(from.Group)
	emitter.DistanceAttenuationMode = (Enum.DistanceAttenuationMode :: any)[from.Rolloff]
	emitter.DistanceAttenuationBounds = NumberRange.new(from.Near, from.Far)
	Acoustics.emitter(emitter, from.Acoustics)
	emitter.Parent = heardFrom or holder
	wire.TargetInstance = emitter
	wire.Parent = player
	player.Parent = holder
	player.Destroying:Once(function()
		task.defer(function()
			emitter:Destroy()
			if typeof(at) == "Vector3" then
				holder:Destroy()
			end
		end)
	end)
	return player
end

local function cleanUp(player: AudioPlayer)
	player.Ended:Once(function()
		player:Destroy()
	end)
	local function check()
		if player:IsDescendantOf(game) and player.IsReady and player.IsPlaying then
			task.delay(CHECK, check)
		else
			player:Destroy()
		end
	end
	task.delay(CHECK, check)
end

-- A sound that is ready to play, for whoever keeps it to play again and again (Audio.again).
function Audio.new(name: string, at: Place?, options: Options?): AudioPlayer?
	local entry = (SoundConfig :: any)[name] or {}
	local default = SoundConfig.Default
	local given: any = options or {}
	local function setting(key: string): any
		local value = given[key]
		if value == nil then
			value = entry[key]
		end
		if value == nil then
			value = (default :: any)[key]
		end
		return value
	end
	local wanted = given.Sound or entry.Sound or name
	local recording: any = nil
	if entry.Asset and not given.Sound then -- straight from the audio library
		recording = { Name = name, SoundId = entry.Asset, Volume = 0.5, PlaybackSpeed = 1, PlaybackRegionsEnabled = false }
	else
		recording = if type(wanted) == "string" then recordingOf(wanted) else wanted
	end
	if not recording then
		return nil
	end
	local region = if recording.PlaybackRegionsEnabled then recording.PlaybackRegion else NumberRange.new(0, 0) -- (all of it)
	local speed = recording.PlaybackSpeed * (given.Speed or 1)
	local skip = if entry.SkipIn and entry.SkipIn[recording.Name] then entry.SkipIn[recording.Name] else setting("Skip")
	local player = make({
		Name = recording.Name,
		Asset = recording.SoundId,
		Volume = given.Level
			or recording.Volume * (entry.Volume or 1) * (given.Volume or 1) * (entry.VolumeIn and entry.VolumeIn[recording.Name] or 1),
		PlaybackSpeed = speed * between(setting("Pitch")),
		TimePosition = math.max(region.Min, skip),
		PlaybackRegion = region,
		Group = setting("Group"),
		Near = setting("Near"),
		Far = setting("Far"),
		Rolloff = setting("Rolloff"),
		Acoustics = setting("Acoustics"),
	}, at, given.From, given.InHead)
	player.Looping = given.Loop == true
	player:SetAttribute("Speed", speed) -- before its pitch was varied
	return player
end

-- Plays it once, or until it is stopped if it loops. Returns nil if there is no such recording.
function Audio.play(name: string, at: Place?, options: Options?): AudioPlayer?
	local player = Audio.new(name, at, options)
	if not player then
		return nil
	end
	player:Play()
	if not player.Looping then
		cleanUp(player)
	end
	local longest = options and options.Longest
	if longest then
		task.delay(longest - FADE, function()
			if player.Parent then
				Audio.fade(player, FADE)
			end
		end)
	end
	return player
end

Audio.FlyBefore = FLY_BEFORE

-- Something that shoots past the camera, on its way along `direction` (a unit vector), at `closest` when it is nearest:
-- heard going by on the side it passed. It is nearest FlyBefore seconds from now.
function Audio.flyBy(name: string, closest: Vector3, direction: Vector3)
	local camera = workspace.CurrentCamera
	local offset = closest - camera.CFrame.Position
	offset -= direction * offset:Dot(direction)
	-- the side, as we face; one that crosses in front of us or behind has none
	local sideways = camera.CFrame.RightVector
	sideways -= direction * sideways:Dot(direction)
	if sideways.Magnitude > 0.3 then
		sideways = sideways.Unit
		local side = offset:Dot(sideways)
		if math.abs(side) < FLY_SIDE then
			offset += sideways * ((if side < 0 then -FLY_SIDE else FLY_SIDE) - side)
		end
	end

	local player = Audio.new(name, camera.CFrame.Position + offset - direction * FLY_AHEAD)
	local wire = player and player:FindFirstChildOfClass("Wire")
	local emitter = wire and wire.TargetInstance
	if not player or not wire or not emitter then
		return
	end
	local spot = emitter.Parent :: Attachment
	local filter = Instance.new("AudioFilter")
	filter.FilterType = Enum.AudioFilterType.Lowpass12dB
	filter.Parent = player
	wire.TargetInstance = filter
	local second = Instance.new("Wire")
	second.SourceInstance = filter
	second.TargetInstance = emitter
	second.Parent = player

	local speed = player.PlaybackSpeed
	local began = os.clock()
	local function move(): boolean
		local t = os.clock() - began - FLY_BEFORE -- 0: as it passes
		local along = if t < 0 then t / FLY_BEFORE * FLY_AHEAD else math.min(t / FLY_AFTER, 1) * FLY_BEYOND
		local view = workspace.CurrentCamera.CFrame
		local from = offset + direction * along
		spot.Position = view.Position + from
		player.PlaybackSpeed = speed * (1 - FLY_PITCH * math.clamp(along / FLY_SIDE, -1, 1))
		local behind = math.clamp(-from.Unit:Dot(view.LookVector), 0, 1)
		filter.Frequency = FLY_BRIGHT * (FLY_DULL / FLY_BRIGHT) ^ behind
		return t < FLY_AFTER
	end
	move()
	player:Play()
	cleanUp(player)
	local moving: RBXScriptConnection
	moving = RunService.PreRender:Connect(function()
		if not player.Parent or not move() then
			moving:Disconnect()
		end
	end)
end

-- One from Audio.new, from its start, with a new pitch within `pitch`.
function Audio.again(player: AudioPlayer, pitch: { number }?)
	player.PlaybackSpeed = ((player:GetAttribute("Speed") or 1) :: number) * between(pitch)
	player.TimePosition = player.PlaybackRegion.Min
	player:Play()
end

-- What it is in (a gun in our hands) is about to go: if it is playing it is still heard to its end, and then it goes.
function Audio.finish(player: AudioPlayer)
	if player.IsPlaying and not player.Looping then
		player.Parent = SoundService
		cleanUp(player)
	end
end

-- Fades it out over `seconds`, and that is the end of it.
function Audio.fade(player: AudioPlayer, seconds: number)
	TweenService:Create(player, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
	task.delay(seconds, player.Destroy, player)
end

-- What one that has just been started sounds like. `near` and `far`: how far it carries, if not as it was itself.
function Audio.remember(player: AudioPlayer, near: number?, far: number?): Memory
	local wire = player:FindFirstChildOfClass("Wire")
	local emitter = wire and wire.TargetInstance :: any
	emitter = if emitter and emitter:IsA("AudioEmitter") then emitter else nil
	local bounds = if emitter then emitter.DistanceAttenuationBounds else NumberRange.new(SoundConfig.Default.Near, SoundConfig.Default.Far)
	return {
		Name = player.Name,
		Asset = player.Asset,
		Volume = player.Volume,
		PlaybackSpeed = player.PlaybackSpeed,
		TimePosition = player.TimePosition,
		PlaybackRegion = player.PlaybackRegion,
		Group = (player:GetAttribute("Group") or SoundConfig.Default.Group) :: string,
		Near = near or bounds.Min,
		Far = far or bounds.Max,
		Rolloff = if emitter then emitter.DistanceAttenuationMode.Name else SoundConfig.Default.Rolloff,
		Acoustics = if emitter then emitter.AcousticSimulationEnabled else false,
	}
end

function Audio.replay(memory: Memory, position: Vector3)
	local player = make(memory, position)
	player:Play()
	cleanUp(player)
end

-- Your ears ring and nothing else is heard for `seconds`; then the ringing fades out as hearing fades back in over
-- `recovery` seconds. Another one meanwhile starts it over.
local ringing: AudioPlayer? = nil
function Audio.deafen(seconds: number, recovery: number)
	Volume.deafen(seconds, recovery)
	if ringing then
		ringing:Destroy()
	end
	local this = Audio.play("EarRinging", nil, { InHead = true, Loop = true }) -- (some takes are shorter than it lasts)
	ringing = this
	task.delay(seconds, function()
		if this and ringing == this and this.Parent then
			Audio.fade(this, recovery)
			ringing = nil
		end
	end)
end

return Audio
