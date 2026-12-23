-- Client: remembers what was heard and seen in the last moments (sounds, tracers, blood, grenades, deaths), and where, so
-- the kill cam can play it again (KillCamController). Footsteps aren't in it: the replayed figures make their own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Audio = require(Shared:WaitForChild("Audio"))
local Volume = require(Shared:WaitForChild("Volume"))

local KEEP = 4 -- seconds

-- by = the name of the character it came from, where that matters.
-- kind "sound": sound and position. The others: data, for whoever draws it (KillCamController).
export type Entry = { at: number, kind: string, by: string?, sound: Audio.Memory?, position: Vector3?, data: any }
local log: { Entry } = {}

local ReplayLog = {
	active = false, -- a kill cam is playing
}

-- Whether something that has just happened is not to be shown: a kill cam is playing, and it isn't from that.
function ReplayLog.ignoring(): boolean
	return ReplayLog.active and not Volume.isReplay()
end

local function add(entry: Entry)
	table.insert(log, entry)
	while log[1] and entry.at - log[1].at > KEEP do
		table.remove(log, 1)
	end
end

-- `sound` has just started at `position`. `near` and `far` are how far it carries, if not what it says itself.
function ReplayLog.sound(sound: AudioPlayer, position: Vector3, by: string?, near: number?, far: number?)
	if not FLAGS.KILL_CAM or Volume.isReplay() then
		return
	end
	add({ at = os.clock(), kind = "sound", by = by, sound = Audio.remember(sound, near, far), position = position, data = nil })
end

-- Something else that can be drawn again.
function ReplayLog.event(kind: string, by: string?, data: any)
	if FLAGS.KILL_CAM and not Volume.isReplay() then
		add({ at = os.clock(), kind = kind, by = by, data = data })
	end
end

-- Everything from the last moments, oldest first, with the times counted back from now (0 is now).
function ReplayLog.recent(): { Entry }
	local now = os.clock()
	local out: { Entry } = {}
	for _, entry in log do
		if now - entry.at <= KEEP then
			local copy = table.clone(entry)
			copy.at = entry.at - now
			table.insert(out, copy)
		end
	end
	return out
end

return ReplayLog
