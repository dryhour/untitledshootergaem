-- The hidden flags of players who may be cheating. One odd moment means nothing: each kind of flag counts once per
-- incident, they add up, and a while of normal play clears them. Enough of them and PunishService steps in.
-- They are only kept here, in the server's memory: nothing about them may reach a client (no attributes, no remotes).
local CheatFlags = {
	onCaught = nil :: ((Player, string) -> ())?, -- set by PunishService: the player, and their flags in words
}

local POINTS = {
	["fake shot"] = 2, -- fired without the trigger being pulled
	["skipped roll"] = 2, -- shot numbers that jump, to pick a straight one
	["false spread"] = 1, -- said it was more accurate than it can have been
	["reactions"] = 1,
	["snap"] = 1,
	["lock"] = 1,
	["speed"] = 1, -- moved further than they can have (SelfService)
	["through wall"] = 1, -- went through a wall or floor (SelfService)
}
CheatFlags.Caught = 6 -- points

local INCIDENT = 15 -- seconds in which flags of the same kind are one incident
local TOGETHER = 2 -- seconds in which flags of different kinds are too
local CLEAN = 180 -- seconds alive in play with no new flag, after which all are forgotten

type Flag = { kind: string, at: number, detail: string }
type Record = {
	points: number,
	flags: { Flag },
	last: { [string]: number }, -- when each kind last counted
	clean: number, -- seconds in play since the last flag
	tally: { [string]: number }, -- how often things happened, for the `suspects` command
	caught: boolean,
}
local records: { [Player]: Record } = {}
local exempted: { [Player]: boolean } = {}

local function recordOf(player: Player): Record
	local record = records[player]
	if not record then
		record = { points = 0, flags = {}, last = {}, clean = 0, tally = {}, caught = false }
		records[player] = record
	end
	return record
end

-- Counts something without holding it against them.
function CheatFlags.count(player: Player, what: string)
	local tally = recordOf(player).tally
	tally[what] = (tally[what] or 0) + 1
end

local function words(record: Record): string
	local list = {}
	for _, flag in record.flags do
		table.insert(list, `{flag.kind} ({flag.detail})`)
	end
	return table.concat(list, "; ")
end

-- An admin trying out cheats with "toggle derek" (the owner asked for this, 2026-12-29): while it is on they get no flags,
-- so no ban, and SelfService and SpreadCheck let them be. Only that command may set it. Everyone else is still checked.
function CheatFlags.exempt(player: Player, on: boolean)
	exempted[player] = if on and player.Parent then true else nil
	CheatFlags.clear(player)
end

function CheatFlags.isExempt(player: Player): boolean
	return exempted[player] == true
end

function CheatFlags.raise(player: Player, kind: string, detail: string)
	local record = recordOf(player)
	CheatFlags.count(player, kind)
	if exempted[player] then
		return
	end
	local now = os.clock()
	record.clean = 0
	if record.caught or now - (record.last[kind] or -math.huge) < INCIDENT then
		return -- the same incident
	end
	record.last[kind] = now
	local latest = record.flags[#record.flags]
	if latest and now - latest.at < TOGETHER then
		return -- one shot can look wrong in several ways
	end
	record.points += POINTS[kind]
	table.insert(record.flags, { kind = kind, at = now, detail = detail })
	warn(`[cheat] {player.Name}: {kind}, {detail} ({record.points}/{CheatFlags.Caught})`)
	if record.points >= CheatFlags.Caught then
		record.caught = true
		if CheatFlags.onCaught then
			task.spawn(CheatFlags.onCaught, player, words(record))
		end
	end
end

-- They were alive in play for this long. Called by CheatWatchService.
function CheatFlags.played(player: Player, seconds: number)
	local record = records[player]
	if not record or record.points == 0 then
		return
	end
	record.clean += seconds
	if record.clean >= CLEAN then
		CheatFlags.clear(player)
	end
end

-- Forgets their flags, but not the counts.
function CheatFlags.clear(player: Player)
	local record = records[player]
	if record then
		record.points, record.clean, record.caught = 0, 0, false
		record.flags, record.last = {}, {}
	end
end

function CheatFlags.forget(player: Player)
	records[player] = nil
	exempted[player] = nil
end

-- For the `suspects` command: lines about one player.
function CheatFlags.describe(player: Player): { string }
	local record = recordOf(player)
	local lines = { `{player.Name}: {record.points}/{CheatFlags.Caught} points` .. (if record.caught then ", caught" else "") }
	for _, flag in record.flags do
		table.insert(lines, `  {math.round(os.clock() - flag.at)}s ago: {flag.kind}, {flag.detail}`)
	end
	local counts = {}
	for what, times in record.tally do
		table.insert(counts, `{what} {times}`)
	end
	if #counts > 0 then
		table.sort(counts)
		table.insert(lines, "  " .. table.concat(counts, ", "))
	end
	return lines
end

return CheatFlags
