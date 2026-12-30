-- How each kind of knife is swung (KnifeConfig.Skins says which), the same for your own arms (KnifeController) and for
-- how other people see you (CharacterPose): where the knife is at every moment of a swing, as seen from the eyes. Each
-- style has two or three swings, one coming right after the other, and round again.local KnifeSwing = {}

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
	loose: Pose?, -- where the empty hand is now (Style's Loose), and where it was as this swing began
	looseFrom: Pose?,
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
	OneWay: boolean?, -- all its swings go the same way across, right to left
	Flows: boolean?, -- a swing right after another goes on from Rest without stopping there
	-- the empty left hand beside it: where that is held ready and what it does in each swing, { right, up, back, pitch, yaw,
	-- roll, curl }: at no turn the fingers point forward with the palm down, and curl 1 bends them in. The arms of such a
	-- style go the way the hands do, so that the wrists hardly bend (KnifeController)
	Loose: { Rest: Pose, Swings: { Path } }?,
	Rigid: boolean?, -- the hand never moves on the handle: it goes round with the knife
	Cut: { ways: { { Vector3 } }, from: number, to: number }?, -- its cut in the air (KnifeArc) and on a wall: where that begins, its
	-- middle and its end for each swing, as seen from the eyes, and when
	Lands: number?, -- seconds into it that it hits; without, at once (KnifeService)
	Both: { from: number, on: number, off: number, back: number }?, -- the left hand comes to the right one from then on, is on it
	-- until `off`, and back in its own place at `back`
}

local DRAW_TIME = 0.65 -- seconds taking a knife out takes, before it can be swung; as for guns (GunConfig: RackTime)

local REST: Pose = { 0.62, -0.62, -1.75, 62, 24, 0 }

