-- Watches how people aim and shoot, for what hands can't do: firing the moment an enemy crosses a crosshair that was
-- held still, time after time (a trigger bot), jumping exactly onto heads, and following someone without the
-- slightest wobble (an aimbot). It only raises hidden flags (Modules/CheatFlags), and all the limits are guesses to
-- be tuned: compare what `suspects` says of normal play with what it says of the cheats in the `toggle` command.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterPose = require(Shared.CharacterPose)
local CoverBreak = require(Shared.CoverBreak)
local FLAGS = require(Shared.FLAGS)
local GrenadeFlight = require(Shared.GrenadeFlight)

local AbilityService = require(script.Parent.AbilityService)
local GrenadeService = require(script.Parent.GrenadeService)
local GunService = require(script.Parent.GunService)
local MatchService = require(script.Parent.MatchService)
local TeamService = require(script.Parent.TeamService)
local CheatFlags = require(script.Parent.Parent.Modules.CheatFlags)
local Roster = require(script.Parent.Parent.Modules.Roster)

local KEEP = 1.6 -- seconds of everyone's movement
local JUDGE_AFTER = 0.35 -- seconds after a shot, once what came next is known too
local LATENCIES = 31 -- how far behind the shooter may have seen others: this many steps of...
local LATENCY_STEP = 0.01 -- ...seconds, and the one that fits best counts

-- Reactions
local ON_LINE = 1 -- studs from the line of fire: about half a body
local STILL = 1.5 -- degrees the view may turn while they wait
local FIRST_WITHIN = 0.05 -- seconds from the pull to its shot, or they were waiting on something else
local QUIET = 0.5 -- seconds with no shot before
local NEAR_MISS = 0.3 -- seconds around a shot in which someone crossed the line: shot too early or too late
local BATCH = 10 -- reactions judged together
local TOO_FAST, TOO_MANY = 0.1, 0.6 -- seconds, and the share of them under it
local TOO_EVEN = 0.018 -- seconds (standard deviation)

-- Snaps
local SNAP_FROM, SNAP_TO = 25, 3 -- degrees from the target before, and after
local SNAP_TIME = 0.12 -- seconds
local SNAP_EXACT = 0.5 -- degrees from the middle of the head
local SNAPS, SNAPS_WITHIN = 3, 60 -- this many in this many seconds are a flag

-- Locks
local LOCK_SHOTS = 8
local LOCK_TIME = 1.5 -- seconds those shots have to take at least: a hand can be steady for half a second
local LOCK_TURN = 10 -- degrees the target has to move across their view meanwhile
local LOCK_EXACT = 0.3 -- degrees of wobble
local LOCK_GAP = 2 -- seconds between shots, at most

type Sample = { at: number, root: Vector3, head: Vector3, look: Vector3 } -- look: players' only
type Track = { who: any, character: Model, samples: { Sample } }
type Tracked = { at: number, aim: Vector3, misses: { Vector2 } }
type Watch = {
	lastShot: number,
	reactions: { number },
	all: { number }, -- for `suspects`
	early: number, -- mistimed shots since the last batch
	snaps: { number }, -- when
	target: any, -- who the shots in `locked` were at
	locked: { Tracked },
	lockedAt: number,
	steady: { number }, -- degrees of wobble each time, for `suspects`
}

local tracks: { [any]: Track } = {} -- by player, bot or dummy
local watches: { [Player]: Watch } = {}

local CheatWatchService = {}

local function watchOf(player: Player): Watch
	local watch = watches[player]
	if not watch then
		watch = { lastShot = -math.huge, reactions = {}, all = {}, early = 0, snaps = {}, target = nil, locked = {}, lockedAt = 0, steady = {} }
		watches[player] = watch
	end
	return watch
end

