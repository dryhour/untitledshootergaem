-- What each kill of a round sounds like (MultiKill plays it): a few sets to choose from, one after another in Sets. Each has
-- five kills, and each of those is a handful of recordings, one over the other. To make another one the game's, change DEFAULT; the
-- buttons in the ability test (KillSoundTest) go through them all.
-- The recordings are Pro Sound Effects from the audio library.
local SoundService = game:GetService("SoundService")

local Audio = require(script.Parent:WaitForChild("Audio"))

local DEFAULT = "METAL"

-- Skip: seconds of silence it starts with. Level: how loud it is played, at a volume of 1 (they are recorded very differently).
type Recording = { Id: number, Level: number, Skip: number? }
local RECORDINGS: { [string]: Recording } = {
	-- guns, each bigger than the one before
	Gun1 = { Id = 117572847641467, Level = 0.65, Skip = 0.03 },
	Gun2 = { Id = 6716389141, Level = 0.7, Skip = 0.05 },
	Gun3 = { Id = 132711300701696, Level = 0.75 },
	Gun4 = { Id = 80013099941453, Level = 0.8 },
	Gun5 = { Id = 6755643387, Level = 0.9, Skip = 0.02 },
	Retort = { Id = 9114725315, Level = 0.95, Skip = 0.03 }, -- rolls on for a while
	-- metal
	Ring = { Id = 9116768228, Level = 2.5, Skip = 0.1 }, -- a clear note
	Clank = { Id = 9119915230, Level = 0.6, Skip = 0.03 },
	Bell = { Id = 9113804171, Level = 3 },
	-- deep hits, as in a trailer
	Hit1 = { Id = 9125484709, Level = 1.5, Skip = 0.03 },
	Hit2 = { Id = 9125484367, Level = 1.5, Skip = 0.05 },
	Hit3 = { Id = 9125484743, Level = 1.3, Skip = 0.03 },
	Hit4 = { Id = 9125404320, Level = 2, Skip = 0.06 },
	Sub = { Id = 9119661508, Level = 1.5, Skip = 0.18 },
	Thump = { Id = 9118269934, Level = 1 },
	-- blades
	Sword1 = { Id = 9119746592, Level = 1.2, Skip = 0.08 },
	Sword2 = { Id = 9119746751, Level = 1.2, Skip = 0.06 },
	Impact = { Id = 9119747120, Level = 1.6 },
	Shield = { Id = 9119072674, Level = 1.6, Skip = 0.03 },
	Gong = { Id = 9114630421, Level = 2.6, Skip = 0.04 },
	-- a counter bell, and an electronic note
	Ding = { Id = 9125485591, Level = 1.5, Skip = 0.2 },
	Blip = { Id = 9125531509, Level = 1.5, Skip = 0.24 },
	Synth = { Id = 9119802640, Level = 1.2, Skip = 0.24 },
	-- drums
	Tom = { Id = 9125514525, Level = 1.5, Skip = 0.06 },
	Hollow = { Id = 9114189982, Level = 1.4 },
}

-- One recording of a kill: which, how many seconds after it, how loud and how fast (so how high)
type Layer = { any }
type Set = { Name: string, Kills: { { Layer } } }

