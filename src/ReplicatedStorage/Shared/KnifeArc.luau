-- The cut a knife leaves in the air (this client only): a thin pale crescent along the way the blade goes, a
-- little past its tip, which runs after the blade and is gone at once. The same for your own swings and other people's, off
-- the places in KnifeSwing, except that your own keeps to the tip itself where it is known. And the bright line across
-- whoever it hits.
local RunService = game:GetService("RunService")

local KnifeSwing = require(script.Parent:WaitForChild("KnifeSwing"))

local TIP = 0.72 -- studs from the hand to the tip of a blade, about
local PAST = 0.75 -- and how far past it the crescent goes
local TAIL = 0.09 -- seconds its end is behind its head
local TRAIL = 0.11 -- how much of the tip's way there is to see behind it, when it follows that
local FADE = 0.13 -- seconds it takes to go, once it is all there
local KEYS = 10 -- places along each ribbon with their own see-throughness, besides its start
local CUT_LONG, CUT_TIME = 2.6, 0.05 -- the line across someone: studs (as long as the cut on a wall: EffectsController), and seconds to get to its end

-- It is ribbons on top of one another: how wide (studs, in the middle), how see-through, what colour, and how much
-- it adds to what is behind it. The last is the bright edge, in two halves that run out to a point.
local LAYERS = {
	{ 0.5, 0.975, Color3.fromRGB(176, 204, 240), 0.2 },
	{ 0.34, 0.955, Color3.fromRGB(190, 212, 242), 0.25 },
	{ 0.2, 0.91, Color3.fromRGB(222, 234, 250), 0.35 },
	{ 0.08, 0.62, Color3.new(1, 1, 1), 0.7 },
}

type Set = { start: Attachment, middle: Attachment, finish: Attachment, whole: { Beam }, first: Beam, second: Beam }
type Arc = {
	set: Set,
	at: number, -- os.clock() it was asked for
	starts: number, -- seconds after that
	lands: number,
	points: { Vector3 }, -- where it begins, its middle and its end, in the frame's space
	frame: () -> CFrame?, -- nil: gone
	map: ((Vector3) -> Vector3)?,
	width: number,
	bold: number, -- how much more than usual its colour shows
	tip: (() -> Vector3?)?, -- where the tip of the blade is now, in the frame's space: it goes along behind that instead
	trail: { { at: number, place: Vector3 } }, -- where that was
	stays: boolean?, -- its head stays where the blade struck, instead of coming back with it
}

local free: { Set } = {}
local busy: { Arc } = {}
local bound = false

local KnifeArc = {}