local function record(who: any, character: Model?, now: number)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not character or not humanoid or humanoid.Health <= 0 or not root or not head then
		return -- what is known of the dead is kept a little longer: a shot is judged after it has killed
	end
	local track = tracks[who]
	if not track or track.character ~= character then
		track = { who = who, character = character, samples = {} }
		tracks[who] = track
	end
	local look = Vector3.zero
	if typeof(who) == "Instance" and who:IsA("Player") then -- (nobody judges how a bot aims)
		local pitch = (character:GetAttribute(CharacterPose.Attribute) or 0) :: number
		local _, yaw = root.CFrame:ToOrientation()
		look = CFrame.fromOrientation(pitch, yaw, 0).LookVector
	end
	-- one too old to keep is used again for this one: everybody gets a new one every frame
	local samples = track.samples
	local sample: Sample? = nil
	while samples[1] and samples[1].at < now - KEEP do
		sample = table.remove(samples, 1)
	end
	if sample then
		sample.at, sample.root, sample.head, sample.look = now, root.Position, head.Position, look
	else
		sample = { at = now, root = root.Position, head = head.Position, look = look }
	end
	table.insert(samples, sample :: Sample)
end

-- Where someone was at a time, between two samples; nil if that isn't known.
local function at(track: Track, when: number): (Vector3?, Vector3?)
	local samples = track.samples
	for i = #samples, 2, -1 do
		local a, b = samples[i - 1], samples[i]
		if a.at <= when and when <= b.at then
			local t = (when - a.at) / math.max(b.at - a.at, 1e-6)
			return a.root:Lerp(b.root, t), a.head:Lerp(b.head, t)
		end
	end
	return nil, nil
end