-- `count` of one recording, one after another, the last one louder.
local function run(name: string, count: number, every: number, volume: number, speeds: { number }): { Layer }
	local layers = {}
	for index = 1, count do
		local last = index == count
		table.insert(layers, { name, (index - 1) * every, if last then volume else volume * 0.6, speeds[math.min(index, #speeds)] })
	end
	return layers
end

local function with(layers: { Layer }, ...: Layer): { Layer }
	for _, layer in { ... } do
		table.insert(layers, layer)
	end
	return layers
end

local SCALE = { 1, 1.125, 1.25, 1.5, 2 } -- do re mi so, and do again
local LOWER = { 0.75, 0.8, 0.85, 0.9, 1 }

local Sets: { Set } = {
	{
		Name = "BOOM", -- a crack and a deep hit, deeper and longer with every kill
		Kills = {
			{ { "Gun1", 0, 0.7, 1 }, { "Hit1", 0, 0.8, 1.25 } },
			{ { "Gun2", 0, 0.7, 1 }, { "Hit1", 0, 1, 1.05 }, { "Thump", 0.02, 0.6, 0.8 } },
			{ { "Gun3", 0, 0.7, 1 }, { "Hit2", 0, 1, 1 }, { "Thump", 0.02, 0.8, 0.6 }, { "Sub", 0.03, 0.4, 1.2 } },
			{ { "Gun4", 0, 0.7, 1 }, { "Hit3", 0, 1, 0.95 }, { "Hit4", 0.1, 0.7, 1 }, { "Sub", 0.03, 0.6, 1 } },
			{ { "Gun5", 0, 0.8, 1 }, { "Hit3", 0, 1, 0.8 }, { "Hit4", 0.12, 1, 0.8 }, { "Hit2", 0.26, 0.9, 0.7 }, { "Sub", 0.05, 0.9, 0.8 } },
		},
	},
	{
		Name = "GUNS", -- as many shots as kills, in a burst that ends on a bigger gun
		Kills = {
			{ { "Gun1", 0, 1.1, 1 } },
			with(run("Gun1", 1, 0, 0.6, { 1.1 }), { "Gun2", 0.09, 1.1, 1 }),
			with(run("Gun1", 2, 0.075, 0.6, { 1.1, 1.05 }), { "Gun3", 0.15, 1.1, 1 }),
			with(run("Gun1", 3, 0.07, 0.6, { 1.15, 1.1, 1.05 }), { "Gun4", 0.21, 1.2, 1 }),
			with(run("Gun1", 4, 0.065, 0.6, { 1.2, 1.15, 1.1, 1.05 }), { "Gun5", 0.26, 1.2, 0.9 }, { "Retort", 0.26, 0.8, 0.85 }),
		},
	},
	{
		Name = "BLADES", -- steel on steel, and a gong for the fifth
		Kills = {
			{ { "Sword1", 0, 1, 1 }, { "Impact", 0.01, 0.6, 1.1 } },
			{ { "Sword2", 0, 1, 1 }, { "Impact", 0.06, 0.8, 1 } },
			{ { "Sword1", 0, 0.8, 1.1 }, { "Sword2", 0.08, 1, 1 }, { "Shield", 0.08, 0.6, 1.1 } },
			{ { "Sword2", 0, 0.8, 1.1 }, { "Sword1", 0.07, 0.9, 1 }, { "Shield", 0.15, 0.9, 0.95 }, { "Impact", 0.15, 0.9, 0.9 } },
			{ { "Sword1", 0, 0.8, 1.15 }, { "Sword2", 0.07, 0.9, 1.05 }, { "Shield", 0.16, 1, 0.8 }, { "Gong", 0.16, 1, 0.9 }, { "Thump", 0.16, 0.9, 0.6 } },
		},
	},
	{
		Name = "BELLS", -- a bell that climbs a note with every kill, over the gun
		Kills = {
			{ { "Gun1", 0, 0.7, 1 }, { "Ding", 0.02, 1, SCALE[1] } },
			{ { "Gun2", 0, 0.7, 1 }, { "Ding", 0.02, 0.6, SCALE[1] }, { "Ding", 0.1, 1, SCALE[2] } },
			{ { "Gun3", 0, 0.7, 1 }, { "Ding", 0.02, 0.6, SCALE[2] }, { "Ding", 0.1, 1, SCALE[3] } },
			{ { "Gun4", 0, 0.7, 1 }, { "Ding", 0.02, 0.6, SCALE[3] }, { "Ding", 0.1, 1, SCALE[4] } },
			with(run("Ding", 5, 0.075, 1, SCALE), { "Gun5", 0, 0.8, 1 }, { "Sub", 0.3, 0.6, 1 }),
		},
	},
	{
		Name = "ARCADE", -- electronic notes, as many as kills
		Kills = {
			{ { "Thump", 0, 0.5, 1 }, { "Blip", 0, 1, SCALE[1] } },
			with(run("Blip", 2, 0.08, 1, SCALE), { "Thump", 0, 0.6, 0.9 }),
			with(run("Blip", 3, 0.075, 1, SCALE), { "Thump", 0, 0.7, 0.8 }),
			with(run("Blip", 4, 0.07, 1, SCALE), { "Thump", 0, 0.8, 0.7 }),
			with(run("Blip", 5, 0.07, 1, SCALE), { "Thump", 0, 0.9, 0.6 }, { "Synth", 0.28, 0.8, 1 }),
		},
	},
	{
		Name = "DRUMS", -- as many beats as kills
		Kills = {
			{ { "Tom", 0, 1, 1 }, { "Hollow", 0, 0.5, 1 } },
			with(run("Tom", 2, 0.12, 1, { 1.15, 0.95 }), { "Hollow", 0.12, 0.6, 0.9 }),
			with(run("Tom", 3, 0.1, 1, { 1.2, 1.05, 0.9 }), { "Hollow", 0.2, 0.8, 0.8 }),
			with(run("Tom", 4, 0.09, 1, { 1.3, 1.15, 1, 0.85 }), { "Hollow", 0.27, 0.9, 0.7 }, { "Sub", 0.27, 0.5, 1 }),
			with(run("Tom", 5, 0.08, 1, { 1.4, 1.25, 1.1, 0.95, 0.75 }), { "Hollow", 0.32, 1, 0.6 }, { "Sub", 0.32, 0.8, 0.9 }, { "Gong", 0.32, 0.9, 0.8 }),
		},
	},
	{
		Name = "METAL", -- the first ones: a gun and a ringing note that climbs
		Kills = {},
	},
}
for kills = 1, 5 do
	local layers: { Layer } = { { `Gun{kills}`, 0, 1, 1 }, { "Clank", 0.02, 0.5 + 0.12 * kills, 1.1 - 0.1 * kills } }
	local first = math.max(kills - 2, 1)
	for step = first, kills do
		table.insert(layers, { "Ring", 0.05 + (step - first) * 0.065, if step == kills then 1 else 0.5, ({ 0.5, 0.5625, 0.667, 0.75, 1 })[step] })
	end
	if kills >= 3 then
		table.insert(layers, { "Thump", 0.03, 0.4 + 0.2 * (kills - 2), 0.5 })
	end
	if kills == 5 then
		table.insert(layers, { "Bell", 0.18, 1, 1 })
	end
	Sets[#Sets].Kills[kills] = layers
end

local KillSounds = { Sets = Sets, Recordings = RECORDINGS }

local current: Set = Sets[1]
local held: { [string]: boolean } = {}

-- Has a set's recordings at hand, so that they come with the kill and not a moment late (as in Audio.keep).
local function keep(set: Set)
	for _, layers in set.Kills do
		for _, layer in layers do
			local name = layer[1]
			if not held[name] then
				held[name] = true
				local holder = Instance.new("AudioPlayer") -- never played, wired to nothing
				holder.Name = `KeptKill{name}`
				holder.Asset = `rbxassetid://{RECORDINGS[name].Id}`
				holder.Parent = SoundService
			end
		end
	end
end

-- All of them, to go through (KillSoundTest). Otherwise only the one that is on is.
function KillSounds.keepAll()
	for _, set in Sets do
		keep(set)
	end
end

function KillSounds.current(): string
	return current.Name
end

-- Which set the kills sound like from now on.
function KillSounds.choose(name: string)
	for _, set in Sets do
		if set.Name == name then
			current = set
			keep(set)
			return
		end
	end
end
KillSounds.choose(DEFAULT)

-- The sound of the `kills`th kill (1 to 5), at `volume` times its own. In the head: heard over everything else.
function KillSounds.play(kills: number, volume: number)
	for _, layer in current.Kills[kills] do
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