local function newSet(): Set
	local function attachment(): Attachment
		local made = Instance.new("Attachment")
		made.Name = "KnifeArc"
		made.Parent = workspace.Terrain
		return made
	end
	local start, middle, finish = attachment(), attachment(), attachment()
	local function ribbon(layer: number, from: Attachment, to: Attachment): Beam
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = from, to
		beam.FaceCamera = true
		beam.Segments = if layer == #LAYERS then 12 else 24
		beam.LightInfluence = 0
		beam.LightEmission = LAYERS[layer][4]
		beam.Color = ColorSequence.new(LAYERS[layer][3])
		beam.ZOffset = layer * 0.01
		beam.Enabled = false
		beam.Parent = from
		return beam
	end
	local whole = {}
	for layer = 1, #LAYERS - 1 do
		table.insert(whole, ribbon(layer, start, finish))
	end
	return {
		start = start,
		middle = middle,
		finish = finish,
		whole = whole,
		first = ribbon(#LAYERS, start, middle),
		second = ribbon(#LAYERS, middle, finish),
	}
end

local function show(set: Set, shown: boolean)
	for _, beam in set.whole do
		beam.Enabled = shown
	end
	set.first.Enabled, set.second.Enabled = shown, shown
end

local function pointing(at: Vector3, along: Vector3): CFrame
	local x = along.Unit
	local up = if math.abs(x.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local z = x:Cross(up).Unit
	return CFrame.fromMatrix(at, x, z:Cross(x), z)
end

-- `head` and `tail`: how far along it (0 to 1) it has got, and how far it is gone again. `left`: how much there still is.
local function draw(arc: Arc, frame: CFrame, head: number, tail: number, left: number)
	local set, points = arc.set, {}
	for i, point in arc.points do
		local at = frame * point
		points[i] = if arc.map then arc.map(at) else at
	end
	-- a smooth curve through the three
	local through = (points[3] - points[1]) / 2
	local into, out = (points[2] - points[1]) * 2 - through, (points[3] - points[2]) * 2 - through
	set.start.WorldCFrame = pointing(points[1], into)
	set.middle.WorldCFrame = pointing(points[2], through)
	set.finish.WorldCFrame = pointing(points[3], out)
	local function shades(from: number, to: number, clear: number, soft: boolean): NumberSequence
		local keys = {}
		for i = 0, KEYS do
			local along = from + (to - from) * i / KEYS
			local there = math.clamp((head - along) / 0.1, 0, 1) * math.clamp((along - tail) / math.max(head - tail, 0.01), 0, 1)
			if soft then -- thinning out toward both its ends
				there *= math.sin(along * math.pi) ^ 1.5
			end
			keys[i + 1] = NumberSequenceKeypoint.new(i / KEYS, 1 - (1 - clear) * there * left)
		end
		return NumberSequence.new(keys)
	end
	for i, beam in set.whole do
		local wide = LAYERS[i][1] * arc.width
		beam.CurveSize0, beam.CurveSize1 = into.Magnitude * 2 / 3, out.Magnitude * 2 / 3
		beam.Width0, beam.Width1 = wide, wide
		beam.Transparency = shades(0, 1, 1 - math.min((1 - LAYERS[i][2]) * arc.bold, 1), true)
	end
	local edge = LAYERS[#LAYERS]
	local clear = 1 - math.min((1 - edge[2]) * arc.bold, 0.95)
	local first, second = set.first, set.second
	first.CurveSize0, first.CurveSize1 = into.Magnitude / 3, through.Magnitude / 3
	second.CurveSize0, second.CurveSize1 = through.Magnitude / 3, out.Magnitude / 3
	first.Width0, first.Width1 = 0, edge[1] * arc.width
	second.Width0, second.Width1 = edge[1] * arc.width, 0
	first.Transparency, second.Transparency = shades(0, 0.5, clear, false), shades(0.5, 1, clear, false)
	show(set, true)
end

-- The one that keeps to the tip of the blade: from where that was TRAIL ago to where it is now, so it is gone once that stops.
local function follow(arc: Arc, frame: CFrame, time: number, long: number)
	local trail = arc.trail
	local place = if arc.stays and time > long and #trail > 0 then trail[#trail].place else (arc.tip :: any)()
	if place then
		table.insert(trail, { at = time, place = place })
	end
	while #trail > 1 and trail[2].at <= time - TRAIL do
		table.remove(trail, 1)
	end
	if #trail > 1 and trail[1].at < time - TRAIL then
		local from, to = trail[1], trail[2]
		trail[1] = { at = time - TRAIL, place = from.place:Lerp(to.place, (time - TRAIL - from.at) / (to.at - from.at)) }
	end
	local whole = 0
	for i = 2, #trail do
		whole += (trail[i].place - trail[i - 1].place).Magnitude
	end
	if whole < 0.05 then
		show(arc.set, false)
		return
	end
	local middle, left = trail[1].place, whole / 2 -- halfway along it
	for i = 2, #trail do
		local from, to = trail[i - 1].place, trail[i].place
		local step = (to - from).Magnitude
		if step >= left then
			middle = from:Lerp(to, left / math.max(step, 0.001))
			break
		end
		left -= step
	end
	arc.points = { trail[1].place, middle, trail[#trail].place }
	draw(arc, frame, 1.1, 0, 1 - math.clamp((time - long) / FADE, 0, 1))
end

local function release(index: number)
	local arc = table.remove(busy, index) :: Arc
	show(arc.set, false)
	table.insert(free, arc.set)
end

local function step()
	local now = os.clock()
	for index = #busy, 1, -1 do
		local arc = busy[index]
		local time = now - arc.at - arc.starts
		local long = arc.lands - arc.starts
		local frame = arc.frame()
		if not frame or time >= long + math.max(TAIL, FADE) then
			release(index)
		elseif time > 0 and arc.tip then
			follow(arc, frame, time, long)
		elseif time > 0 then
			-- its head goes a little past the end, where it is soft
			draw(arc, frame, math.clamp(time / long, 0, 1) * 1.1, math.clamp((time - TAIL) / long, 0, 1), 1 - math.clamp((time - long) / FADE, 0, 1))
		end
	end
	if #busy == 0 then
		bound = false
		RunService:UnbindFromRenderStep("KnifeArc")
	end
end

local function add(points: { Vector3 }, starts: number, lands: number, width: number, color: Color3?, frame: () -> CFrame?, map: ((Vector3) -> Vector3)?, tip: (() -> Vector3?)?, stays: boolean?)
	local set = table.remove(free) or newSet()
	for i, beam in set.whole do
		beam.Color = ColorSequence.new(color or LAYERS[i][3])
	end
	table.insert(busy, { set = set, at = os.clock(), starts = starts, lands = lands, points = points, frame = frame, map = map, width = width, bold = if color then 6 else 1, tip = tip, trail = {}, stays = stays })
	if not bound then
		bound = true
		RunService:BindToRenderStep("KnifeArc", Enum.RenderPriority.Camera.Value + 4, step) -- (after the view has moved with the swing)
	end
end

-- Where a swing's crescent goes, as seen from the eyes; when it starts and lands; and whether it is a stab.
local function shape(name: string, which: number): ({ Vector3 }, number, number, boolean)
	local style = KnifeSwing.style(name)
	local path = style.Swings[which] or style.Swings[1]
	local function tip(index: number, past: number): Vector3
		if style.Hold then -- its blade hangs below the fist: the cut goes the way the fist does
			local pose = path[index].pose
			return Vector3.new(pose[1], pose[2], pose[3]) * (1 + past / 2)
		end
		return KnifeSwing.blade(path[index].pose, style) * Vector3.new(-TIP - past, 0, 0)
	end
	local cut, stab = style.Cut, KnifeSwing.mark(name, which) == "Stab"
	if cut then
		local times = cut.times[which] or cut.times[1]
		return cut.ways[which] or cut.ways[1], times[1], times[2], stab
	end
	if stab then -- in over the fist, to the middle of the view
		local from, to = tip(1, 0) + Vector3.new(0.1, 0.5, 0), Vector3.new(0, -0.08, -5)
		return { from, (from + to) / 2 + Vector3.new(0.05, 0.1, 0), to }, path[1].at, path[2].at + 0.03, true
	end
	return { tip(1, PAST), tip(3, PAST), tip(5, PAST) }, path[1].at, path[4].at, false
end

-- The cut of a swing that begins now: `name` and `which` as in KnifeSwing. `frame`: where the eyes are, until it is nil.
-- `map`: where in the world a place shows up, for what is drawn on the screen (the viewmodel's). `tip`: where the tip of
-- the blade is now, as the eyes see it, for it to keep to that.
function KnifeArc.play(name: string, which: number, frame: () -> CFrame?, map: ((Vector3) -> Vector3)?, tip: (() -> Vector3?)?)
	local points, starts, lands, stab = shape(name, which)
	local cut = KnifeSwing.style(name).Cut
	add(points, starts, lands, if stab then 0.6 else 1, nil, frame, map, tip, cut and cut.stays)
end

-- Which way the blade goes across what it hits, as seen from the eyes.
function KnifeArc.way(name: string, which: number): Vector3
	local points, _, _, stab = shape(name, which)
	if stab then
		return Vector3.new(-0.5, 0.86, 0)
	end
	local along = (points[3] - points[1]) * Vector3.new(1, 1, 0)
	return along.Unit
end

-- The line across someone who was hit, `along` the way of the blade: the same size every time.
function KnifeArc.cut(position: Vector3, along: Vector3, color: Color3)
	local half = along.Unit * CUT_LONG / 2
	add({ position - half, position, position + half }, 0, CUT_TIME, 1.2, color, function()
		return CFrame.identity
	end)
end

return KnifeArc
