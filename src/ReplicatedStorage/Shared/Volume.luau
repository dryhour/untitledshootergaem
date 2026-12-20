-- The master volume. Every sound plays through one SoundGroup, so the Settings menu can turn them all
-- up or down together. Client only: each player sets their own.
-- Inside it sit two more: Live, with everything that is going on, and Replay, with what the kill cam plays again.
-- Only one of them is heard at a time. Inside Live is the World group, with every sound but the ringing in your
-- ears, so a blast can deafen you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local DEFAULT = 0.5 -- full volume was too loud; players change it in Settings
local RINGING = "EarRinging" -- in Assets.Sounds
local RINGING_SKIP = 3 -- seconds; the recording takes about this long to build up
local RINGING_VOLUME = 3 -- times its own Volume

local Volume = {}

local master: SoundGroup? = nil
local live: SoundGroup? = nil
local world: SoundGroup? = nil
local replay: SoundGroup? = nil
local replaying = false -- inside Volume.inReplay
local ringing: Sound? = nil
local deafenings = 0 -- counts them, so a newer one takes over from an older one

-- The group the Settings slider turns up and down. Sounds go in Volume.group() instead.
function Volume.master(): SoundGroup
	local group = master
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = "Master"
		group.Volume = DEFAULT
		group.Parent = SoundService
		master = group
	end
	return group
end

local function inside(name: string, parent: SoundGroup, volume: number): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = volume
	group.Parent = parent
	return group
end

local function liveGroup(): SoundGroup
	local group = live or inside("Live", Volume.master(), 1)
	live = group
	return group
end

local function replayGroup(): SoundGroup
	local group = replay or inside("Replay", Volume.master(), 0)
	replay = group
	return group
end

-- A kill cam starts or ends: while it plays, only its own sounds are heard.
function Volume.setReplay(on: boolean)
	liveGroup().Volume = if on then 0 else 1
	replayGroup().Volume = if on then 1 else 0
end

-- Calls `play`, with every sound it makes going to the replay. It must not wait.
function Volume.inReplay(play: () -> ())
	replaying = true
	local ok, problem = pcall(play)
	replaying = false
	if not ok then
		warn(`Replayed sound: {problem}`)
	end
end

function Volume.isReplay(): boolean
	return replaying
end

-- The SoundGroup every sound goes through. Give it to a Sound before playing it (sound.SoundGroup);
-- SettingsController also puts any sound that has no group into it.
function Volume.group(): SoundGroup
	if replaying then
		return replayGroup()
	end
	local group = world or inside("World", liveGroup(), 1)
	world = group
	return group
end

-- Your ears ring and nothing else is heard for `seconds`; then the ringing fades out as hearing fades
-- back in over `recovery` seconds. Another one meanwhile starts it over.
function Volume.deafen(seconds: number, recovery: number)
	deafenings += 1
	local this = deafenings
	local group = Volume.group()
	TweenService:Create(group, TweenInfo.new(0), { Volume = 0 }):Play() -- takes over from a recovery still going
	group.Volume = 0

	if ringing then
		ringing:Destroy()
		ringing = nil
	end
	local source = ReplicatedStorage.Assets.Sounds:FindFirstChild(RINGING) :: Sound?
	local sound = if source then source:Clone() else nil
	if sound then
		sound.SoundGroup = liveGroup()
		sound.Parent = SoundService -- not in the world, so it is in your head
		sound.Volume *= RINGING_VOLUME
		sound.TimePosition = RINGING_SKIP
		sound:Play()
		ringing = sound
	end

	task.delay(seconds, function()
		if deafenings ~= this then
			return
		end
		local fade = TweenInfo.new(recovery, Enum.EasingStyle.Linear)
		TweenService:Create(group, fade, { Volume = 1 }):Play()
		if sound then
			TweenService:Create(sound, fade, { Volume = 0 }):Play()
		end
		task.wait(recovery)
		if deafenings == this and sound then
			sound:Destroy()
			ringing = nil
		end
	end)
end

return Volume
