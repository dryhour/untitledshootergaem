-- How loud everything is: the player's own volumes (Settings), a kill cam taking over, and a blast deafening you.
-- SoundGroups do nothing to AudioPlayers, so the groups are AudioFaders, wired one into the next:
--   Music, SFX, Ambient, UI -> World -> Live -> Master -> the speakers
--   Music, SFX, Ambient, UI -> Replay ---------^
-- Live has everything that is going on and Replay what the kill cam plays again: only one is heard at a time. World is
-- all of Live but the ringing in your ears (Ears), so a blast can deafen you.
-- Sounds in the world get to their group through the air: their AudioEmitter is only heard by the group's own
-- AudioListener, at the camera. Client only, but for Volume.air.
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Acoustics = require(script.Parent:WaitForChild("Acoustics"))

local Volume = {}

-- What Settings has a slider for: Master is over all the others. These are what they are until the player changes them.
Volume.Defaults = { Master = 0.5, Music = 1, SFX = 1, Ambient = 1, UI = 1 } -- (full volume was too loud)
local GROUPS = { "Music", "SFX", "Ambient", "UI" }

type Scene = { name: string, fader: AudioFader, groups: { [string]: AudioFader } }
local levels: { [string]: number } = table.clone(Volume.Defaults)
local muted = false
local replaying = false -- inside Volume.inReplay
local replayOn = false
local deafenings = 0 -- counts them, so a newer one takes over from an older one

local home: Folder
local master: AudioFader
local live: AudioFader
local ears: AudioFader
local world: Scene
local replay: Scene
local legacy: SoundGroup
local listeners: { [string]: AudioListener } = {}

local function wire(from: Instance, to: Instance)
	local new = Instance.new("Wire")
	new.SourceInstance = from
	new.TargetInstance = to
	new.Parent = from
end

local function fader(name: string, into: Instance): AudioFader
	local new = Instance.new("AudioFader")
	new.Name = name
	new.Parent = home
	wire(new, into)
	return new
end

local function scene(name: string, into: Instance): Scene
	local main = fader(name, into)
	local groups = {}
	for _, group in GROUPS do
		groups[group] = fader(name .. group, main)
	end
	return { name = name, fader = main, groups = groups }
end

local function refresh()
	master.Volume = if muted then 0 else levels.Master
	for _, group in GROUPS do
		world.groups[group].Volume = levels[group]
		replay.groups[group].Volume = levels[group]
	end
	ears.Volume = levels.SFX
	live.Volume = if replayOn then 0 else 1
	replay.fader.Volume = if replayOn then 1 else 0
	legacy.Volume = master.Volume * live.Volume * world.fader.Volume * levels.SFX
end

-- The listener that hears this group in this scene, made when something first needs it.
local function listen(of: Scene, group: string)
	local name = of.name .. group
	if listeners[name] then
		return
	end
	local listener = Instance.new("AudioListener")
	listener.Name = name
	listener.AudioInteractionGroup = name
	Acoustics.listener(listener)
	listener.Parent = workspace.CurrentCamera -- it hears from where it is
	wire(listener, of.groups[group])
	listeners[name] = listener
end

local function build()
	if home then
		return
	end
	home = Instance.new("Folder")
	home.Name = "Mixer"
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = home
	master = fader("Master", output)
	live = fader("Live", master)
	ears = fader("Ears", live)
	world = scene("World", live)
	replay = scene("Replay", master)
	legacy = Instance.new("SoundGroup")
	legacy.Name = "RobloxSounds"
	legacy.Parent = home
	world.fader:GetPropertyChangedSignal("Volume"):Connect(refresh)
	refresh()
	-- sounds the server starts are heard by these, so they have to be there from the start
	listen(world, "SFX")
	listen(world, "Ambient")
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		for _, listener in listeners do
			listener.Parent = workspace.CurrentCamera
		end
	end)
	home.Parent = SoundService
end

-- Client: makes the mixer. Anything that needs it does too, but what the server plays is only heard once it is there.
function Volume.start()
	build()
end

-- One of the player's volumes, 0 to 1: "Master" or one of the groups.
function Volume.get(name: string): number
	return levels[name]
end

function Volume.set(name: string, level: number)
	assert(levels[name], name)
	build()
	levels[name] = math.clamp(level, 0, 1)
	refresh()
end

-- Silences everything, whatever the volumes are (the game's window isn't in front).
function Volume.mute(on: boolean)
	build()
	muted = on
	refresh()
end

-- A kill cam starts or ends: while it plays, only its own sounds are heard.
function Volume.setReplay(on: boolean)
	build()
	replayOn = on
	refresh()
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

-- What a sound from nowhere in particular is wired into. `inHead`: still heard while deafened.
function Volume.input(group: string, inHead: boolean?): AudioFader
	build()
	if inHead then
		return ears
	end
	return (if replaying then replay else world).groups[group]
end

-- The AudioInteractionGroup for the emitter of a sound in the world. The server can use it too: everyone hears it live.
function Volume.air(group: string): string
	if RunService:IsClient() then
		build()
		local of = if replaying then replay else world
		listen(of, group)
		return of.name .. group
	end
	return "World" .. group
end

-- For the few Sounds that Roblox's own scripts make (falling, swimming): as loud as SFX.
function Volume.robloxSounds(): SoundGroup
	build()
	return legacy
end

-- Nothing else is heard for `seconds`; then hearing fades back in over `recovery` seconds. Another one meanwhile
-- starts it over. Audio.deafen also makes the ears ring.
function Volume.deafen(seconds: number, recovery: number)
	build()
	deafenings += 1
	local this = deafenings
	TweenService:Create(world.fader, TweenInfo.new(0), { Volume = 0 }):Play() -- takes over from a recovery still going
	world.fader.Volume = 0
	task.delay(seconds, function()
		if deafenings == this then
			TweenService:Create(world.fader, TweenInfo.new(recovery, Enum.EasingStyle.Linear), { Volume = 1 }):Play()
		end
	end)
end

-- Everything but what is in our head is turned down to `level` for `seconds`, and back up over `recovery` seconds, for one sound
-- to be heard over it (MultiKill). Not while a blast has us deafened: that is quieter still, and goes on.
function Volume.duck(level: number, seconds: number, recovery: number)
	build()
	if world.fader.Volume < level - 0.01 then
		return
	end
	deafenings += 1
	local this = deafenings
	TweenService:Create(world.fader, TweenInfo.new(0.03, Enum.EasingStyle.Linear), { Volume = level }):Play()
	task.delay(seconds, function()
		if deafenings == this then
			TweenService:Create(world.fader, TweenInfo.new(recovery, Enum.EasingStyle.Linear), { Volume = 1 }):Play()
		end
	end)
end

return Volume
