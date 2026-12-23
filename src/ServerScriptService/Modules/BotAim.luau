-- Where bots aim their abilities (BotService): the sums only, nothing here touches the game.
-- A "line" is a line of sight to cut: from an enemy's eyes to what should be hidden from them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrenadeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))

export type Line = { from: Vector3, to: Vector3 }

local BotAim = {}

-- Whether, seen from above, the line a-b crosses the line c-d.
local function crosses(a: Vector3, b: Vector3, c: Vector3, d: Vector3): boolean
	local function side(p: Vector3, q: Vector3, r: Vector3): number
		return (q.X - p.X) * (r.Z - p.Z) - (q.Z - p.Z) * (r.X - p.X)
	end
	return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
end

-- Every line from one of `eyes` to one of `points`.
function BotAim.lines(eyes: { Vector3 }, points: { Vector3 }): { Line }
	local list = {}
	for _, eye in eyes do
		for _, point in points do
			table.insert(list, { from = eye, to = point })
		end
	end
	return list
end

-- A wall starts at the feet of whoever makes it and runs straight out, `length` long, so pointing it at an enemy hides
-- nothing: it has to go across. Returns the direction that cuts the most of `lines`, and what share of them it cuts.
function BotAim.wall(feet: Vector3, lines: { Line }, length: number): (Vector3, number)
	local STEPS = 72
	local best, most = Vector3.zAxis, 0
	local run, bestRun = 0, 0 -- directions next to each other that are as good: the middle one of the most is picked
	for i = 0, STEPS * 2 - 1 do -- twice round, for a run that goes past where it started
		local angle = i * math.pi * 2 / STEPS
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local cut = 0
		for _, line in lines do
			if crosses(feet + way, feet + way * length, line.from, line.to) then
				cut += 1
			end
		end
		if cut > most then
			most, best, run, bestRun = cut, way, 1, 1
		elseif cut == most and cut > 0 then
			run += 1
			if run > bestRun and run <= STEPS then
				bestRun = run
				local middle = angle - (run - 1) * math.pi / STEPS
				best = Vector3.new(math.cos(middle), 0, math.sin(middle))
			end
		else
			run = 0
		end
	end
	return best, if #lines > 0 then most / #lines else 0
end

-- The spot where a smoke `radius` wide cuts the most of `lines`, from `near` to `far` studs from the thrower, and the
-- share it cuts.
function BotAim.smoke(from: Vector3, lines: { Line }, radius: number, near: number, far: number): (Vector3?, number)
	local best, most = nil, 0
	for _, line in lines do
		for _, along in { 0.3, 0.5, 0.7 } do
			local at = line.from:Lerp(line.to, along)
			local away = (at - from).Magnitude
			if away < near or away > far then
				continue
			end
			local cut = 0
			for _, other in lines do
				local way = other.to - other.from
				local t = math.clamp((at - other.from):Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
				if (other.from + way * t - at).Magnitude < radius * 0.75 then
					cut += 1
				end
			end
			if cut > most then
				best, most = at, cut
			end
		end
	end
	return best, if #lines > 0 then most / #lines else 0
end

-- The way to throw something so that it comes down `way` from here, when it leaves at `speed` plus `lift` upward and
-- falls at `gravity`.
function BotAim.lob(way: Vector3, speed: number, lift: number, gravity: number): Vector3
	local time = way.Magnitude / speed
	if time < 1e-3 then
		return Vector3.zAxis
	end
	return (way / time + Vector3.yAxis * (0.5 * gravity * time - lift)).Unit
end

-- How far off a grenade is still worth throwing at something, from how hard it is thrown (GrenadeConfig): where one
-- thrown a little upward comes down, and a few studs of rolling and blast past that.
function BotAim.grenadeReach(): number
	local rise = GrenadeConfig.ThrowSpeed * 0.33 + GrenadeConfig.ThrowLift
	local gravity = GrenadeConfig.Gravity
	local time = (rise + math.sqrt(rise * rise + 2 * gravity * 5)) / gravity
	return 2 + GrenadeConfig.ThrowSpeed * 0.94 * time + 8
end

-- One of `options` ({ [name] = weight }) at random, by weight, or nil if there is nothing to pick.
function BotAim.pick(options: { [string]: number }, random: Random): string?
	local total = 0
	local names = {}
	for name, weight in options do
		if weight > 0 then
			total += weight
			table.insert(names, name)
		end
	end
	local at = random:NextNumber() * total
	for _, name in names do
		at -= options[name]
		if at <= 0 then
			return name
		end
	end
	return names[#names]
end

return BotAim
