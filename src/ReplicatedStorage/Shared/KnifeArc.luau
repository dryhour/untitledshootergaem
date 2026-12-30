-- The cut a knife leaves in the air (this client only): a thin pale crescent along the way the blade goes, a
-- little past its tip, which runs after the blade and is gone at once. The same for your own swings and other people's, off
-- the places in KnifeSwing. And the bright line across whoever it hits.
local RunService = game:GetService("RunService")

local KnifeSwing = require(script.Parent:WaitForChild("KnifeSwing"))

local TIP = 0.72 -- studs from the hand to the tip of a blade, about
local PAST = 0.75 -- and how far past it the crescent goes
local CLOSE = 0.25 -- for a style that says where its cut is (Cut)
local TAIL = 0.09 -- seconds its end is behind its head
local FADE = 0.13 -- seconds it takes to go, once it is all there
local KEYS = 10 -- places along each ribbon with their own see-throughness, besides its start
local CUT_LONG, CUT_TIME = 3.2, 0.05 -- the line across someone: studs, and seconds to get to its end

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

local function add(points: { Vector3 }, starts: number, lands: number, width: number, color: Color3?, frame: () -> CFrame?, map: ((Vector3) -> Vector3)?)
	local set = table.remove(free) or newSet()
	for i, beam in set.whole do
		beam.Color = ColorSequence.new(color or LAYERS[i][3])
	end
	table.insert(busy, { set = set, at = os.clock(), starts = starts, lands = lands, points = points, frame = frame, map = map, width = width, bold = if color then 6 else 1 })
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
	if KnifeSwing.mark(name, which) == "Stab" then -- in over the fist, to the middle of the view
		local from, to = tip(1, 0) + Vector3.new(0.1, 0.5, 0), Vector3.new(0, -0.08, -5)
		return { from, (from + to) / 2 + Vector3.new(0.05, 0.1, 0), to }, path[1].at, path[2].at + 0.03, true
	end
	local cut = style.Cut
	if cut then
		return { tip(cut.places[1], CLOSE), tip(cut.places[2], CLOSE), tip(cut.places[3], CLOSE) }, cut.from, cut.to, false
	end
	return { tip(1, PAST), tip(3, PAST), tip(5, PAST) }, path[1].at, path[4].at, false
end

-- The cut of a swing that begins now: `name` and `which` as in KnifeSwing. `frame`: where the eyes are, until it is nil.
-- `map`: where in the world a place shows up, for what is drawn on the screen (the viewmodel's).
function KnifeArc.play(name: string, which: number, frame: () -> CFrame?, map: ((Vector3) -> Vector3)?)
	local points, starts, lands, stab = shape(name, which)
	add(points, starts, lands, if stab then 0.6 else 1, nil, frame, map)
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

-- The line across someone who was hit, `along` the way of the blade. `size`: how long and wide, 1 for a plain hit.
function KnifeArc.cut(position: Vector3, along: Vector3, color: Color3, size: number)
	local half = along.Unit * CUT_LONG * size / 2
	add({ position - half, position, position + half }, 0, CUT_TIME, 1.2 * size, color, function()
		return CFrame.identity
	end)
end

return KnifeArc
