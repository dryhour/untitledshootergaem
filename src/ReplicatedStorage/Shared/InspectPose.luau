-- Looking over the weapon in our own hands (T): how far it is moved and turned from where it is held, at every moment.
-- GunController and KnifeController each keep an Inspector and add what step() gives. Only we see it, and anything else
-- done with the weapon stops it.
local InspectPose = {}

-- { right, up, back (studs), pitch, yaw, roll (degrees) }, as a KnifeSwing pose: on top of how it is held.
-- Guns have a seventh: how far the left hand has let go (0 to 1).
export type Offset = { number }
type Key = { at: number, pose: Offset }
-- Something the knife does by itself while the hand stays: from `at`, for `time` seconds, it turns `turns` times round
-- (whole ones; below 0 the other way) about `axis` through `pivot`, both in the knife's space. With a `height` it is
-- thrown up that many studs and caught; without, it goes round a finger.
type Trick = { at: number, time: number, turns: number, axis: Vector3, pivot: Vector3, height: number? }
-- Settles: it comes to rest at each place where it turns back, rather than swinging a little past.
-- WhipAt: when it spins as it does being drawn (KnifeSwing.spin).
-- Sounds: what is heard of the hand moving on it. The tricks and the whip bring their own (soundsOf).
type Look = { Path: { Key }, Tricks: { Trick }?, Settles: boolean?, WhipAt: number?, Sounds: { Heard }? }
-- A sound (SoundConfig) at that many seconds in, `volume` times as loud and `speed` times as fast.
export type Heard = { at: number, name: string, volume: number?, speed: number? }
export type Inspector = { look: Look, startedAt: number?, stoppedAt: number?, sounds: { Heard }, heard: number }

local STILL: Offset = { 0, 0, 0, 0, 0, 0, 0 }
local STOP_TIME = 0.14 -- seconds it takes to go back to normal when something stops it

local FLAT = Vector3.zAxis -- turning in the plane of the blade
local ALONG = Vector3.xAxis -- rolling about its length

