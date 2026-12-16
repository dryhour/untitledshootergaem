-- The master volume. Every sound plays through one SoundGroup, so the Settings menu can turn them all
-- up or down together. Client only: each player sets their own.
-- Inside it sits the World group, with every sound but the ringing in your ears, so a blast can deafen you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local DEFAULT = 0.5 -- full volume was too loud; players change it in Settings
local RINGING = "EarRinging" -- in Assets.Sounds
local RINGING_SKIP = 3 -- seconds; the recording takes about this long to build up
local RINGING_VOLUME = 3 -- times its own Volume

local Volume = {}

local master: SoundGroup? = nil
local world: SoundGroup? = nil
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

-- The SoundGroup every sound goes through. Give it to a Sound before playing it (sound.SoundGroup);
-- SettingsController also puts any sound that has no group into it.
function Volume.group(): SoundGroup
	local group = world
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = "World"
		group.Volume = 1
		group.Parent = Volume.master()
		world = group
	end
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
		sound.SoundGroup = Volume.master()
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