-- Where the knife is at each moment (seconds). It is laid flat as it is drawn back, then the arm carries it
-- across with the blade level, on past the target and slowly back. It runs smoothly through every place, from wherever
-- it is at the start.
local FOREHAND: Path = { -- right to left, palm up, with the blade out to the right
	{ at = 0.12, pose = { 0.9, -0.56, -1.6, 6, -88, -104 } },
	{ at = 0.17, pose = { 0.62, -0.5, -1.95, 4, -76, -112 } },
	{ at = 0.215, pose = { 0.08, -0.5, -2.15, 4, -54, -114 } },
	{ at = 0.275, pose = { -0.48, -0.55, -1.9, 6, -34, -110 } },
	{ at = 0.37, pose = { -0.6, -0.62, -1.7, 10, -28, -102 } },
	{ at = 0.54, pose = { -0.55, -0.68, -1.66, 14, -26, -94 } }, -- low until the next swing could begin (Config.Interval)
	{ at = 0.88, pose = REST },
}
local BACKHAND: Path = { -- and left to right
	{ at = 0.1, pose = { -0.55, -0.62, -1.6, 6, 94, 108 } },
	{ at = 0.155, pose = { -0.25, -0.54, -1.95, 4, 78, 114 } },
	{ at = 0.2, pose = { 0.3, -0.51, -2.15, 4, 54, 116 } },
	{ at = 0.26, pose = { 0.85, -0.52, -1.9, 6, 32, 110 } },
	{ at = 0.36, pose = { 0.95, -0.57, -1.7, 10, 28, 102 } },
	{ at = 0.54, pose = { 0.92, -0.62, -1.66, 14, 26, 94 } },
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
	{ at = 0.13, pose = { 0.18, -0.42, -2.55, 6, 14, 80 } }, -- and in
	{ at = 0.22, pose = { 0.19, -0.43, -2.48, 7, 15, 80 } },
	{ at = 0.4, pose = { 0.42, -0.52, -1.85, 10, 24, 72 } },
	{ at = 0.54, pose = { 0.48, -0.52, -1.78, 11, 26, 70 } },
	{ at = 0.8, pose = STAB_REST },
}
local HOOK_STAB: Path = {
	{ at = 0.07, pose = { 0.85, -0.45, -1.45, 14, 48, 55 } },
	{ at = 0.13, pose = { 0.02, -0.36, -2.45, 6, 4, 75 } },
	{ at = 0.22, pose = { -0.02, -0.38, -2.4, 7, 2, 78 } },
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
-- Its slashes cut with the hook. Across from the right with the palm to the floor, the blade out below the little
-- finger and its edge to the front; coming back a rising hook, the blade turned out ahead and the knuckles leading.
local HOOK_REST: Pose = { 0.52, -0.4, -1.75, 20, 25, -50 }
local DOWN_SLASH: Path = {
	{ at = 0.12, pose = { 0.95, -0.3, -1.55, 7, -29, 59 } },
	{ at = 0.17, pose = { 0.6, -0.38, -1.95, 0, -14, 73 } },
	{ at = 0.215, pose = { 0.05, -0.45, -2.15, 0, 11, 76 } },
	{ at = 0.275, pose = { -0.45, -0.55, -1.95, 0, 31, 76 } },
	{ at = 0.37, pose = { -0.6, -0.62, -1.75, -3, 55, 76 } },
	{ at = 0.54, pose = { -0.55, -0.64, -1.7, 0, 53, 71 } },
	{ at = 0.88, pose = HOOK_REST },
}
local ACROSS_SLASH: Path = { -- back the other way, palm still down, the blade pointing the way it goes
	{ at = 0.13, pose = { -0.42, -0.62, -1.65, 6, 61, 71 } },
	{ at = 0.18, pose = { -0.2, -0.53, -2.0, 0, 27, 73 } },
	{ at = 0.225, pose = { 0.25, -0.45, -2.15, 0, 0, 73 } },
	{ at = 0.28, pose = { 0.7, -0.35, -1.95, 3, -22, 73 } },
	{ at = 0.38, pose = { 0.95, -0.3, -1.75, 3, -29, 71 } },
	{ at = 0.56, pose = { 0.9, -0.32, -1.72, 0, -27, 68 } },
	{ at = 0.88, pose = HOOK_REST },
}
local UP_SLASH: Path = {
	{ at = 0.1, pose = { 0.75, -0.85, -1.55, 21, 11, 4 } },
	{ at = 0.155, pose = { 0.35, -0.55, -2.0, 50, 27, 27 } },
	{ at = 0.2, pose = { 0, -0.25, -2.1, 66, 63, 92 } },
	{ at = 0.26, pose = { -0.3, 0.0, -1.95, 45, 98, 132 } },
	{ at = 0.36, pose = { -0.4, 0.05, -1.8, 38, 105, 133 } },
	{ at = 0.54, pose = { -0.35, 0.0, -1.78, 38, 105, 133 } },
	{ at = 0.88, pose = HOOK_REST },
}
-- The fist at no turn, in camera space: the wrist (its +Y) back toward the eyes and the thumb (its -Z) up.
local FIST = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
local RING_GRIP = Vector3.new(0, -0.073, -0.012) -- the middle of the handle in the fist, for its ring to be on the index finger (studs)
-- The karambit in the fist (in the fist's space): toward the ring is toward the thumb, its spine toward the wrist.
local HOOK_IN_FIST = CFrame.fromMatrix(RING_GRIP, -Vector3.zAxis, Vector3.yAxis)

-- The combat knife: heavy. Hacked down from over the shoulder to the left hip, ripped back up the same way, then run
-- straight in and twisted.
local COMBAT_REST: Pose = { 0.6, -0.6, -1.75, 64, 28, -10 }
local HACK: Path = {
	{ at = 0.11, pose = { 0.9, -0.2, -1.5, 78, -30, -40 } },
	{ at = 0.165, pose = { 0.6, -0.3, -1.9, 52, -34, -46 } },
	{ at = 0.21, pose = { 0.12, -0.45, -2.1, 26, -20, -52 } },
	{ at = 0.27, pose = { -0.32, -0.62, -1.9, 4, 30, -50 } },
	{ at = 0.37, pose = { -0.45, -0.7, -1.72, 2, 52, -42 } },
	{ at = 0.54, pose = { -0.4, -0.72, -1.68, 10, 52, -34 } },
	{ at = 0.88, pose = COMBAT_REST },
}
local RIP: Path = {
	{ at = 0.1, pose = { -0.45, -0.7, -1.6, 4, 66, 110 } },
	{ at = 0.155, pose = { -0.15, -0.58, -1.98, 10, 56, 122 } },
	{ at = 0.2, pose = { 0.32, -0.42, -2.12, 26, 36, 130 } },
	{ at = 0.26, pose = { 0.78, -0.26, -1.9, 50, 0, 122 } },
	{ at = 0.36, pose = { 0.92, -0.2, -1.72, 58, -18, 104 } },
	{ at = 0.54, pose = { 0.86, -0.3, -1.68, 54, -6, 70 } },
	{ at = 0.9, pose = COMBAT_REST },
}
local THRUST: Path = {
	{ at = 0.08, pose = { 0.72, -0.62, -1.35, 14, 18, -16 } },
	{ at = 0.145, pose = { 0.18, -0.5, -2.55, 16, 18, -66 } },
	{ at = 0.24, pose = { 0.18, -0.51, -2.5, 17, 19, -104 } }, -- twisted
	{ at = 0.4, pose = { 0.42, -0.57, -1.9, 26, 24, -44 } },
	{ at = 0.54, pose = { 0.56, -0.6, -1.78, 42, 30, -20 } },
	{ at = 0.82, pose = COMBAT_REST },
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

-- The butterfly knife: light and quick, all in the wrist. Flicked up across from the low right, back down the same way,
-- then a jab with the palm down.
local BUTTERFLY_REST: Pose = { 0.6, -0.6, -1.75, 54, 30, -16 }
local FLICK: Path = {
	{ at = 0.09, pose = { 0.92, -0.72, -1.55, 0, -70, -112 } },
	{ at = 0.145, pose = { 0.6, -0.58, -1.95, 8, -62, -122 } },
	{ at = 0.19, pose = { 0.1, -0.44, -2.1, 20, -40, -128 } },
	{ at = 0.25, pose = { -0.36, -0.34, -1.9, 34, -4, -122 } },
	{ at = 0.35, pose = { -0.46, -0.32, -1.72, 40, 14, -108 } },
	{ at = 0.54, pose = { -0.42, -0.4, -1.68, 40, 20, -90 } },
	{ at = 0.88, pose = BUTTERFLY_REST },
}
local FLICK_BACK: Path = {
	{ at = 0.09, pose = { -0.45, -0.26, -1.55, 44, 50, 62 } },
	{ at = 0.145, pose = { -0.15, -0.34, -1.95, 34, 54, 60 } },
	{ at = 0.19, pose = { 0.3, -0.46, -2.1, 20, 44, 58 } },
	{ at = 0.25, pose = { 0.72, -0.58, -1.9, 6, 10, 52 } },
	{ at = 0.35, pose = { 0.85, -0.66, -1.72, 8, -14, 44 } },
	{ at = 0.54, pose = { 0.82, -0.66, -1.68, 20, -6, 24 } },
	{ at = 0.88, pose = BUTTERFLY_REST },
}
local POKE: Path = {
	{ at = 0.07, pose = { 0.66, -0.5, -1.35, 16, 24, 50 } },
	{ at = 0.13, pose = { 0.16, -0.46, -2.5, 16, 18, 84 } },
	{ at = 0.21, pose = { 0.18, -0.47, -2.44, 17, 19, 84 } },
	{ at = 0.38, pose = { 0.42, -0.54, -1.88, 28, 24, 30 } },
	{ at = 0.54, pose = { 0.56, -0.6, -1.78, 46, 30, -6 } },
	{ at = 0.8, pose = BUTTERFLY_REST },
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

-- A knife held in a closed fist, which never moves on its handle (Rigid): how it is held ready, low on the right with the
-- blade across to the left and the back of the hand up, the empty hand beside it; and taken out, up from below with the
-- blade to the left, over to the right and back. All its angles come from the arm turning over and a little from the wrist.
local FIST_REST: Pose = { 0.66, -0.59, -0.9, 21, 89, -198 }
local LOOSE_REST: Pose = { -0.63, -0.46, -1.33, 6, -27, -12, 0 }
local FIST_DRAW: Draw = {
	From = { 0.15, -1.32, -1.27, 13, 111, -191 },
	Path = {
		{ at = 0.14, pose = { 0.28, -0.74, -1.29, 3, 117, -190 } },
		{ at = 0.3, pose = { 1.12, -0.62, -0.95, 11, 74, -197 } },
		{ at = 0.4, pose = { 1.1, -0.54, -0.95, 11, 76, -197 } },
		{ at = DRAW_TIME, pose = FIST_REST },
	},
}
-- The plain knife in first person (KnifeConfig: Swing), three in turn: back past the right edge of the view and jabbed
-- straight in; low on the left behind the other hand, then up into the middle with the palm turned up; and a backhand cut
-- from the left edge right across, the arm lying level behind it. Each is quick, then hangs where it ended.
local WIDE_JAB: Path = {
	{ at = 0.065, pose = { 1.5, -0.25, -0.92, 4, 25, -187 } }, -- drawn back
	{ at = 0.13, pose = { 1.08, -0.57, -1.71, 31, 78, -219 } }, -- in
	{ at = 0.2, pose = { 1.08, -0.57, -1.37, 29, 61, -222 } },
	{ at = 0.38, pose = { 1.15, -0.59, -1.34, 28, 69, -225 } },
	{ at = 0.54, pose = { 1.15, -0.59, -1.34, 28, 69, -225 } },
	{ at = 0.92, pose = FIST_REST },
}
local WIDE_THRUST: Path = {
	{ at = 0.08, pose = { -0.55, -1.03, -1, 62, -29, -106 } }, -- down on the left
	{ at = 0.115, pose = { -0.56, -0.83, -0.94, 45, -37, -117 } },
	{ at = 0.155, pose = { -0.09, -0.31, -1.63, 28, -15, -91 } }, -- up and in
	{ at = 0.23, pose = { -0.09, -0.31, -1.63, 28, -15, -91 } },
	{ at = 0.36, pose = { -0.33, -0.52, -1.29, 27, -22, -95 } },
	{ at = 0.54, pose = { -0.28, -0.49, -1.29, 27, -25, -96 } },
	{ at = 0.95, pose = FIST_REST },
}
local WIDE_CUT: Path = {
	{ at = 0.085, pose = { -0.54, -0.5, -1.43, 11, 140, -187 } }, -- right over to the left
	{ at = 0.16, pose = { -0.12, -0.27, -1.47, 2, 132, -188 } },
	{ at = 0.215, pose = { 0.75, -0.42, -1.34, 33, -12, -171 } }, -- across
	{ at = 0.28, pose = { 1.08, -0.52, -1.3, 33, -54, -159 } },
	{ at = 0.4, pose = { 1.08, -0.52, -1.3, 33, -54, -159 } },
	{ at = 0.54, pose = { 1.07, -0.64, -1.22, 31, -37, -158 } },
	{ at = 0.95, pose = FIST_REST },
}
-- What the empty hand does meanwhile: up in front as the knife is drawn back, out of its way as it comes.
local LOOSE_JAB: Path = {
	{ at = 0.07, pose = { -0.57, -0.41, -1.01, 28, -76, -54, 0 } },
	{ at = 0.17, pose = { -0.97, -0.6, -1.31, 3, -15, 1, 0.4 } },
	{ at = 0.54, pose = { -0.97, -0.6, -1.31, 3, -15, 1, 0.4 } },
	{ at = 0.9, pose = LOOSE_REST },
}
local LOOSE_THRUST: Path = {
	{ at = 0.075, pose = { -0.51, -0.44, -1, 20, -62, -30, 0.65 } },
	{ at = 0.12, pose = { -1.17, -0.6, -1.31, 7, -2, 4, 0.8 } },
	{ at = 0.18, pose = { -1.2, -0.63, -1.31, 9, -9, 5, 1 } },
	{ at = 0.36, pose = { -1.1, -0.63, -1.3, 9, -16, 3, 1 } },
	{ at = 0.54, pose = { -1.1, -0.63, -1.3, 9, -16, 3, 1 } },
	{ at = 0.95, pose = LOOSE_REST },
}
local LOOSE_CUT: Path = {
	{ at = 0.05, pose = { -0.64, -0.75, -0.99, -17, -29, 5, 0.3 } },
	{ at = 0.13, pose = { -0.45, -0.54, -0.93, 16, -75, -43, 0.15 } },
	{ at = 0.21, pose = { -0.45, -0.54, -0.93, 16, -75, -43, 0.15 } },
	{ at = 0.4, pose = { -0.97, -0.6, -1.31, 3, -15, 1, 0.4 } },
	{ at = 0.95, pose = LOOSE_REST },
}

-- Its heavy attack, a jab with both hands: drawn back to the chest, where the other hand closes round this one, then
-- driven straight in at the middle of the view, where it stays for a moment.
local HEAVY: Path = {
	{ at = 0.09, pose = { 0.29, -0.67, -1.5, 48, -1, -79 } },
	{ at = 0.19, pose = { 0.24, -0.59, -1.3, 42, 2, -82 } },
	{ at = 0.25, pose = { 0.11, -0.51, -1.77, 32, -1, -87 } },
	{ at = 0.295, pose = { -0.04, -0.46, -2.2, 25, -9, -87 } },
	{ at = 0.38, pose = { -0.09, -0.46, -2.26, 25, -12, -78 } },
	{ at = 0.56, pose = { 0, -0.5, -2.12, 30, -7, -85 } },
	{ at = 0.8, pose = { 0.34, -0.62, -1.73, 50, -5, -84 } },
	{ at = 1.2, pose = FIST_REST },
}

KnifeSwing.Styles = {
	Heavy = {
		Rest = FIST_REST,
		Swings = { HEAVY },
		Low = 0.9,
		Lean = Vector3.zero,
		Marks = { "Stab" },
		Loose = { Rest = LOOSE_REST, Swings = {} },
		Rigid = true,
		Cut = {
			ways = { { Vector3.new(0.12, -0.5, -2.4), Vector3.new(0.05, -0.24, -3.7), Vector3.new(0, -0.08, -5) } },
			from = 0.24,
			to = 0.32,
		},
		Lands = 0.3,
		Both = { from = 0.03, on = 0.19, off = 0.62, back = 0.95 },
	},
	Wide = {
		Rest = FIST_REST,
		Swings = { WIDE_JAB, WIDE_THRUST, WIDE_CUT },
		Draw = FIST_DRAW,
		Low = 0.54,
		Lean = Vector3.zero,
		Marks = { "Stab", "Stab", "Slash" },
		Loose = { Rest = LOOSE_REST, Swings = { LOOSE_JAB, LOOSE_THRUST, LOOSE_CUT } },
		Rigid = true,
		Cut = {
			ways = {
				{ Vector3.new(0.75, -0.5, -1.7), Vector3.new(0.3, -0.25, -3.2), Vector3.new(0, -0.08, -5) },
				{ Vector3.new(-0.25, -0.6, -1.7), Vector3.new(-0.1, -0.28, -3.2), Vector3.new(0, -0.08, -5) },
				{ Vector3.new(-2, -0.25, -2.2), Vector3.new(0, 0.02, -2.75), Vector3.new(2, -0.35, -2.2) },
			},
			from = 0.1,
			to = 0.22,
		},
	},
	Slash = { Rest = REST, Swings = { FOREHAND, BACKHAND }, Draw = DRAW, Low = 0.54, Lean = Vector3.new(-0.35, 0.7, 1.1) },
	Stab = { Rest = STAB_REST, Swings = { JAB, HOOK_STAB }, Draw = STAB_DRAW, Low = 0.4, Lean = Vector3.new(-0.8, 0.25, 0.4) },
	Hook = { Rest = HOOK_REST, Swings = { DOWN_SLASH, ACROSS_SLASH, UP_SLASH }, Low = 0.54, Lean = Vector3.new(-0.5, 0.7, 1.3) },
	Combat = {
		Rest = COMBAT_REST,
		Swings = { HACK, RIP, THRUST },
		Draw = COMBAT_DRAW,
		Low = 0.54,
		Lean = Vector3.new(-0.8, 0.7, 1.2),
		Marks = { "Hook", "Hook", "Stab" },
	},
	Butterfly = {
		Rest = BUTTERFLY_REST,
		Swings = { FLICK, FLICK_BACK, POKE },
		Draw = BUTTERFLY_DRAW,
		Low = 0.54,
		Lean = Vector3.new(0.3, 0.6, 1),
		Marks = { "Slash", "Slash", "Stab" },
	},
} :: { [string]: Style }

local COMBO = 1 -- a swing this soon (seconds) after the last is the next one

KnifeSwing.Rest = REST
KnifeSwing.Low = 0.54

-- The style of that name, or the plain slashes.
function KnifeSwing.style(name: any): Style
	return KnifeSwing.Styles[name] or KnifeSwing.Styles.Slash
end

-- The two-handed jab on someone's body, which holds the knife the same way whichever swing it is: it ends as those do.
local onBody = table.clone(KnifeSwing.Styles.Heavy)
onBody.Rest, onBody.Swings = REST, { table.clone(HEAVY) }
onBody.Swings[1][#HEAVY] = { at = HEAVY[#HEAVY].at, pose = REST }
KnifeSwing.Styles.HeavySeen = onBody

-- The name of the style a body swings in, for one that is swung in `style` in first person.
function KnifeSwing.seen(style: string?): string?
	return if style and KnifeSwing.Styles[style .. "Seen"] then style .. "Seen" else style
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

-- Starts a swing, from wherever the knife is. `name`: the style it is, if it may be another than the last was.
function KnifeSwing.swing(swinger: Swinger, name: string?)
	local now = os.clock()
	local chosen = name and KnifeSwing.Styles[name]
	if chosen and chosen ~= swinger.style then
		swinger.style = chosen
		swinger.swungAt = -math.huge -- it begins with the first of these
	end
	if swinger.style.Flows then
		KnifeSwing.step(swinger, true) -- where it has got to since the last frame, not to stand still for this one
	end
	-- one soon after the last is the next of the style's swings, in turn; otherwise the first again
	swinger.which = if now - swinger.swungAt < COMBO then swinger.which % #swinger.style.Swings + 1 else 1
	swinger.backhand = swinger.which % 2 == 0 and not swinger.style.OneWay
	swinger.swungAt = now
	swinger.drawnAt = nil
	swinger.startPose = swinger.pose
	swinger.looseFrom = swinger.loose
	swinger.turning = nil
	swinger.held = nil
end

-- A curve through places (Catmull-Rom): where it is `elapsed` seconds in, between the one before `index` and that one.
-- `at` gives each place and when it is there. `flows`: it is already on its way as it begins.
local function between(at: (number) -> (number, Pose), index: number, last: number, elapsed: number, flows: boolean?): Pose
	local t1, from = at(index - 1)
	local t2, to = at(index)
	local span = t2 - t1
	local x = (elapsed - t1) / span
	local result = {}
	for i = 1, #from do
		-- how fast it goes through each end; still at the very start and end
		local v1, v2 = if index == 1 and flows then (to[i] - from[i]) / span else 0, 0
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
	return result
end

-- Where the knife is now: a curve through the swing's places, so it never stops on one. `again`: another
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
		if index == last - 1 and swinger.turning and not swinger.style.Flows then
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
	local result = between(at, index, last, elapsed, swinger.style.Flows)
	swinger.pose = result
	return result
end

-- Where the empty left hand is now, for a style that has one (Loose): along its own places in the same way.
function KnifeSwing.loose(swinger: Swinger): Pose
	local loose = swinger.style.Loose :: { Rest: Pose, Swings: { Path } }
	local path = loose.Swings[swinger.which]
	local elapsed = os.clock() - swinger.swungAt - (swinger.held or 0)
	local result = loose.Rest
	if path and elapsed < path[#path].at then
		local index = 1
		while elapsed > path[index].at do
			index += 1
		end
		result = between(function(key: number): (number, Pose)
			if key < 1 then
				return 0, swinger.looseFrom or loose.Rest
			end
			return path[key].at, path[key].pose
		end, index, #path, elapsed)
	end
	swinger.loose = result
	return result
end

return KnifeSwing