InspectPose.Looks = {
	-- its left side, muzzle up and to the left; over to its right side, in one hand; and back
	Gun = {
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.45, pose = { -0.3, 0.16, -0.1, 14, 52, -16, 0 } },
			{ at = 1.35, pose = { -0.32, 0.18, -0.1, 18, 60, -22, 0 } },
			{ at = 1.95, pose = { -0.25, 0.32, -0.3, 10, -62, 12, 1 } },
			{ at = 2.85, pose = { -0.27, 0.34, -0.3, 14, -70, 18, 1 } },
			{ at = 3.4, pose = STILL },
		},
	},
	-- the same, closer
	Sidearm = {
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.45, pose = { -0.38, 0.28, 0.22, 10, 50, -13, 0 } },
			{ at = 1.35, pose = { -0.4, 0.3, 0.25, 14, 56, -18, 0 } },
			{ at = 1.95, pose = { -0.38, 0.32, 0.28, 12, -57, 18, 1 } },
			{ at = 2.85, pose = { -0.4, 0.34, 0.3, 16, -64, 24, 1 } },
			{ at = 3.4, pose = STILL },
		},
	},
	-- knives, by their name in KnifeConfig
	-- one side; thrown up end over end and caught by the handle; the other side
	Default = {
		Settles = true,
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.4, pose = { -0.34, 0.24, 0.1, -25, 50, 0 } },
			{ at = 1, pose = { -0.36, 0.27, 0.1, -29, 58, -6 } },
			{ at = 1.22, pose = { -0.36, 0, 0.05, -14, 40, 0 } }, -- dips, to throw it
			{ at = 1.36, pose = { -0.36, 0.16, 0, -5, 38, 0 } },
			{ at = 1.7, pose = { -0.36, 0.1, 0, -8, 38, 0 } },
			{ at = 2.02, pose = { -0.36, 0.12, 0, -8, 38, 0 } },
			{ at = 2.14, pose = { -0.36, 0.02, 0.05, -16, 38, 0 } }, -- gives as it lands
			{ at = 2.55, pose = { -0.38, 0.25, 0.1, -25, -98, 0 } },
			{ at = 3.2, pose = { -0.4, 0.27, 0.1, -30, -106, 8 } },
			{ at = 3.7, pose = STILL },
		},
		Tricks = {
			{ at = 1.36, time = 0.66, turns = 1, axis = FLAT, pivot = Vector3.new(-0.2, 0, 0), height = 0.75 },
		},
	},
	-- twice round the finger; one side, then the other; and once round the other way
	Skeleton = {
		Settles = true,
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.35, pose = { -0.34, 0.44, 0.02, -6, 60, 0 } },
			{ at = 1.2, pose = { -0.36, 0.46, 0.02, -12, 66, 0 } },
			{ at = 1.5, pose = { -0.38, 0.32, 0.12, -34, 62, -12 } },
			{ at = 1.95, pose = { -0.4, 0.33, 0.14, -38, 66, -16 } },
			{ at = 2.4, pose = { -0.38, 0.3, 0.1, -26, -98, 0 } },
			{ at = 2.95, pose = { -0.4, 0.32, 0.1, -30, -104, 6 } },
			{ at = 3.3, pose = { -0.34, 0.42, 0.02, -6, 30, 0 } },
			{ at = 3.85, pose = { -0.34, 0.4, 0.02, -6, 34, 0 } },
			{ at = 4.25, pose = STILL },
		},
		Tricks = {
			{ at = 0.35, time = 0.85, turns = 2, axis = FLAT, pivot = Vector3.new(0.2, 0, 0) },
			{ at = 3.25, time = 0.6, turns = -1, axis = FLAT, pivot = Vector3.new(0.2, 0, 0) },
		},
	},
	-- in the open palm; thrown up, rolling, and caught; the back of the fist; and a jab
	["T-Dagger"] = {
		Settles = true,
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.45, pose = { -0.34, 0.26, 0.1, 56, 30, -84 } },
			{ at = 1.05, pose = { -0.36, 0.29, 0.12, 60, 36, -94 } },
			{ at = 1.25, pose = { -0.35, 0.04, 0.08, 50, 28, -88 } }, -- dips, to throw it
			{ at = 1.39, pose = { -0.35, 0.2, 0.04, 60, 28, -88 } },
			{ at = 2.05, pose = { -0.35, 0.16, 0.04, 58, 28, -88 } },
			{ at = 2.17, pose = { -0.35, 0.03, 0.08, 50, 28, -88 } }, -- gives as it lands
			{ at = 2.65, pose = { -0.36, 0.27, 0.1, 40, 42, 82 } },
			{ at = 3.2, pose = { -0.37, 0.29, 0.12, 43, 47, 92 } },
			{ at = 3.5, pose = { -0.12, 0.08, 0.2, 4, 4, 10 } },
			{ at = 3.62, pose = { -0.14, 0.1, -0.35, 2, 2, 0 } },
			{ at = 3.95, pose = STILL },
		},
		Tricks = {
			{ at = 1.39, time = 0.66, turns = 2, axis = ALONG, pivot = Vector3.zero, height = 0.7 },
		},
		Sounds = {
			{ at = 3.54, name = "KnifeSpin", volume = 1.3, speed = 0.85 }, -- the jab
		},
	},
	-- (the hand would hide its other side: it is tipped over instead)
	Karambit = {
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.4, pose = { -0.36, 0.28, 0.05, 10, 30, 20 } },
			{ at = 1.2, pose = { -0.36, 0.3, 0.05, 14, 36, 26 } },
			{ at = 1.75, pose = { -0.4, 0.32, 0.05, 26, 64, -15 } },
			{ at = 2.5, pose = { -0.4, 0.34, 0.05, 30, 70, -20 } },
			{ at = 3.1, pose = STILL },
		},
		WhipAt = 2.45,
	},
} :: { [string]: Look }

-- All there is to hear of one, in order: its own, and for each trick the flick that sends it off, a swish every time
-- round and the hand closing on it at the end.
local function soundsOf(look: Look): { Heard }
	local sounds: { Heard } = table.clone(look.Sounds or {} :: { Heard })
	local function add(at: number, name: string, volume: number?, speed: number?)
		table.insert(sounds, { at = at, name = name, volume = volume, speed = speed })
	end
	for _, trick in look.Tricks or {} :: { Trick } do
		local turns = math.abs(trick.turns)
		add(trick.at, "KnifeFlick")
		for turn = 1, turns do
			local round = (turn - 0.5) / turns -- as it is half way round
			if not trick.height then -- it eases in and out (InspectPose.trick), so not evenly: when it has got that far
				round = 0.5 - math.sin(math.asin(1 - 2 * round) / 3)
			end
			add(trick.at + trick.time * round, "KnifeSpin", nil, 1 + 0.06 * (turn - 1))
		end
		if trick.height then
			add(trick.at + trick.time, "KnifeCatch")
		else -- round a finger: it only comes to rest in the hand
			add(trick.at + trick.time * 0.95, "KnifeCatch", 0.55, 1.15)
		end
	end
	local whipAt = look.WhipAt
	if whipAt then -- (KnifeSwing.spin: the wrist cocks back, whips, and it flies on round)
		add(whipAt + 0.12, "KnifeFlick")
		add(whipAt + 0.25, "KnifeSpin", 1.2)
		add(whipAt + 0.58, "KnifeCatch", 0.7, 1.1)
	end
	table.sort(sounds, function(a, b)
		return a.at < b.at
	end)
	return sounds
end

function InspectPose.new(name: string): Inspector
	local look = InspectPose.Looks[name] or InspectPose.Looks.Default
	return { look = look, startedAt = nil, stoppedAt = nil, sounds = soundsOf(look), heard = 0 }