local function degrees(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end

-- How far a body is from a line: the nearest of a few points between its hips and its head.
local function offLine(origin: Vector3, direction: Vector3, root: Vector3, head: Vector3): number
	local best = math.huge
	for i = 0, 4 do
		local to = root:Lerp(head, i / 4) - Vector3.yAxis * (1 - i / 4) - origin
		local along = to:Dot(direction)
		if along > 0 then
			best = math.min(best, (to - direction * along).Magnitude)
		end
	end
	return best
end

local function clear(from: Vector3, to: Vector3, params: RaycastParams): boolean
	return CoverBreak.raycast(from, to - from, params) == nil
		and not GrenadeService:smokeBetween(from, to)
		and not AbilityService:blocksSight(from, to)
end

local function enemiesOf(player: Player): { Track }
	local list = {}
	for who, track in tracks do
		-- a dummy is anyone's enemy
		local dummy = typeof(who) == "Instance" and who:IsA("Model")
		if who ~= player and (dummy or not TeamService:areTeammates(player, who)) then
			table.insert(list, track)
		end
	end
	return list
end

local function deviation(list: { number }): (number, number)
	local sum = 0
	for _, value in list do
		sum += value
	end
	local mean, squares = sum / #list, 0
	for _, value in list do
		squares += (value - mean) ^ 2
	end
	return mean, math.sqrt(squares / #list)
end

-- The first shot of a pull, with the crosshair held still before: how long had somebody been on the line of fire?
local function judgeReaction(player: Player, watch: Watch, mine: Track, origin: Vector3, aim: Vector3, pulledAt: number, params: RaycastParams)
	local seenAt = pulledAt - player:GetNetworkPing() -- they saw everyone about this long ago
	local stillFrom = pulledAt
	for i = #mine.samples, 1, -1 do
		local sample = mine.samples[i]
		if sample.at <= pulledAt then
			if degrees(sample.look, aim) > STILL then
				break
			end
			stillFrom = sample.at
		end
	end
	stillFrom -= pulledAt - seenAt
	local nearMiss = false
	for _, track in enemiesOf(player) do
		local entered: number? = nil
		local on, whole = false, true
		for i = #track.samples, 1, -1 do
			local sample = track.samples[i]
			local hit = offLine(origin, aim, sample.root, sample.head) <= ON_LINE and clear(origin, sample.head, params)
			if sample.at > seenAt then
				nearMiss = nearMiss or (hit and sample.at - seenAt <= NEAR_MISS)
			elseif not entered and not on and not hit then
				-- not on the line when they fired; had they just left it?
				for j = i, 1, -1 do
					local before = track.samples[j]
					if seenAt - before.at > NEAR_MISS then
						break
					end
					nearMiss = nearMiss or (offLine(origin, aim, before.root, before.head) <= ON_LINE and clear(origin, before.head, params))
				end
				whole = false
				break
			elseif hit then
				on, entered = true, sample.at
			else
				whole = false
				break
			end
		end
		if on and entered then
			if not whole and entered > stillFrom + 0.05 then
				local reaction = seenAt - entered
				table.insert(watch.reactions, reaction)
				table.insert(watch.all, reaction)
				if #watch.all > 40 then
					table.remove(watch.all, 1)
				end
			end
			return -- a shot at somebody, whether or not it was a reaction
		end
	end
	if nearMiss then
		watch.early += 1
		CheatFlags.count(player, "mistimed")
	end
end

local function judgeBatch(player: Player, watch: Watch)
	if #watch.reactions < BATCH then
		return
	end
	local fast = 0
	for _, reaction in watch.reactions do
		fast += if reaction < TOO_FAST then 1 else 0
	end
	local mean, spread = deviation(watch.reactions)
	if watch.early == 0 and (fast / #watch.reactions >= TOO_MANY or spread < TOO_EVEN) then
		CheatFlags.raise(player, "reactions", string.format("%d of %d under %d ms, average %d, varying by %d", fast, #watch.reactions, TOO_FAST * 1000, mean * 1000, spread * 1000))
	end
	table.clear(watch.reactions)
	watch.early = 0
end

-- The enemy they were aiming nearest to, and how far off each way (degrees) for every latency they may have had.
local function targetOf(player: Player, origin: Vector3, aim: Vector3, firedAt: number, params: RaycastParams): (Track?, { Vector2 }, Vector3?)
	local frame = CFrame.lookAlong(Vector3.zero, aim)
	local best: Track?, nearest, bestMisses, way = nil, 5, {} :: { Vector2 }, nil :: Vector3?
	for _, track in enemiesOf(player) do
		local misses, least, towards = {}, math.huge, nil
		for step = 0, LATENCIES - 1 do
			local _, head = at(track, firedAt - step * LATENCY_STEP)
			if not head then
				break
			end
			local offset = frame:VectorToObjectSpace((head - origin).Unit)
			if offset.Z >= 0 then
				break
			end
			local miss = Vector2.new(math.deg(math.atan2(offset.X, -offset.Z)), math.deg(math.asin(offset.Y)))
			table.insert(misses, miss)
			if miss.Magnitude < least then
				least, towards = miss.Magnitude, head
			end
		end
		if #misses == LATENCIES and towards and least < nearest and clear(origin, towards, params) then
			best, nearest, bestMisses, way = track, least, misses, towards
		end
	end
	return best, bestMisses, way
end

local function judgeSnap(player: Player, watch: Watch, mine: Track, aim: Vector3, misses: { Vector2 }, firedAt: number)
	local exact = false
	for _, miss in misses do
		exact = exact or miss.Magnitude <= SNAP_EXACT
	end
	if not exact then
		return
	end
	local away: number?, there = nil, nil :: number? -- when last far off, and when first on them after
	for _, sample in mine.samples do
		if sample.at > firedAt then
			break
		end
		local off = degrees(sample.look, aim)
		if off > SNAP_FROM then
			away, there = sample.at, nil
		elseif off <= SNAP_TO then
			there = there or sample.at
		else
			there = nil
		end
	end
	if not away or not there or there - away > SNAP_TIME then
		return
	end
	if watch.snaps[#watch.snaps] == away then
		return -- another shot after the same one
	end
	CheatFlags.count(player, "snaps")
	table.insert(watch.snaps, away)
	while #watch.snaps > 0 and watch.snaps[1] < firedAt - SNAPS_WITHIN do
		table.remove(watch.snaps, 1)
	end
	if #watch.snaps >= SNAPS then
		CheatFlags.raise(player, "snap", `{#watch.snaps} exact snaps onto heads in {SNAPS_WITHIN} s`)
		table.clear(watch.snaps)
	end
end

local function judgeLock(player: Player, watch: Watch, target: any, aim: Vector3, misses: { Vector2 }, firedAt: number)
	if watch.target ~= target or firedAt - watch.lockedAt > LOCK_GAP then
		watch.target = target
		table.clear(watch.locked)
	end
	watch.lockedAt = firedAt
	local list = watch.locked
	table.insert(list, { at = firedAt, aim = aim, misses = misses })
	if #list < LOCK_SHOTS or firedAt - list[1].at < LOCK_TIME then
		return
	end
	local turned = 0
	for _, shot in list do
		turned = math.max(turned, degrees(list[1].aim, shot.aim))
	end
	if turned < LOCK_TURN then
		if #list > 40 then
			table.remove(list, 1)
		end
		return
	end
	local steadiest = math.huge
	for step = 1, LATENCIES do
		local mean = Vector2.zero
		for _, shot in list do
			mean += shot.misses[step] / #list
		end
		local squares = 0
		for _, shot in list do
			squares += (shot.misses[step] - mean).Magnitude ^ 2
		end
		steadiest = math.min(steadiest, math.sqrt(squares / #list))
	end
	table.insert(watch.steady, steadiest)
	if #watch.steady > 40 then
		table.remove(watch.steady, 1)
	end
	if steadiest < LOCK_EXACT then
		CheatFlags.raise(player, "lock", string.format("%d shots within %.2f degrees, over a turn of %d", #list, steadiest, turned))
	end
	table.clear(list)
end

-- GunService.onAimed
local function aimed(player: Player, origin: Vector3, aim: Vector3, nth: number, pulledAt: number)
	local now = os.clock()
	local watch = watchOf(player)
	local fresh = nth == 1 and now - pulledAt <= FIRST_WITHIN and now - watch.lastShot >= QUIET
	watch.lastShot = now
	task.delay(JUDGE_AFTER, function()
		local mine = tracks[player]
		if not mine or watches[player] ~= watch then
			return -- they left, or have a new body
		end
		local params = GrenadeFlight.params()
		if fresh then
			judgeReaction(player, watch, mine, origin, aim, pulledAt, params)
			judgeBatch(player, watch)
		end
		local target, misses = targetOf(player, origin, aim, now, params)
		if target then
			judgeSnap(player, watch, mine, aim, misses, now)
			judgeLock(player, watch, target.who, aim, misses, now)
		end
	end)
end

-- For the `suspects` command: a player's reactions and how steadily they follow people, if there is any of it.
function CheatWatchService.describe(_self, player: Player): string?
	local watch = watches[player]
	local parts = {}
	if watch and #watch.all > 0 then
		local sorted = table.clone(watch.all)
		table.sort(sorted)
		local fast = 0
		for _, reaction in sorted do
			fast += if reaction < TOO_FAST then 1 else 0
		end
		local _, spread = deviation(sorted)
		table.insert(parts, string.format(
			"%d reactions: middle one %d ms, varying by %d ms, %d%% under %d ms",
			#sorted,
			sorted[math.ceil(#sorted / 2)] * 1000,
			spread * 1000,
			fast / #sorted * 100,
			TOO_FAST * 1000
		))
	end
	if watch and #watch.steady > 0 then
		local sorted = table.clone(watch.steady)
		table.sort(sorted)
		table.insert(parts, string.format("%d times following someone: wobble %.2f degrees at least, %.2f in the middle", #sorted, sorted[1], sorted[math.ceil(#sorted / 2)]))
	end
	return if #parts > 0 then table.concat(parts, "; ") else nil
end

function CheatWatchService.init(_self)
	GunService.onAimed = aimed
	Players.PlayerRemoving:Connect(function(player)
		watches[player] = nil
		tracks[player] = nil
		CheatFlags.forget(player)
	end)
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, who in Roster.all() do
			record(who, who.Character, now)
		end
		for _, dummy in CollectionService:GetTagged("Dummy") do
			if dummy:IsA("Model") and dummy:IsDescendantOf(workspace) then
				record(dummy, dummy, now)
			end
		end
		for who, track in tracks do
			if track.samples[#track.samples].at < now - KEEP then
				tracks[who] = nil -- gone
			end
		end
		-- time alive in play with no new flag makes up for old ones
		local playing = not FLAGS.MATCHES_ENABLED or MatchService:isPlaying()
		if playing then
			for _, player in Players:GetPlayers() do
				local track = tracks[player]
				if track and track.samples[#track.samples].at == now then -- alive
					CheatFlags.played(player, dt)
				end
			end
		end
	end)
end

return CheatWatchService
