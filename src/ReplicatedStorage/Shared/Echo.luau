-- Makes shots echo to suit where they are fired: dry out in the open, ringing between walls and
-- most of all under a roof. Client only.
local Volume = require(script.Parent:WaitForChild("Volume"))

local REACH = 80 -- studs; walls further off than this don't count

-- From barely enclosed to a closed room. `Enclosed` is how much (0 to 1, see Echo.enclosed) it takes
-- to get that echo; below the first one there is none. Wet is how loud the echo is (decibels),
-- Decay how long it rings (seconds).
local LEVELS = {
	{ Enclosed = 0.12, Wet = -20, Decay = 1.0 },
	{ Enclosed = 0.25, Wet = -14, Decay = 1.3 },
	{ Enclosed = 0.4, Wet = -9, Decay = 1.6 },
	{ Enclosed = 0.6, Wet = -5, Decay = 2.0 },
}

-- All round, slightly up and steeply up, and one straight up
local DIRECTIONS = { Vector3.yAxis }
for i = 1, 8 do
	local turn = CFrame.Angles(0, i * math.pi / 4, 0)
	table.insert(DIRECTIONS, turn:VectorToWorldSpace(Vector3.new(0, 0.1, -1).Unit))
	if i % 2 == 0 then
		table.insert(DIRECTIONS, turn:VectorToWorldSpace(Vector3.new(0, 1, -1).Unit))
	end
end

local Echo = {}

-- How enclosed a place is: 0 with nothing around, toward 1 the closer the walls and roof are.
function Echo.enclosed(position: Vector3, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local total = 0
	for _, direction in DIRECTIONS do
		local hit = workspace:Raycast(position, direction * REACH, params)
		if hit then
			total += 1 - hit.Distance / REACH
		end
	end
	return total / #DIRECTIONS
end

-- Each level is one SoundGroup that every shot of that level goes through, so an echo carries on
-- after the sound that made it has stopped. They sit inside Volume.group(),
-- with others for the kill cam's.
local groups: { [SoundGroup]: { [number]: SoundGroup } } = {}
local function groupFor(level: number): SoundGroup
	local parent = Volume.group()
	local made = groups[parent] or {}
	groups[parent] = made
	local group = made[level]
	if not group then
		local settings = LEVELS[level]
		group = Instance.new("SoundGroup")
		group.Name = "Echo" .. level
		group.Volume = 1
		local reverb = Instance.new("ReverbSoundEffect")
		reverb.DryLevel = 0 -- the shot itself stays as loud as it was
		reverb.WetLevel = settings.Wet
		reverb.DecayTime = settings.Decay
		reverb.Parent = group
		group.Parent = parent
		made[level] = group
	end
	return group
end

-- Gives `sound` the echo of a shot fired at `position`.
function Echo.apply(sound: Sound, position: Vector3, ignore: { Instance })
	local enclosed = Echo.enclosed(position, ignore)
	local level = 0
	for i, settings in LEVELS do
		if enclosed >= settings.Enclosed then
			level = i
		end
	end
	sound.SoundGroup = if level > 0 then groupFor(level) else Volume.group()
end

return Echo
