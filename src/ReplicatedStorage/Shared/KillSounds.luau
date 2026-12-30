-- What each kill of a round sounds like (MultiKill plays it): a gun, a bigger one every time, and a ringing note over it that
-- climbs. Each of the five is a handful of recordings, one over the other.
-- The recordings are Pro Sound Effects from the audio library.
local SoundService = game:GetService("SoundService")

local Audio = require(script.Parent:WaitForChild("Audio"))

-- Skip: seconds of silence it starts with. Level: how loud it is played, at a volume of 1 (they are recorded very differently).
type Recording = { Id: number, Level: number, Skip: number? }
local RECORDINGS: { [string]: Recording } = {
	Gun1 = { Id = 117572847641467, Level = 0.65, Skip = 0.03 },
	Gun2 = { Id = 6716389141, Level = 0.7, Skip = 0.05 },
	Gun3 = { Id = 132711300701696, Level = 0.75 },
	Gun4 = { Id = 80013099941453, Level = 0.8 },
	Gun5 = { Id = 6755643387, Level = 0.9, Skip = 0.02 },
	Ring = { Id = 9116768228, Level = 2.5, Skip = 0.1 }, -- a clear note
	Clank = { Id = 9119915230, Level = 0.6, Skip = 0.03 },
	Bell = { Id = 9113804171, Level = 3 },
	Thump = { Id = 9118269934, Level = 1 },
}
local NOTES = { 0.5, 0.5625, 0.667, 0.75, 1 } -- how fast, so how high, the ring is for each kill

-- One recording of a kill: which, how many seconds after it, how loud and how fast
type Layer = { any }
local Kills: { { Layer } } = {}
for kills = 1, 5 do
	local layers: { Layer } = { { `Gun{kills}`, 0, 1, 1 }, { "Clank", 0.02, 0.5 + 0.12 * kills, 1.1 - 0.1 * kills } }
	local first = math.max(kills - 2, 1)
	for step = first, kills do
		table.insert(layers, { "Ring", 0.05 + (step - first) * 0.065, if step == kills then 1 else 0.5, NOTES[step] })
	end
	if kills >= 3 then
		table.insert(layers, { "Thump", 0.03, 0.4 + 0.2 * (kills - 2), 0.5 })
	end
	if kills == 5 then
		table.insert(layers, { "Bell", 0.18, 1, 1 })
	end
	Kills[kills] = layers
end

-- They are kept at hand, so that they come with the kill and not a moment late (as in Audio.keep).
for name, recording in RECORDINGS do
	local holder = Instance.new("AudioPlayer") -- never played, wired to nothing
	holder.Name = `KeptKill{name}`
	holder.Asset = `rbxassetid://{recording.Id}`
	holder.Parent = SoundService
end

local KillSounds = {}

-- The sound of the `kills`th kill (1 to 5), at `volume` times its own. In the head: heard over everything else.
function KillSounds.play(kills: number, volume: number)
	for _, layer in Kills[kills] do
		local recording = RECORDINGS[layer[1]]
		task.delay(layer[2], Audio.play, "Kill", nil, {
			Sound = { Name = `Kill{layer[1]}`, SoundId = `rbxassetid://{recording.Id}`, Volume = 1, PlaybackSpeed = 1, PlaybackRegionsEnabled = false },
			Level = math.min(recording.Level * layer[3] * volume, 3),
			Speed = layer[4],
			Skip = recording.Skip,
			InHead = true,
		} :: any)
	end
end

return KillSounds