end

function InspectPose.start(inspector: Inspector)
	if not inspector.startedAt then
		inspector.startedAt = os.clock()
		inspector.heard = 0
	end
end

function InspectPose.stop(inspector: Inspector)
	if inspector.startedAt and not inspector.stoppedAt then
		inspector.stoppedAt = os.clock()
	end
end

-- How many seconds in it is, and how much of it there is still to see (1, and less as it is being stopped).
local function progress(inspector: Inspector): (number?, number)
	local startedAt, stoppedAt = inspector.startedAt, inspector.stoppedAt
	if not startedAt then
		return nil, 0
	end
	local path = inspector.look.Path
	local now = os.clock()
	local elapsed = (stoppedAt or now) - startedAt -- it stays where it was stopped, and fades
	local share = if stoppedAt then 1 - (now - stoppedAt) / STOP_TIME else 1
	if share <= 0 or elapsed >= path[#path].at then
		return nil, 0
	end
	return elapsed, share
end

-- How fast something is going at a place, from how fast it comes and goes: not at all where it turns back.
local function settled(coming: number, going: number): number
	return if coming * going <= 0 then 0 else 2 * coming * going / (coming + going)
end

-- How it is moved now, and how many seconds in it is; nil when it isn't being looked over. A curve through the path's
-- places (as KnifeSwing.step), still at both ends.
function InspectPose.step(inspector: Inspector): (Offset?, number)
	local elapsed, share = progress(inspector)
	if not elapsed then
		inspector.startedAt, inspector.stoppedAt = nil, nil
		return nil, 0
	end
	local path = inspector.look.Path
	local index = 2
	while elapsed > path[index].at do
		index += 1
	end
	local from, to = path[index - 1], path[index]
	local before, after = path[index - 2], path[index + 1]
	local span = to.at - from.at
	local x = (elapsed - from.at) / span
	local x2, x3 = x * x, x * x * x
	local result = {}
	for i = 1, #path[2].pose do
		local v1, v2 = 0, 0
		if inspector.look.Settles then
			local speed = (to.pose[i] - from.pose[i]) / span
			v1 = if before then settled((from.pose[i] - before.pose[i]) / (from.at - before.at), speed) else 0
			v2 = if after then settled(speed, (after.pose[i] - to.pose[i]) / (after.at - to.at)) else 0
		else
			v1 = if before then (to.pose[i] - before.pose[i]) / (to.at - before.at) else 0
			v2 = if after then (after.pose[i] - from.pose[i]) / (after.at - from.at) else 0
		end
		result[i] = share
			* ((2 * x3 - 3 * x2 + 1) * from.pose[i] + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * to.pose[i] + (x3 - x2) * span * v2)
	end
	return result, elapsed
end

-- What there is to hear of it since the last time this was asked; nothing more once it is being stopped.
function InspectPose.listen(inspector: Inspector): { Heard }
	local elapsed = progress(inspector)
	local due = {}
	if elapsed and not inspector.stoppedAt then
		local sounds = inspector.sounds
		while inspector.heard < #sounds and sounds[inspector.heard + 1].at <= elapsed do
			inspector.heard += 1
			table.insert(due, sounds[inspector.heard])
		end
	end
	return due
end

-- The knife (in camera space) and the hand on it (in the knife's), with whatever trick it is doing by now. `scale`: how
-- big it is drawn.
function InspectPose.trick(inspector: Inspector, knife: CFrame, hand: CFrame, scale: number): (CFrame, CFrame)
	local elapsed, share = progress(inspector)
	if not elapsed then
		return knife, hand
	end
	for _, trick in inspector.look.Tricks or {} do
		local x = (elapsed - trick.at) / trick.time
		if x <= 0 or x >= 1 then
			continue
		end
		local height = trick.height
		local turned = if height then x else x * x * (3 - 2 * x) -- in the air it goes round evenly
		local angle = (trick.turns * turned * 2 * math.pi + math.pi) % (2 * math.pi) - math.pi -- the short way back if it is stopped
		local pivot = CFrame.new(trick.pivot * scale)
		local moved = CFrame.new(0, 4 * (height or 0) * x * (1 - x) * share, 0)
			* knife
			* pivot
			* CFrame.fromAxisAngle(trick.axis, angle * share)
			* pivot:Inverse()
		return moved, moved:Inverse() * knife * hand
	end
	return knife, hand
end

-- The same as a turn about `pivot`, in the space of what is held.
function InspectPose.about(offset: Offset, pivot: Vector3): CFrame
	return CFrame.new(pivot + Vector3.new(offset[1], offset[2], offset[3]))
		* CFrame.fromEulerAnglesYXZ(math.rad(offset[4]), math.rad(offset[5]), math.rad(offset[6]))
		* CFrame.new(-pivot)
end

return InspectPose
