-- How each kind of knife is swung (KnifeConfig.Skins says which), the same for your own arms (KnifeController) and for
-- how other people see you (CharacterPose): where the knife is at every moment of a swing, as seen from the eyes. Each
-- style has two swings, the second coming right after the first, and back again.
local KnifeSwing = {}

local FORWARD = CFrame.Angles(0, -math.pi / 2, 0) -- the models' blades point along -X

-- A place for the knife: { right, up, back (studs, in camera space), pitch, yaw, roll (degrees) }. The blade points
-- forward at no pitch or yaw; pitch raises it, yaw turns it left, and a roll of 90 lays it flat with the palm down
-- (a little more shows you its side, which would otherwise be edge-on).
export type Pose = { number }
export type Swinger = {
	style: Style,
	swungAt: number, -- os.clock() of the last swing
	which: number, -- which of the style's swings this is
	backhand: boolean, -- it is an even one, going back the other way
	pose: Pose, -- where the knife is now
	startPose: Pose, -- and where it was as this swing began
	drawnAt: number?, -- os.clock() it was taken out, until it has been drawn (Style's Draw)
	turning: boolean?, -- this swing is over and the hand is turning for the next; nil until that is known
	held: number?, -- seconds this swing has hung in what it hit (KnifeController)
}
type Path = { { at: number, pose: Pose } }
type Draw = { From: Pose, Path: Path }
export type Style = {
	Rest: Pose,
	Swings: { Path }, -- in turn, each one soon after the last
	Draw: Draw?, -- how it is taken out, for a knife that doesn't spin (KnifeConfig): from out of sight below to its Rest
	Low: number, -- seconds a swing stays low for, before the knife comes back up
	Lean: Vector3, -- how far the view goes with the first swing: down, across and over (degrees); the second mirrors it
	Turn: CFrame?, -- the knife, from where a pose puts the plain knife; none: just where the pose has it
	Hold: CFrame?, -- the hand on the knife, in the knife's space, for a style whose poses are the fist's
	Marks: { string }?, -- what each swing leaves on a wall (EffectsController.slash), if not what the style is called
}

local DRAW_TIME = 0.65 -- seconds taking a knife out takes, before it can be swung; as for guns (GunConfig: RackTime)

local REST: Pose = { 0.62, -0.62, -1.75, 62, 24, 0 }

-- Where the knife is at each moment (seconds). Every slash is drawn back over the one shoulder and cut down across to the
-- other hip, on past the target and slowly back: down to the left, then down to the right, in turn. The arm carries it
-- (KnifeController), so the blade stays much as it lies in the hand at rest, the edge turned to where it goes: a pose that
-- turns it far from the forearm looks like a broken wrist. It runs smoothly through every place, from wherever it is at the start.
local FOREHAND: Path = { -- down to the left
	{ at = 0.12, pose = { 1.25, 0.34, -1.6, 27, -1, -84 } },
	{ at = 0.17, pose = { 0.95, 0.08, -2, 19, -1, -84 } },
	{ at = 0.215, pose = { 0.15, -0.42, -2.35, 6, 2, -78 } },
	{ at = 0.275, pose = { -0.6, -0.86, -2.1, 4, 16, -67 } },
	{ at = 0.37, pose = { -0.88, -1.02, -1.85, 6, 24, -59 } },
	{ at = 0.54, pose = { -0.8, -1.04, -1.75, 11, 27, -58 } }, -- low until the next swing could begin (Config.Interval)
	{ at = 0.88, pose = REST },
}
local BACKHAND: Path = { -- and down to the right
	{ at = 0.1, pose = { -0.72, 0.3, -1.65, 60, 84, 107 } },
	{ at = 0.155, pose = { -0.42, 0.1, -2.05, 57, 49, 85 } },
	{ at = 0.2, pose = { 0.3, -0.4, -2.35, 55, 45, 83 } },
	{ at = 0.26, pose = { 1, -0.82, -2.2, 55, 53, 90 } },
	{ at = 0.36, pose = { 1.32, -1.02, -2, 56, 59, 93 } },
	{ at = 0.54, pose = { 1.24, -1.04, -1.9, 56, 64, 95 } },
	{ at = 0.88, pose = REST },
}
-- Taken out: up from the hip with the blade lying across, which then flicks upright past where it is held and settles.
local DRAW: Draw = {
	From = { 0.95, -1.5, -1.3, -25, 95, -80 },
	Path = {
		{ at = 0.2, pose = { 0.4, -0.62, -1.75, 8, 78, -84 } },
		{ at = 0.33, pose = { 0.42, -0.5, -1.9, 34, 46, -40 } },
		{ at = 0.45, pose = { 0.58, -0.55, -1.82, 72, 18, 10 } },
		{ at = DRAW_TIME, pose = REST },
	},
}
-- The T-dagger, held in the fist with the blade out between the fingers: punched straight out, then a hook from the
-- right. The blade lies nearly flat, as the bar across the palm does.
local STAB_REST: Pose = { 0.5, -0.5, -1.75, 12, 28, 70 } -- turned in a little, so the blade shows past the fist
local JAB: Path = {
	{ at = 0.07, pose = { 0.62, -0.55, -1.4, 14, 30, 70 } }, -- drawn back
	{ at = 0.13, pose = { 0.18, -0.4, -2.8, 6, 14, 80 } }, -- and in
	{ at = 0.22, pose = { 0.19, -0.41, -2.72, 7, 15, 80 } },
	{ at = 0.4, pose = { 0.42, -0.52, -1.85, 10, 24, 72 } },
	{ at = 0.54, pose = { 0.48, -0.52, -1.78, 11, 26, 70 } },
	{ at = 0.8, pose = STAB_REST },
}
local HOOK_STAB: Path = {
	{ at = 0.07, pose = { 1.12, -0.45, -1.45, 14, 58, 55 } },
	{ at = 0.13, pose = { -0.08, -0.36, -2.68, 6, 0, 75 } },
	{ at = 0.22, pose = { -0.18, -0.38, -2.6, 7, -4, 78 } },
	{ at = 0.4, pose = { 0.3, -0.5, -1.85, 10, 18, 70 } },
	{ at = 0.54, pose = { 0.46, -0.52, -1.78, 11, 24, 70 } },
	{ at = 0.8, pose = STAB_REST },
}

-- Taken out: the fist comes up on its side, punches forward a little as it turns the blade flat, and draws back.
local STAB_DRAW: Draw = {
	From = { 0.85, -1.4, -1.2, -35, 40, -40 },
	Path = {
		{ at = 0.2, pose = { 0.6, -0.6, -1.6, 24, 40, -10 } },
		{ at = 0.34, pose = { 0.36, -0.44, -2.15, 12, 20, 70 } },
		{ at = 0.46, pose = { 0.42, -0.46, -1.95, 10, 24, 82 } },
		{ at = DRAW_TIME, pose = STAB_REST },
	},
}

-- The karambit, held in the fist with the index finger through the ring and the hooked blade out below the little
-- finger, curving the way the knuckles face. Its poses are the fist's, not the blade's: at no turn the fist punches
-- straight ahead with the thumb up; pitch raises the knuckles, yaw turns them left and roll turns the thumb to the left.
-- Its slashes cut with the hook, the palm to the floor and the blade out below the little finger: down to the left, pulled
-- along behind the hand, and down to the right, going ahead of it.
local HOOK_REST: Pose = { 0.52, -0.4, -1.75, 20, 25, -50 }
local HOOK_LEFT: Path = {
	{ at = 0.12, pose = { 1.2, 0.32, -1.45, 49, 4, 101 } },
	{ at = 0.17, pose = { 0.9, 0.08, -1.95, 39, 10, 104 } },
	{ at = 0.215, pose = { 0.15, -0.42, -2.35, 27, 22, 108 } },
	{ at = 0.275, pose = { -0.6, -0.88, -2.05, 20, 36, 115 } },
	{ at = 0.37, pose = { -0.85, -1.08, -1.75, 17, 43, 118 } },
	{ at = 0.54, pose = { -0.78, -1.1, -1.65, 17, 43, 118 } },
	{ at = 0.88, pose = HOOK_REST },
}
local HOOK_RIGHT: Path = {
	{ at = 0.1, pose = { -0.72, 0.3, -1.65, 56, 24, 41 } },
	{ at = 0.155, pose = { -0.42, 0.1, -2.05, 51, 15, 36 } },
	{ at = 0.2, pose = { 0.3, -0.4, -2.35, 45, 3, 35 } },
	{ at = 0.26, pose = { 1, -0.82, -2.2, 49, 14, 40 } },
	{ at = 0.36, pose = { 1.32, -1.02, -2, 51, 17, 41 } },
	{ at = 0.54, pose = { 1.24, -1.04, -1.9, 52, 22, 42 } },
	{ at = 0.88, pose = HOOK_REST },
}
-- The fist at no turn, in camera space: the wrist (its +Y) back toward the eyes and the thumb (its -Z) up.
local FIST = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
local RING_GRIP = Vector3.new(0, -0.073, -0.012) -- the middle of the handle in the fist, for its ring to be on the index finger (studs)
-- The karambit in the fist (in the fist's space): toward the ring is toward the thumb, its spine toward the wrist.
local HOOK_IN_FIST = CFrame.fromMatrix(RING_GRIP, -Vector3.zAxis, Vector3.yAxis)

-- The combat knife: heavy. Hacked down to the left, then down to the right.
local COMBAT_REST: Pose = { 0.6, -0.6, -1.75, 64, 28, -10 }
local HACK: Path = {
	{ at = 0.12, pose = { 1.25, 0.34, -1.6, 35, -13, -94 } },
	{ at = 0.17, pose = { 0.95, 0.08, -2, 27, -13, -92 } },
	{ at = 0.215, pose = { 0.15, -0.42, -2.35, 12, -10, -84 } },
	{ at = 0.275, pose = { -0.6, -0.86, -2.1, 10, 7, -73 } },
	{ at = 0.37, pose = { -0.88, -1.02, -1.85, 13, 18, -66 } },
	{ at = 0.54, pose = { -0.8, -1.04, -1.75, 19, 21, -65 } },
	{ at = 0.88, pose = COMBAT_REST },
}
local HACK_BACK: Path = {
	{ at = 0.1, pose = { -0.72, 0.3, -1.65, 48, 88, 111 } },
	{ at = 0.155, pose = { -0.42, 0.1, -2.05, 49, 63, 94 } },
	{ at = 0.2, pose = { 0.3, -0.4, -2.35, 46, 54, 89 } },
	{ at = 0.26, pose = { 1, -0.82, -2.2, 46, 65, 97 } },
	{ at = 0.36, pose = { 1.32, -1.02, -2, 46, 71, 100 } },
	{ at = 0.54, pose = { 1.24, -1.04, -1.9, 46, 75, 102 } },
	{ at = 0.88, pose = COMBAT_REST },
}
-- Taken out: from a sheath across the chest, pointing down; it is tossed over into the hand (InspectPose.Draws).
local COMBAT_DRAW: Draw = {
	From = { 0.05, -1.45, -1.25, -60, 60, -20 },
	Path = {
		{ at = 0.17, pose = { 0.3, -0.62, -1.62, -34, 62, -16 } },
		{ at = 0.28, pose = { 0.46, -0.5, -1.75, 24, 50, -14 } },
		{ at = 0.5, pose = { 0.56, -0.66, -1.75, 40, 38, -14 } }, -- gives as it lands
		{ at = DRAW_TIME, pose = COMBAT_REST },
	},
}

-- The butterfly knife: light and quick. Down to the left, then down to the right.
local BUTTERFLY_REST: Pose = { 0.6, -0.6, -1.75, 54, 30, -16 }
local FLICK: Path = {
	{ at = 0.11, pose = { 1.25, 0.34, -1.6, 38, -3, -86 } },
	{ at = 0.16, pose = { 0.95, 0.08, -2, 30, -4, -85 } },
	{ at = 0.205, pose = { 0.15, -0.42, -2.35, 16, 0, -79 } },
	{ at = 0.265, pose = { -0.6, -0.86, -2.1, 13, 17, -68 } },
	{ at = 0.36, pose = { -0.88, -1.02, -1.85, 14, 27, -60 } },
	{ at = 0.54, pose = { -0.8, -1.04, -1.75, 20, 30, -58 } },
	{ at = 0.88, pose = BUTTERFLY_REST },
}
local FLICK_BACK: Path = {
	{ at = 0.09, pose = { -0.72, 0.3, -1.65, 48, 77, 103 } },
	{ at = 0.145, pose = { -0.42, 0.1, -2.05, 46, 53, 88 } },
	{ at = 0.19, pose = { 0.3, -0.4, -2.35, 43, 47, 86 } },
	{ at = 0.25, pose = { 1, -0.82, -2.2, 44, 56, 92 } },
	{ at = 0.35, pose = { 1.32, -1.02, -2, 45, 61, 94 } },
	{ at = 0.54, pose = { 1.24, -1.04, -1.9, 45, 66, 96 } },
	{ at = 0.88, pose = BUTTERFLY_REST },
}
-- Taken out: folded; the wrist cocks back and whips it open (InspectPose.Draws has it unfold).
local BUTTERFLY_DRAW: Draw = {
	From = { 0.8, -1.45, -1.3, 10, 50, -30 },
	Path = {
		{ at = 0.15, pose = { 0.52, -0.62, -1.7, 66, 40, -20 } },
		{ at = 0.29, pose = { 0.48, -0.52, -1.92, 22, 26, -14 } },
		{ at = 0.45, pose = { 0.56, -0.56, -1.82, 62, 28, -14 } },
		{ at = DRAW_TIME, pose = BUTTERFLY_REST },
	},
}

KnifeSwing.Styles = {
	Slash = { Rest = REST, Swings = { FOREHAND, BACKHAND }, Draw = DRAW, Low = 0.54, Lean = Vector3.new(-0.9, 1, 1.5) },
	Stab = { Rest = STAB_REST, Swings = { JAB, HOOK_STAB }, Draw = STAB_DRAW, Low = 0.4, Lean = Vector3.new(-1, 0.3, 0.5) },
	Hook = { Rest = HOOK_REST, Swings = { HOOK_LEFT, HOOK_RIGHT }, Low = 0.54, Lean = Vector3.new(-0.9, 1, 1.7) },
	Combat = {
		Rest = COMBAT_REST,
		Swings = { HACK, HACK_BACK },
		Draw = COMBAT_DRAW,
		Low = 0.54,
		Lean = Vector3.new(-1, 1, 1.6),
		Marks = { "Hook", "Hook" },
	},
	Butterfly = {
		Rest = BUTTERFLY_REST,
		Swings = { FLICK, FLICK_BACK },
		Draw = BUTTERFLY_DRAW,
		Low = 0.54,
		Lean = Vector3.new(-0.7, 0.85, 1.3),
		Marks = { "Slash", "Slash" },
	},
} :: { [string]: Style }

local COMBO = 1 -- a swing this soon (seconds) after the last is the next one

KnifeSwing.Rest = REST
KnifeSwing.Low = 0.54

-- The style of that name, or the plain slashes.
function KnifeSwing.style(name: any): Style
	return KnifeSwing.Styles[name] or KnifeSwing.Styles.Slash
end

-- What the swing of a knife of that style is like, for what it does to a wall: "Slash", "Stab" or "Hook".
function KnifeSwing.mark(style: string, which: number): string
	local marks = KnifeSwing.style(style).Marks
	return if marks then marks[which] or marks[1] else style
end

-- Taking out a knife that spins (KnifeConfig: Spin), driven by the hand: the wrist cocks back, whips round (the knife
-- going with it, about the finger) and lets it fly on round the finger while it comes back. Returns how far in it is
-- (0 to 1, eased, for coming up from low), the angle the knife has turned and the angle the hand has (radians, about
-- the side of the blade). `turns` below 0: the other way round.
KnifeSwing.DrawTime = DRAW_TIME
local COCK, WHIP = math.rad(30), math.rad(60) -- how far the wrist cocks back and whips through
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
function KnifeSwing.spin(elapsed: number, turns: number): (number, number, number)
	local x = math.clamp(elapsed / KnifeSwing.DrawTime, 0, 1)
	local way = -math.sign(turns)
	local hand = if x < 0.18
		then -COCK * smooth(x / 0.18)
		elseif x < 0.36 then -COCK + (COCK + WHIP) * smooth((x - 0.18) / 0.18)
		else WHIP * (1 - smooth((x - 0.36) / 0.64))
	local flight = math.clamp((x - 0.3) / 0.7, 0, 1) -- the knife going on round by itself, slowing as it is caught
	local spun = 2 * math.pi * math.abs(turns) * (1 - (1 - flight) ^ 2)
	return 1 - (1 - x) ^ 3, way * (hand + spun), way * hand
end

-- Where a pose has the knife, seen from the eyes. With `style`, as that style turns it in the hand (Turn).
function KnifeSwing.blade(pose: Pose, style: Style?): CFrame
	local place = CFrame.new(pose[1], pose[2], pose[3])
		* CFrame.fromEulerAnglesYXZ(math.rad(pose[4]), math.rad(pose[5]), math.rad(pose[6]))
		* FORWARD
	return if style and style.Turn then place * style.Turn else place
end

KnifeSwing.Styles.Hook.Turn = FORWARD:Inverse() * FIST * HOOK_IN_FIST
KnifeSwing.Styles.Hook.Hold = HOOK_IN_FIST:Inverse()

-- `style`: a name from KnifeSwing.Styles (KnifeConfig skins' Style).
function KnifeSwing.new(style: string?): Swinger
	local chosen = KnifeSwing.style(style)
	return { style = chosen, swungAt = -math.huge, which = 1, backhand = false, pose = chosen.Rest, startPose = chosen.Rest, turning = nil }
end

-- Takes it out: up into view the way its style does (Draw).
function KnifeSwing.draw(swinger: Swinger)
	local draw = swinger.style.Draw
	if draw then
		swinger.drawnAt = os.clock()
		swinger.startPose = draw.From
	end
end

-- Starts a swing, from wherever the knife is.
function KnifeSwing.swing(swinger: Swinger)
	local now = os.clock()
	-- one soon after the last is the next of the style's swings, in turn; otherwise the first again
	swinger.which = if now - swinger.swungAt < COMBO then swinger.which % #swinger.style.Swings + 1 else 1
	swinger.backhand = swinger.which % 2 == 0
	swinger.swungAt = now
	swinger.drawnAt = nil
	swinger.startPose = swinger.pose
	swinger.turning = nil
	swinger.held = nil
end

-- Where the knife is now: a curve through the swing's places (Catmull-Rom), so it never stops on one. `again`: another
-- swing is coming right after this one.
function KnifeSwing.step(swinger: Swinger, again: boolean): Pose
	local drawing = swinger.drawnAt ~= nil and swinger.style.Draw or nil
	local elapsed = os.clock() - (if drawing then swinger.drawnAt :: number else swinger.swungAt + (swinger.held or 0))
	local swings = swinger.style.Swings
	local rest = swinger.style.Rest
	local path = if drawing then drawing.Path else swings[swinger.which] or swings[1]
	local last = #path
	if elapsed >= path[last].at then
		swinger.pose = rest
		swinger.drawnAt = nil
		return rest
	end
	local function at(index: number): (number, Pose)
		if index < 1 then
			return 0, swinger.startPose
		end
		if index == last - 1 and swinger.turning then
			return path[index].at, swings[swinger.which % #swings + 1][1].pose
		end
		return path[index].at, path[index].pose
	end
	local index = 1
	while elapsed > path[index].at do
		index += 1
	end
	if index == last - 1 and swinger.turning == nil and not drawing then
		swinger.turning = again -- the hand turns now, ready for the next swing
	end
	local t1, from = at(index - 1)
	local t2, to = at(index)
	local span = t2 - t1
	local x = (elapsed - t1) / span
	local result = {}
	for i = 1, #rest do
		-- how fast it goes through each end; still at the very start and end
		local v1, v2 = 0, 0
		if index > 1 then
			local t0, before = at(index - 2)
			v1 = (to[i] - before[i]) / (t2 - t0)
		end
		if index < last then
			local t3, after = at(index + 1)
			v2 = (after[i] - from[i]) / (t3 - t1)
		end
		local x2, x3 = x * x, x * x * x
		result[i] = (2 * x3 - 3 * x2 + 1) * from[i] + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * to[i] + (x3 - x2) * span * v2
	end
	swinger.pose = result
	return result
end

return KnifeSwing
