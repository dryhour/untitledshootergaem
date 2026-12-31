-- How each kind of knife is swung (KnifeConfig.Skins says which), the same for your own arms (KnifeController) and for
-- how other people see you (CharacterPose): where the knife is at every moment of a swing, as seen from the eyes. Each
-- style has two or three swings, one coming right after the other, and round again.
local KnifeSwing = {}

local FORWARD = CFrame.Angles(0, -math.pi / 2, 0) -- the models' blades point along -X

-- A place for the knife: { right, up, back (studs, in camera space), pitch, yaw, roll (degrees) }. The blade points
-- forward at no pitch or yaw; pitch raises it, yaw turns it left, and a roll of 90 lays it flat with the palm down
-- (a little more shows you its side, which would otherwise be edge-on). A seventh, if there is one, turns it over in the
-- hand: 1 is all the way, pointing out past the little finger (first person only: KnifeController; none is 0).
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
	late: number?, -- seconds into it before the last one's flip is over (Style's Flips); nil if that was, and that flip itself
	flip: any?, -- (InspectPose.flip)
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
	Over: Vector3?, -- where on it a knife is turned over in the hand (a Pose's seventh), if not where the plain one is
	Follows: boolean?, -- without a left hand (Loose), its one arm goes the way the hand does all the same (KnifeController)
	Cut: { ways: { { Vector3 } }, from: number, to: number, tip: number, drop: number?, times: { { number } }, stays: boolean? }?, -- its cut in the air (KnifeArc) and on a wall: where that begins, its
	-- middle and its end for each swing, as seen from the eyes, and when. Your own runs along behind the tip of the blade, `tip`
	-- studs from where it is held (and `drop` below that line, for a blade that curves), between those `times` of each swing; `stays`: it ends where the blade struck, and does not come
	-- back with that
	Lands: number?, -- seconds into it that it hits; without, at once (KnifeService)
	Strikes: { number }?, -- seconds into each swing that the blade gets there, for its mark on a wall, if not as usual (KnifeController)
	Both: { from: number, on: number, off: number, back: number }?, -- the left hand comes to the right one from then on, is on it
	-- until `off`, and back in its own place at `back`
	Flips: { string }?, -- what the knife does in the hand on the way back from each swing (InspectPose.Flips), in first person
	Waits: number?, -- a swing that has a flip of its own in it from the start: if the last one's isn't over yet, the knife is
	-- first brought back to Rest, and has made up for that by this many seconds in
	Thrust: { from: number, on: number, off: number, back: number }?, -- and the right hand slides round on the handle, to
	-- hold it as one does to stab, its thumb behind the blade (HandGrips: Thrust), at such moments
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
-- The T-dagger, held in the fist with the blade out between the fingers. All of it is jabs: straight in from the right,
-- then from over on the left, then over the top with the fist upright. The right button's comes up from below, the palm to
-- us, and goes in as far as the arm does. In all of them the point is on the middle of the view all the way, drawn back too.
local STAB_REST: Pose = { 0.65, -0.6, -1.54, 31, 37, 100 } -- the fist turned over, so the blade's flat shows past it
local JAB: Path = {
	{ at = 0.06, pose = { 1.1, -0.67, -1.37, 19, 34, 99 } },
	{ at = 0.115, pose = { 1.48, -0.64, -1.18, 13, 33, 99 } }, -- drawn back beside us, the point on the middle
	{ at = 0.15, pose = { 1.06, -0.37, -2.02, 11, 34, 109 } },
	{ at = 0.178, pose = { 0.51, -0.27, -2.92, 17, 35, 107 } }, -- straight out to the middle, the arm nearly straight
	{ at = 0.222, pose = { 0.84, -0.43, -2.29, 15, 33, 108 } }, -- springs back
	{ at = 0.31, pose = { 0.76, -0.4, -2.42, 16, 33, 108 } },
	{ at = 0.54, pose = { 0.88, -0.49, -2.13, 18, 35, 111 } },
	{ at = 0.75, pose = { 0.75, -0.58, -1.75, 24, 36, 104 } },
	{ at = 0.92, pose = STAB_REST },
}
local CROSS_JAB: Path = {
	{ at = 0.075, pose = { 0.02, -0.85, -1.52, 30, 1, 59 } },
	{ at = 0.125, pose = { -0.59, -0.89, -1.52, 22, -13, 54 } }, -- drawn back over on the left
	{ at = 0.158, pose = { -0.49, -0.63, -2.08, 21, -17, 61 } },
	{ at = 0.195, pose = { -0.15, -0.4, -2.82, 26, -10, 66 } }, -- and in from there
	{ at = 0.24, pose = { -0.3, -0.57, -2.28, 23, -13, 66 } }, -- springs back
	{ at = 0.33, pose = { -0.25, -0.53, -2.4, 24, -12, 67 } },
	{ at = 0.54, pose = { -0.03, -0.65, -2.13, 27, -1, 77 } },
	{ at = 0.74, pose = { 0.37, -0.66, -1.83, 33, 21, 88 } },
	{ at = 0.98, pose = STAB_REST },
}
local HIGH_JAB: Path = {
	{ at = 0.07, pose = { 0.92, -0.28, -1.39, 8, 27, 63 } },
	{ at = 0.125, pose = { 1.02, 0.07, -1.32, -2, 24, 16 } }, -- drawn back, high on the right, the fist upright
	{ at = 0.158, pose = { 0.69, 0.08, -1.97, -2, 23, 33 } },
	{ at = 0.19, pose = { 0.18, -0.02, -2.78, 1, 12, 16 } }, -- over the top and down into the middle
	{ at = 0.24, pose = { 0.52, -0.02, -2.23, 1, 21, 28 } }, -- springs back
	{ at = 0.33, pose = { 0.47, -0.07, -2.34, 3, 21, 35 } },
	{ at = 0.54, pose = { 0.6, -0.37, -2.12, 15, 25, 66 } },
	{ at = 0.76, pose = { 0.66, -0.59, -1.8, 26, 34, 97 } },
	{ at = 1, pose = STAB_REST },
}
local UPPERCUT: Path = {
	{ at = 0.08, pose = { 0.39, -0.96, -1.39, 35, 17, 24 } },
	{ at = 0.17, pose = { 0.11, -1.09, -1.12, 33, 4, -40 } }, -- down out of sight, the fist turned palm up
	{ at = 0.215, pose = { 0.02, -1.07, -1.07, 30, 1, -54 } },
	{ at = 0.262, pose = { -0.1, -0.71, -2.01, 25, -4, -43 } },
	{ at = 0.3, pose = { -0.05, -0.34, -2.88, 21, -4, -42 } }, -- up into the middle, as far as the arm goes
	{ at = 0.345, pose = { -0.05, -0.3, -2.99, 19, -4, -42 } },
	{ at = 0.42, pose = { -0.04, -0.34, -2.86, 21, -2, -41 } },
	{ at = 0.58, pose = { 0.15, -0.6, -2.06, 24, 6, -18 } },
	{ at = 0.8, pose = { 0.48, -0.77, -1.6, 33, 24, 50 } },
	{ at = 1.08, pose = STAB_REST },
}

-- Taken out: the fist comes up on its side, punches forward a little as it turns the blade flat, and draws back.
local STAB_DRAW: Draw = {
	From = { 0.85, -1.4, -1.2, -21, 47, -37 },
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
-- Its slashes go from off one side of the view to off the other, the arm carrying the blade round in front with the wrist
-- hardly bent: from high on the right down to the left with the palm to us, the blade leading; back up the same way with the
-- back of the hand up; then a hook punched across, the blade behind the fist with its edge the way it goes.
local HOOK_REST: Pose = { 0.52, -0.4, -1.75, 20, 25, -50 }
local CLAW_LEFT: Path = {
	{ at = 0.11, pose = { 1.6, -0.19, -1.16, 84, -63, -117 } },
	{ at = 0.15, pose = { 1.16, -0.32, -1.6, 64, 0, -74 } },
	{ at = 0.183, pose = { 0.31, -0.47, -1.89, 36, 30, -72 } },
	{ at = 0.215, pose = { -0.53, -0.58, -1.62, 19, 54, -76 } },
	{ at = 0.25, pose = { -1.13, -0.66, -1.19, 12, 75, -79 } },
	{ at = 0.3, pose = { -0.97, -0.67, -1.26, 13, 66, -79 } },
	{ at = 0.4, pose = { -0.88, -0.7, -1.3, 17, 65, -73 } },
	{ at = 0.54, pose = { -0.25, -0.69, -1.49, 37, 53, -58 } },
	{ at = 0.93, pose = HOOK_REST },
}
local CLAW_RIGHT: Path = {
	{ at = 0.12, pose = { -0.99, -0.75, -1.31, 19, 71, 102 } },
	{ at = 0.155, pose = { -0.48, -0.66, -1.71, 17, 49, 105 } },
	{ at = 0.19, pose = { 0.51, -0.5, -2.02, 28, 28, 108 } },
	{ at = 0.222, pose = { 1.43, -0.36, -1.84, 43, -3, 102 } },
	{ at = 0.258, pose = { 2.01, -0.25, -1.35, 55, -34, 82 } },
	{ at = 0.31, pose = { 1.87, -0.28, -1.4, 54, -15, 89 } },
	{ at = 0.4, pose = { 1.78, -0.32, -1.45, 50, -1, 88 } },
	{ at = 0.54, pose = { 1.13, -0.46, -1.6, 50, 26, 15 } },
	{ at = 0.74, pose = { 0.7, -0.48, -1.7, 47, 32, -25 } },
	{ at = 0.97, pose = HOOK_REST },
}
local CLAW_HOOK: Path = {
	{ at = 0.11, pose = { 1.82, -0.52, -1.12, 42, -2, 74 } },
	{ at = 0.15, pose = { 1.38, -0.47, -1.62, 40, 9, 85 } },
	{ at = 0.183, pose = { 0.51, -0.4, -1.98, 30, 27, 101 } },
	{ at = 0.215, pose = { -0.43, -0.39, -1.76, 22, 48, 111 } },
	{ at = 0.25, pose = { -1.09, -0.45, -1.35, 20, 70, 115 } },
	{ at = 0.3, pose = { -0.93, -0.48, -1.4, 19, 63, 111 } },
	{ at = 0.4, pose = { -0.85, -0.52, -1.43, 16, 57, 102 } },
	{ at = 0.54, pose = { -0.34, -0.62, -1.57, 33, 49, 15 } },
	{ at = 0.74, pose = { 0.17, -0.56, -1.68, 41, 41, -25 } },
	{ at = 0.97, pose = HOOK_REST },
}
-- Its heavy attack: raised high on the right, hooked over the top so that its point comes down on the middle, then ripped
-- down through what it is in.
local REAP: Path = {
	{ at = 0.09, pose = { 0.65, -0.11, -1.31, 68, 57, -23 } },
	{ at = 0.18, pose = { 0.8, 0.26, -1.04, 81, 152, 70 } },
	{ at = 0.225, pose = { 0.83, 0.29, -1.02, 81, 162, 80 } },
	{ at = 0.262, pose = { 0.59, 0.26, -1.65, 64, 27, -13 } },
	{ at = 0.3, pose = { 0.35, 0.2, -2.17, 48, 11, -23 } },
	{ at = 0.34, pose = { 0.11, -0.05, -2.13, 28, 24, -22 } },
	{ at = 0.4, pose = { -0.09, -0.49, -1.75, 20, 48, -26 } },
	{ at = 0.46, pose = { -0.31, -0.76, -1.41, 20, 71, -32 } },
	{ at = 0.58, pose = { -0.27, -0.77, -1.41, 26, 67, -33 } },
	{ at = 0.82, pose = { 0.28, -0.6, -1.62, 42, 52, -36 } },
	{ at = 1.1, pose = HOOK_REST },
}
-- The fist at no turn, in camera space: the wrist (its +Y) back toward the eyes and the thumb (its -Z) up.
local FIST = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
local RING_GRIP = Vector3.new(0, -0.073, -0.012) -- the middle of the handle in the fist, for its ring to be on the index finger (studs)
-- The karambit in the fist (in the fist's space): toward the ring is toward the thumb, its spine toward the wrist.
local HOOK_IN_FIST = CFrame.fromMatrix(RING_GRIP, -Vector3.zAxis, Vector3.yAxis)

-- The combat knife: heavy. Its slashes go from off one side of the view to off the other, round in front of us with the arm:
-- hacked down from high on the right to the lower left with the palm up, ripped back up the same way with the back of the
-- hand up, then level across.
local COMBAT_REST: Pose = { 0.71, -0.72, -1.4, 146, -78, -14 }
local HACK: Path = {
	{ at = 0.11, pose = { 1.32, 0.45, -1.04, 149, 55, 31 } },
	{ at = 0.15, pose = { 1.11, 0.23, -1.31, 150, 75, 43 } },
	{ at = 0.183, pose = { 0.48, -0.22, -1.44, 151, 116, 58 } },
	{ at = 0.217, pose = { -0.5, -0.66, -1.36, 153, 164, 90 } },
	{ at = 0.262, pose = { -1.87, -1.06, -1.12, 171, 211, 116 } },
	{ at = 0.315, pose = { -1.72, -1.05, -1.15, 169, 203, 118 } },
	{ at = 0.41, pose = { -1.44, -0.98, -1.16, 161, 194, 123 } },
	{ at = 0.55, pose = { -0.47, -0.93, -1.12, 95, 222, 181 } },
	{ at = 0.72, pose = { 0.28, -0.86, -1.24, 47, 130, 144 } },
	{ at = 0.95, pose = COMBAT_REST },
}
local RIP: Path = {
	{ at = 0.12, pose = { -1.26, -1.2, -1.23, 184, -50, -48 } },
	{ at = 0.155, pose = { -0.69, -1.05, -1.67, 187, -74, -47 } },
	{ at = 0.19, pose = { 0.44, -0.65, -2.03, 177, -99, -32 } },
	{ at = 0.222, pose = { 1.6, -0.26, -2, 166, -142, -28 } },
	{ at = 0.258, pose = { 2.54, 0.04, -1.61, 164, -184, -36 } },
	{ at = 0.31, pose = { 2.37, 0, -1.64, 166, -175, -35 } },
	{ at = 0.4, pose = { 2.15, -0.12, -1.68, 158, -153, -27 } },
	{ at = 0.56, pose = { 1.32, -0.52, -1.56, 151, -103, -18 } },
	{ at = 0.95, pose = COMBAT_REST },
}
local SWEEP: Path = {
	{ at = 0.11, pose = { 1.63, -0.39, -0.93, 158, 62, 33 } },
	{ at = 0.15, pose = { 1.3, -0.39, -1.25, 155, 87, 44 } },
	{ at = 0.183, pose = { 0.51, -0.38, -1.42, 155, 124, 58 } },
	{ at = 0.217, pose = { -0.54, -0.34, -1.37, 155, 164, 88 } },
	{ at = 0.262, pose = { -1.88, -0.34, -1.11, 161, 209, 108 } },
	{ at = 0.315, pose = { -1.75, -0.37, -1.14, 161, 202, 108 } },
	{ at = 0.41, pose = { -1.46, -0.46, -1.15, 155, 191, 113 } },
	{ at = 0.55, pose = { -0.47, -0.83, -1.12, 93, 214, 172 } },
	{ at = 0.72, pose = { 0.28, -0.86, -1.24, 47, 130, 144 } },
	{ at = 0.95, pose = COMBAT_REST },
}
-- Its heavy attack, the plain knife's overhand jab with the one hand: the knife turned over in the fist (a pose's seventh)
-- and taken up to the left, then driven down into the middle of the view, held there, and brought back low on the left.
local PLUNGE: Path = {
	{ at = 0.08, pose = { -0.32, -0.09, -1.26, 160, -53, -6, 0.45 } },
	{ at = 0.165, pose = { -0.99, 0.47, -1.55, 166, -59, -8, 1 } }, -- up on the left
	{ at = 0.235, pose = { -1.05, 0.55, -1.52, 165, -57, -6, 1 } },
	{ at = 0.3, pose = { -0.9, -0.15, -2.12, 180, -73, -17, 1 } }, -- down into the middle
	{ at = 0.345, pose = { -0.71, -0.41, -1.89, 180, -74, -20, 1 } },
	{ at = 0.42, pose = { -0.69, -0.39, -1.93, 180, -74, -20, 1 } },
	{ at = 0.58, pose = { -0.72, -0.44, -1.84, 179, -72, -20, 1 } },
	{ at = 0.74, pose = { -0.74, -0.67, -1.42, 165, -60, -22, 1 } }, -- back, low on the left
	{ at = 0.89, pose = { -0.19, -0.71, -1.19, 155, -51, -11, 0.45 } },
	{ at = 1.02, pose = { 0.41, -0.72, -1.2, 148, -59, -10, 0 } },
	{ at = 1.2, pose = COMBAT_REST },
}
-- Taken out: up from the hip, tossed over off the open hand on the way (InspectPose.Draws).
local COMBAT_DRAW: Draw = {
	From = { 0.83, -1.63, -0.89, 122, -77, -71 },
	Path = {
		{ at = 0.12, pose = { 0.68, -0.87, -1.15, 81, -29, -67 } },
		{ at = 0.2, pose = { 0.62, -0.52, -1.32, 60, -40, -89 } },
		{ at = 0.32, pose = { 0.64, -0.57, -1.25, 66, -41, -88 } },
		{ at = 0.47, pose = { 0.63, -0.63, -1.21, 81, -25, -65 } },
		{ at = 0.53, pose = { 0.63, -0.73, -1.2, 100, -60, -85 } }, -- gives as it lands
		{ at = DRAW_TIME, pose = COMBAT_REST },
	},
}

-- The butterfly knife: in a closed fist while it cuts, and flipped in the hand on the way back from every swing and as it is
-- taken out (InspectPose: Flips and Draws). In those these places are the hand's, as if the knife were in the fist: it lies
-- where the fingers have it, and the parts that are let go of swing as this very way of the hand flings them, so neither can be
-- changed without the other. Three cuts from one side of the view to the other: level, right to left; back again with the
-- back of the hand up; and down from high on the right to low on the left.
local FLIP_REST: Pose = { 0.63, -0.52, -1.09, 65, 36, -30 }
local FLIP_CUT: Path = {
	{ at = 0.1, pose = { 1.315, -0.708, -0.845, 9.4, -57.3, -132.8 } },
	{ at = 0.145, pose = { 1.096, -0.615, -1.103, 37.2, -40.7, -114.4 } },
	{ at = 0.18, pose = { 0.457, -0.515, -1.303, 61.8, -12.7, -76.6 } },
	{ at = 0.215, pose = { -0.333, -0.452, -1.192, 56, 51.5, -2.4 } },
	{ at = 0.262, pose = { -1.034, -0.527, -1.097, 45.8, 61, 41.3 } },
	{ at = 0.32, pose = { -0.726, -0.314, -1.067, 55.8, 37, -12.9 } },
	{ at = 0.38, pose = { -0.558, -0.499, -1.089, 55.6, 58.8, 3.5 } },
	{ at = 0.44, pose = { -0.035, -0.429, -1.126, 58.6, 38.7, -16.7 } },
	{ at = 0.51, pose = { 0.305, -0.473, -1.115, 66.9, 59.6, 18.9 } },
	{ at = 0.62, pose = { 0.53, -0.557, -1.089, 67.7, 61.4, 18.6 } },
	{ at = 0.75, pose = FLIP_REST },
}
local FLIP_BACK: Path = {
	{ at = 0.045, pose = { 0.04, -0.624, -1.022, 58.9, 109.3, 85.4 } },
	{ at = 0.075, pose = { -0.464, -0.65, -1.04, 37.7, 114.2, 123.8 } },
	{ at = 0.105, pose = { -0.845, -0.612, -1.025, 29.8, 95.8, 137 } },
	{ at = 0.145, pose = { -0.541, -0.602, -1.344, 40.9, 84.8, 146.2 } },
	{ at = 0.18, pose = { 0.196, -0.629, -1.515, 58.8, 90.4, 141 } },
	{ at = 0.215, pose = { 0.878, -0.612, -1.372, 79, 90.6, 115.1 } },
	{ at = 0.262, pose = { 1.306, -0.54, -1.056, 112.4, 151.3, 142.8 } },
	{ at = 0.32, pose = { 0.897, -0.215, -1.253, 125.1, 150.9, 125.3 } },
	{ at = 0.385, pose = { 0.925, -0.84, -0.965, 120.5, 211.6, 177.7 } },
	{ at = 0.455, pose = { 0.923, -0.48, -1.119, 117.7, 202.5, 156.2 } },
	{ at = 0.53, pose = { 0.716, -0.425, -1.113, 110.4, 201.1, 142.9 } },
	{ at = 0.65, pose = { 0.601, -0.531, -1.094, 113.2, 219, 161.9 } },
	{ at = 0.8, pose = FLIP_REST },
}
local FLIP_DOWN: Path = {
	{ at = 0.1, pose = { 1.198, -0.288, -0.809, 61.8, -61.8, -124.3 } },
	{ at = 0.145, pose = { 1.064, -0.337, -1.077, 60.4, -37, -107 } },
	{ at = 0.18, pose = { 0.516, -0.42, -1.342, 46.7, 10.3, -74.4 } },
	{ at = 0.215, pose = { -0.21, -0.564, -1.305, 19.3, 36.9, -64.9 } },
	{ at = 0.262, pose = { -0.934, -0.706, -0.804, 6.5, 53.8, -53.1 } },
	{ at = 0.32, pose = { -0.402, -0.612, -1.059, 43.1, 36.5, -48.4 } },
	{ at = 0.38, pose = { -0.396, -0.52, -1.104, 58.9, 37.2, -26.4 } },
	{ at = 0.44, pose = { 0.104, -0.407, -1.14, 61.2, 2.5, -64.8 } },
	{ at = 0.51, pose = { 0.376, -0.478, -1.104, 69.4, 32.6, -29.3 } },
	{ at = 0.62, pose = { 0.6, -0.52, -1.092, 69, 27.6, -30.9 } },
	{ at = 0.75, pose = FLIP_REST },
}
-- Its heavy attack: turned over in the hand on the way up, to point down out of the fist, driven down into the middle of the
-- view from the right, and held there; then it comes back as it is flipped shut and open.
local SPIKE: Path = {
	{ at = 0.055, pose = { 0.57, -0.41, -0.86, 68, 37, -15 } },
	{ at = 0.1, pose = { 0.42, 0.01, -0.64, 6, 51, -14 } },
	{ at = 0.155, pose = { 0.49, 0.09, -0.9, -34, 42, -22 } },
	{ at = 0.21, pose = { 0.61, 0.14, -0.93, -48, 27, -31 } },
	{ at = 0.24, pose = { 0.59, 0.16, -0.93, -46, 18, -31 } },
	{ at = 0.3, pose = { 0.15, 0.06, -1.72, -39, 23, -57 } },
	{ at = 0.345, pose = { 0.13, -0.03, -1.69, -36, 24, -59 } },
	{ at = 0.45, pose = { 0.16, -0.06, -1.63, -36, 24, -53 } },
	{ at = 0.515, pose = { 0.19, -0.13, -1.34, -35, 34, -33 } },
	{ at = 0.56, pose = { 0.13, -0.27, -1.02, 22, 57, 12 } },
	{ at = 0.61, pose = { 0.2, -0.22, -1.02, 46, 92, 4 } },
	{ at = 0.67, pose = { -0.1, -0.18, -1.09, 55, 91, -1 } },
	{ at = 0.765, pose = { -0.21, -0.18, -1.1, 48, 90, -1 } },
	{ at = 0.865, pose = { -0.01, -0.17, -1.09, 63, 91, -1 } },
	{ at = 1.06, pose = { 0.56, -0.51, -1.09, 67, 48, -20 } },
	{ at = 1.3, pose = FLIP_REST },
}
-- Taken out: up from below, shut, held by the one handle; the rest is whipped over, and the other handle swings into the hand.
local FLIP_DRAW: Draw = {
	From = { 0.583, -1.291, -0.904, 82.8, 23, -17.8 },
	Path = {
		{ at = 0.1, pose = { 0.314, -0.708, -1.065, 72.4, -47.9, -132.2 } },
		{ at = 0.17, pose = { 0.737, -0.287, -1.101, 62.3, 6.1, -97.6 } },
		{ at = 0.23, pose = { 0.443, -0.487, -1.122, 72.1, -13.7, -105.1 } },
		{ at = 0.29, pose = { 0.475, -0.391, -1.161, 63.9, 8.7, -61.2 } },
		{ at = 0.36, pose = { 0.308, -0.473, -1.14, 58.1, 40.3, -9.7 } },
		{ at = 0.43, pose = { 0.476, -0.446, -1.14, 57.6, 25.1, -27.4 } },
		{ at = 0.52, pose = { 0.592, -0.525, -1.085, 67, 32.3, -24.7 } },
		{ at = DRAW_TIME, pose = FLIP_REST },
	},
}
-- And how a body holds it.
local BUTTERFLY_REST: Pose = { 0.6, -0.6, -1.75, 54, 30, -16 }

-- A knife held in a closed fist, which never moves on its handle (Rigid): how it is held ready, low on the right with the
-- blade across to the left and the back of the hand up, the empty hand beside it; and taken out, up from below with the
-- blade to the left, over to the right and back. All these places are ones a real arm can take, with the shoulder where it
-- is and the elbow hanging out to the side (KnifeController's follow): the forearm is never turned further than from palm
-- up to back of the hand up, nor the wrist bent past about 45 degrees.
local FIST_REST: Pose = { 0.63, -0.68, -0.98, 27, 97, -225 }
local LOOSE_REST: Pose = { -0.64, -0.47, -1.35, 17, -51, -3, 0 }
local FIST_DRAW: Draw = {
	From = { -0.11, -1.56, -1.28, -39, 109, -238 },
	Path = {
		{ at = 0.1, pose = { 0.28, -0.62, -1.39, -18, 99, -231 } }, -- out from the left, the point still down
		{ at = 0.17, pose = { 0.7, -0.62, -1.28, -11, 87, -233 } }, -- the blade comes after the hand
		{ at = 0.24, pose = { 1.03, -0.54, -1, 12, 86, -227 } },
		{ at = 0.32, pose = { 0.97, -0.44, -1.02, 16, 86, -229 } }, -- and flicks up
		{ at = 0.56, pose = { 0.6, -0.74, -1.02, 25, 94, -226 } }, -- a little past where it is held
		{ at = 0.74, pose = FIST_REST },
	},
}
-- The plain knife in first person (KnifeConfig: Swing), three in turn: drawn back low on the right and jabbed far out in
-- one straight line, the point going at the middle of the view; low on the left behind the other hand, then up into the
-- middle with the thumb up; and a wide backhand cut from the left right across, the back of the hand up, the blade opening
-- from toward us to outward. Each winds up, strikes in a frame or two, springs back a little, drifts there for a moment
-- and comes back to rest.
local WIDE_JAB: Path = {
	{ at = 0.115, pose = { 1.52, -0.68, -1.09, 23, 56, -231 } }, -- drawn back to the right
	{ at = 0.15, pose = { 0.9, -0.41, -1.97, 17, 41, -227 } },
	{ at = 0.178, pose = { 0.34, -0.17, -2.67, 10, 26, -221 } }, -- in, straight to the middle, the arm nearly straight
	{ at = 0.222, pose = { 0.86, -0.42, -2, 15, 38, -228 } }, -- springs back
	{ at = 0.31, pose = { 0.73, -0.36, -2.18, 13, 35, -227 } },
	{ at = 0.54, pose = { 0.86, -0.47, -2.03, 15, 39, -228 } },
	{ at = 0.75, pose = { 0.87, -0.72, -1.41, 17, 71, -232 } },
	{ at = 0.97, pose = FIST_REST },
}
local WIDE_THRUST: Path = {
	{ at = 0.075, pose = { 0.47, -1.4, -1.28, 60, 48, -291 } },
	{ at = 0.125, pose = { -0.38, -1.28, -1.14, 110, 145, -218 } }, -- down on the left
	{ at = 0.158, pose = { -0.58, -1.04, -1.04, 115, 148, -246 } },
	{ at = 0.203, pose = { -0.14, -0.45, -1.79, 132, 156, -238 } }, -- up and in
	{ at = 0.245, pose = { -0.32, -0.71, -1.44, 126, 149, -247 } },
	{ at = 0.33, pose = { -0.27, -0.63, -1.53, 128, 150, -246 } },
	{ at = 0.54, pose = { -0.33, -0.71, -1.45, 130, 145, -253 } },
	{ at = 0.69, pose = { 0, -0.87, -1.24, 75, 55, -310 } },
	{ at = 0.84, pose = { 0.32, -0.88, -1.23, 50, 85, -232 } },
	{ at = 1.02, pose = FIST_REST },
}
local WIDE_CUT: Path = {
	{ at = 0.1, pose = { -0.84, -0.56, -1.05, -3, 120, -238 } }, -- over to the left, the blade back toward us
	{ at = 0.143, pose = { -0.61, -0.51, -1.57, -3, 93, -236 } },
	{ at = 0.183, pose = { 0.16, -0.45, -2.22, -2, 53, -238 } }, -- opening outward as it goes across
	{ at = 0.218, pose = { 1.18, -0.47, -2.29, -1, 15, -242 } },
	{ at = 0.258, pose = { 1.89, -0.46, -2.01, 5, 7, -240 } }, -- out in front of us, on the right
	{ at = 0.54, pose = { 1.84, -0.57, -1.9, 6, 18, -236 } },
	{ at = 0.75, pose = { 1.21, -0.76, -1.62, 18, 50, -231 } },
	{ at = 0.97, pose = FIST_REST },
}
-- What the empty hand does meanwhile: up in front as the knife is drawn back, out of its way as it comes.
local LOOSE_JAB: Path = {
	{ at = 0.1, pose = { -0.58, -0.41, -1.04, 24, -91, -25, 0 } },
	{ at = 0.2, pose = { -1.02, -0.66, -1.34, 18, -36, 4, 0.55 } },
	{ at = 0.31, pose = { -1, -0.6, -1.34, 23, -38, 2, 0.5 } },
	{ at = 0.54, pose = { -0.97, -0.62, -1.33, 21, -40, 1, 0.4 } },
	{ at = 0.92, pose = LOOSE_REST },
}
local LOOSE_THRUST: Path = {
	{ at = 0.08, pose = { -0.66, -0.5, -1.06, 14, -80, -12, 0.4 } },
	{ at = 0.135, pose = { -0.72, -0.56, -1.06, 10, -78, -8, 0.65 } },
	{ at = 0.205, pose = { -1.21, -0.66, -1.34, 26, -28, 5, 0.85 } },
	{ at = 0.3, pose = { -1.16, -0.62, -1.33, 23, -31, 3, 1 } },
	{ at = 0.54, pose = { -1.12, -0.64, -1.31, 22, -33, 3, 0.9 } },
	{ at = 0.95, pose = LOOSE_REST },
}
local LOOSE_CUT: Path = {
	{ at = 0.06, pose = { -0.66, -0.76, -1.02, 16, -63, 7, 0.3 } },
	{ at = 0.14, pose = { -0.46, -0.54, -0.95, 15, -89, -17, 0.15 } },
	{ at = 0.22, pose = { -0.47, -0.56, -0.96, 14, -88, -16, 0.2 } },
	{ at = 0.34, pose = { -1.02, -0.66, -1.32, 18, -38, 3, 0.6 } },
	{ at = 0.54, pose = { -0.98, -0.61, -1.34, 22, -39, 2, 0.45 } },
	{ at = 0.95, pose = LOOSE_REST },
}

-- Its heavy attack, an overhand jab with both hands: the knife is turned over in the fist, to point out past the little
-- finger (a pose's seventh), and taken up to the left, where the other hand closes round this one; then both drive it down
-- into the middle of the view, where it stays for a moment, and bring it back low on the left, where the other lets go.
local HEAVY: Path = {
	{ at = 0.08, pose = { -0.44, -0.34, -1.06, -2, 130, -217, 0.45 } },
	{ at = 0.165, pose = { -1.24, -0.03, -1.47, -25, 115, -227, 1 } }, -- both hands up on the left
	{ at = 0.235, pose = { -1.32, -0.02, -1.44, -27, 115, -229, 1 } },
	{ at = 0.3, pose = { -0.66, -0.4, -2.02, -21, 127, -213, 1 } }, -- down into the middle
	{ at = 0.345, pose = { -0.76, -0.45, -1.75, -21, 129, -215, 1 } },
	{ at = 0.42, pose = { -0.74, -0.44, -1.79, -21, 129, -215, 1 } },
	{ at = 0.58, pose = { -0.77, -0.47, -1.7, -22, 130, -216, 1 } },
	{ at = 0.74, pose = { -0.86, -0.67, -1.3, -26, 136, -219, 1 } }, -- back, low on the left
	{ at = 0.89, pose = { -0.3, -0.68, -1.1, 4, 120, -218, 0.45 } },
	{ at = 1.02, pose = { 0.4, -0.68, -0.97, 18, 105, -221, 0 } },
	{ at = 1.2, pose = FIST_REST },
}
-- And how other people see it: the same jab with the knife the usual way round.
local HEAVY_SEEN: Path = {
	{ at = 0.09, pose = { 0.29, -0.67, -1.5, 48, -1, -79 } },
	{ at = 0.19, pose = { 0.24, -0.59, -1.3, 42, 2, -82 } },
	{ at = 0.25, pose = { 0.11, -0.51, -1.77, 32, -1, -87 } },
	{ at = 0.295, pose = { -0.04, -0.46, -2.2, 25, -9, -87 } },
	{ at = 0.38, pose = { -0.09, -0.46, -2.26, 25, -12, -78 } },
	{ at = 0.56, pose = { 0, -0.5, -2.12, 30, -7, -85 } },
	{ at = 0.8, pose = { 0.34, -0.62, -1.73, 50, -5, -84 } },
	{ at = 1.2, pose = REST },
}

-- The Skeleton: every swing goes all the way across, from off one edge of the screen to off the other, with the blade
-- flat, which comes round from toward us to outward, the edge first: the back of the hand up one way, the palm up the
-- other. After each the hand turns over, ready to go back. The right button's is a jab with the one hand, from beside us
-- straight out to the middle.
local SIDE_REST: Pose = { 0.68, -0.73, -1.26, 148, -81, -26 }
local TO_RIGHT: Path = { -- left to right
	{ at = 0.06, pose = { -0.5, -0.64, -1.31, 137, -11, -19 } },
	{ at = 0.12, pose = { -1.11, -0.6, -0.95, 170, -73, -76 } },
	{ at = 0.163, pose = { -0.65, -0.57, -1.58, 171, -102, -67 } },
	{ at = 0.203, pose = { 0.4, -0.53, -2.14, 171, -129, -66 } },
	{ at = 0.238, pose = { 1.54, -0.51, -2.15, 172, -154, -67 } },
	{ at = 0.278, pose = { 2.45, -0.48, -1.71, 172, -174, -73 } },
	{ at = 0.32, pose = { 2.33, -0.5, -1.8, 170, -171, -72 } },
	{ at = 0.4, pose = { 2.31, -0.5, -1.83, 167, -168, -72 } },
	{ at = 0.52, pose = { 1.46, -0.72, -1.64, 120, -96, -47 } },
	{ at = 0.7, pose = { 0.95, -0.75, -1.49, 128, -69, -32 } },
	{ at = 0.98, pose = SIDE_REST },
}
local TO_LEFT: Path = { -- and back
	{ at = 0.12, pose = { 1.8, -0.45, -1.02, 24, -99, -107 } },
	{ at = 0.163, pose = { 1.42, -0.46, -1.5, 23, -68, -101 } },
	{ at = 0.203, pose = { 0.45, -0.47, -1.96, 27, -34, -98 } },
	{ at = 0.238, pose = { -0.44, -0.56, -1.72, 24, -4, -87 } },
	{ at = 0.278, pose = { -1.04, -0.62, -1.14, 20, 18, -80 } },
	{ at = 0.32, pose = { -0.92, -0.64, -1.2, 22, 16, -81 } },
	{ at = 0.4, pose = { -0.84, -0.67, -1.2, 27, 18, -80 } },
	{ at = 0.52, pose = { -0.49, -0.74, -1.37, 73, -16, -52 } },
	{ at = 0.7, pose = { 0.19, -0.77, -1.39, 103, -78, -104 } },
	{ at = 0.98, pose = SIDE_REST },
}
local DOWN_RIGHT: Path = { -- the same two, coming down as they cross
	{ at = 0.06, pose = { -0.41, -0.5, -1.29, 127, -28, -37 } },
	{ at = 0.12, pose = { -0.99, -0.32, -0.96, 167, -71, -73 } },
	{ at = 0.163, pose = { -0.55, -0.37, -1.59, 168, -102, -67 } },
	{ at = 0.203, pose = { 0.38, -0.52, -2.14, 168, -127, -72 } },
	{ at = 0.238, pose = { 1.51, -0.72, -2.19, 168, -153, -78 } },
	{ at = 0.278, pose = { 2.4, -0.93, -1.85, 172, -171, -90 } },
	{ at = 0.32, pose = { 2.29, -0.96, -1.93, 170, -168, -89 } },
	{ at = 0.4, pose = { 2.25, -0.98, -1.96, 167, -165, -92 } },
	{ at = 0.52, pose = { 1.46, -0.72, -1.64, 120, -96, -47 } },
	{ at = 0.7, pose = { 0.95, -0.75, -1.49, 128, -69, -32 } },
	{ at = 0.98, pose = SIDE_REST },
}
local DOWN_LEFT: Path = {
	{ at = 0.12, pose = { 1.75, -0.27, -1.09, 25, -99, -108 } },
	{ at = 0.163, pose = { 1.36, -0.33, -1.5, 23, -68, -97 } },
	{ at = 0.203, pose = { 0.42, -0.47, -1.95, 26, -34, -92 } },
	{ at = 0.238, pose = { -0.45, -0.69, -1.75, 24, -3, -80 } },
	{ at = 0.278, pose = { -1.01, -0.87, -1.24, 20, 17, -72 } },
	{ at = 0.32, pose = { -0.88, -0.89, -1.29, 22, 16, -73 } },
	{ at = 0.4, pose = { -0.8, -0.91, -1.3, 25, 16, -73 } },
	{ at = 0.52, pose = { -0.49, -0.74, -1.37, 73, -16, -52 } },
	{ at = 0.7, pose = { 0.19, -0.77, -1.39, 103, -78, -104 } },
	{ at = 0.98, pose = SIDE_REST },
}
local SIDE_JAB: Path = {
	{ at = 0.08, pose = { 0.8, -0.72, -1.36, 135, -81, -36 } },
	{ at = 0.16, pose = { 1.07, -0.77, -1.35, 144, -107, -58 } }, -- drawn back low beside us, the point still on the target
	{ at = 0.215, pose = { 1.1, -0.79, -1.28, 144, -107, -58 } },
	{ at = 0.255, pose = { 0.75, -0.52, -1.96, 148, -128, -59 } },
	{ at = 0.29, pose = { 0.38, -0.34, -2.47, 156, -147, -68 } }, -- straight out along the forearm, the shoulder behind it
	{ at = 0.335, pose = { 0.36, -0.33, -2.53, 156, -147, -54 } }, -- and turned in it
	{ at = 0.4, pose = { 0.43, -0.37, -2.41, 154, -142, -55 } },
	{ at = 0.56, pose = { 0.75, -0.55, -1.9, 143, -121, -58 } }, -- back the way it came
	{ at = 0.8, pose = { 0.63, -0.68, -1.52, 133, -81, -31 } },
	{ at = 1.08, pose = SIDE_REST },
}
-- The left hand gets out of the way when the knife comes over to its side.
local SIDE_LOOSE: Pose = { -0.58, -0.56, -1.25, 30, -57, 2, 0.5 } -- half open, the back of it up
local LOOSE_SIDE_L: Path = {
	{ at = 0.1, pose = { -1.3, -1.42, -0.62, 24, -18, 75, 0.9 } },
	{ at = 0.3, pose = { -1.3, -1.42, -0.62, 24, -18, 75, 0.9 } },
	{ at = 0.56, pose = { -0.82, -0.78, -1.08, 39, -46, 64, 0.9 } },
	{ at = 0.98, pose = SIDE_LOOSE },
}
local LOOSE_SIDE_R: Path = {
	{ at = 0.18, pose = { -1.3, -1.42, -0.62, 24, -18, 75, 0.9 } },
	{ at = 0.62, pose = { -1.3, -1.42, -0.62, 24, -18, 75, 0.9 } },
	{ at = 1.1, pose = SIDE_LOOSE },
}
local LOOSE_SIDE_JAB: Path = {
	{ at = 0.14, pose = { -0.6, -0.66, -1.2, 36, -54, 67, 0.95 } },
	{ at = 0.22, pose = { -0.6, -0.67, -1.18, 36, -54, 67, 1 } },
	{ at = 0.31, pose = { -1.02, -1.05, -0.85, 32, -36, 70, 1 } }, -- pulled back as the other goes out
	{ at = 0.6, pose = { -1, -1.03, -0.87, 32, -37, 70, 1 } },
	{ at = 1.12, pose = SIDE_LOOSE },
}
KnifeSwing.Styles = {
	Side = {
		Rest = SIDE_REST,
		Swings = { TO_RIGHT, TO_LEFT, DOWN_RIGHT, DOWN_LEFT },
		Low = 0.54,
		Lean = Vector3.new(-0.4, -0.65, -1.1),
		Marks = { "Slash" },
		Strikes = { 0.2, 0.2, 0.2, 0.2 },
		Loose = { Rest = SIDE_LOOSE, Swings = { LOOSE_SIDE_L, LOOSE_SIDE_R, LOOSE_SIDE_L, LOOSE_SIDE_R } },
		Rigid = true,
		Cut = {
			ways = {
				{ Vector3.new(-1.69, -0.5, -1.04), Vector3.new(-0.23, -0.43, -2.54), Vector3.new(2.36, -0.39, -2.39) },
				{ Vector3.new(2.36, -0.19, -1.12), Vector3.new(0.89, -0.16, -2.44), Vector3.new(-1.22, -0.39, -1.76) },
				{ Vector3.new(-1.57, -0.2, -0.99), Vector3.new(-0.25, -0.37, -2.51), Vector3.new(2.28, -0.84, -2.52) },
				{ Vector3.new(2.3, -0.01, -1.17), Vector3.new(0.86, -0.16, -2.44), Vector3.new(-1.18, -0.64, -1.86) },
			},
			from = 0.13,
			to = 0.285,
			tip = 0.68,
			times = { { 0.135, 0.282 } },
		},
	},
	Jab = {
		Rest = SIDE_REST,
		Swings = { SIDE_JAB },
		Low = 0.8,
		Lean = Vector3.new(-1, 0, 0),
		Marks = { "Stab" },
		Loose = { Rest = SIDE_LOOSE, Swings = { LOOSE_SIDE_JAB } },
		Rigid = true,
		Cut = {
			ways = { { Vector3.new(0.57, -0.39, -1.45), Vector3.new(0.04, -0.06, -2.98), Vector3.new(0, -0.04, -5) } },
			from = 0.235,
			to = 0.31,
			tip = 0.68,
			times = { { 0.245, 0.31 } },
		},
		Lands = 0.3,
		Thrust = { from = 0.01, on = 0.15, off = 0.56, back = 0.98 },
	},
	Heavy = {
		Rest = FIST_REST,
		Swings = { HEAVY },
		Low = 0.9,
		Lean = Vector3.zero,
		Marks = { "Stab" },
		Loose = { Rest = LOOSE_REST, Swings = {} },
		Rigid = true,
		Cut = {
			ways = { { Vector3.new(-0.7, 0.4, -1.9), Vector3.new(-0.35, 0.18, -3.45), Vector3.new(0, -0.04, -5) } },
			from = 0.22,
			to = 0.31,
			tip = 0.768,
			times = { { 0.24, 0.305 } },
		},
		Lands = 0.3,
		Both = { from = 0.03, on = 0.16, off = 0.68, back = 1.12 },
	},
	Wide = {
		Rest = FIST_REST,
		Swings = { WIDE_JAB, WIDE_THRUST, WIDE_CUT },
		Draw = FIST_DRAW,
		Low = 0.54,
		Lean = Vector3.zero,
		Marks = { "Stab", "Stab", "Slash" },
		Strikes = { 0.17, 0.195, 0.18 },
		Loose = { Rest = LOOSE_REST, Swings = { LOOSE_JAB, LOOSE_THRUST, LOOSE_CUT } },
		Rigid = true,
		Cut = {
			ways = {
				{ Vector3.new(0.7, -0.7, -1.8), Vector3.new(0.35, -0.37, -3.4), Vector3.new(0, -0.04, -5) },
				{ Vector3.new(-0.25, -0.6, -1.7), Vector3.new(-0.1, -0.28, -3.2), Vector3.new(0, -0.08, -5) },
				{ Vector3.new(-2, -0.5, -1.2), Vector3.new(0, -0.35, -2.9), Vector3.new(2, -0.35, -2.4) },
			},
			from = 0.1,
			to = 0.22,
			tip = 0.768,
			times = { { 0.125, 0.185 }, { 0.155, 0.21 }, { 0.115, 0.265 } },
		},
	},
	Slash = { Rest = REST, Swings = { FOREHAND, BACKHAND }, Draw = DRAW, Low = 0.54, Lean = Vector3.new(-0.35, 0.7, 1.1) },
	Stab = {
		Rest = STAB_REST,
		Swings = { JAB, CROSS_JAB, HIGH_JAB },
		Draw = STAB_DRAW,
		Low = 0.54,
		Lean = Vector3.zero,
		Marks = { "Stab" },
		Strikes = { 0.17, 0.19, 0.185 },
		Rigid = true,
		Follows = true,
		Cut = {
			ways = {
				{ Vector3.new(0.7, -0.7, -1.8), Vector3.new(0.35, -0.37, -3.4), Vector3.new(0, -0.04, -5) },
				{ Vector3.new(-1, -0.4, -1.8), Vector3.new(-0.4, -0.2, -3.2), Vector3.new(0, -0.04, -5) },
				{ Vector3.new(0.5, 0.45, -1.6), Vector3.new(0.15, 0.22, -3.2), Vector3.new(0, -0.04, -5) },
			},
			from = 0.1,
			to = 0.22,
			tip = 0.7,
			times = { { 0.115, 0.19 }, { 0.125, 0.208 }, { 0.125, 0.2 } },
			stays = true,
		},
	},
	Uppercut = {
		Rest = STAB_REST,
		Swings = { UPPERCUT },
		Low = 0.8,
		Lean = Vector3.new(1.1, 0, 0),
		Marks = { "Stab" },
		Rigid = true,
		Follows = true,
		Cut = {
			ways = { { Vector3.new(0.1, -0.7, -1.6), Vector3.new(0.05, -0.25, -3.3), Vector3.new(0, -0.04, -5) } },
			from = 0.22,
			to = 0.345,
			tip = 0.7,
			times = { { 0.225, 0.345 } },
			stays = true,
		},
		Lands = 0.3,
	},
	Hook = {
		Rest = HOOK_REST,
		Swings = { CLAW_LEFT, CLAW_RIGHT, CLAW_HOOK },
		Low = 0.54,
		Lean = Vector3.new(-0.5, 0.7, 1.3),
		Strikes = { 0.18, 0.19, 0.18 },
		Rigid = true,
		Follows = true,
		Cut = {
			ways = {
				{ Vector3.new(1.05, 0.05, -1.59), Vector3.new(-0.56, -0.53, -1.74), Vector3.new(-1.53, -0.73, -0.69) },
				{ Vector3.new(-0.84, -0.53, -2.02), Vector3.new(1.34, -0.17, -2.29), Vector3.new(2.62, -0.1, -1.21) },
				{ Vector3.new(2.37, -0.46, -1.46), Vector3.new(0.69, -0.15, -2.38), Vector3.new(-0.99, -0.14, -1.94) },
			},
			from = 0.12,
			to = 0.27,
			tip = 0.631,
			drop = 0.17,
			times = { { 0.12, 0.262 }, { 0.13, 0.27 }, { 0.12, 0.262 } },
		},
	},
	Reap = {
		Rest = HOOK_REST,
		Swings = { REAP },
		Low = 0.8,
		Lean = Vector3.new(-1.2, 0, 0),
		Marks = { "Hook" },
		Rigid = true,
		Follows = true,
		Cut = {
			ways = { { Vector3.new(0.18, 0.47, -1.26), Vector3.new(-0.34, -0.51, -2.42), Vector3.new(-0.8, -1.17, -1.24) } },
			from = 0.235,
			to = 0.46,
			tip = 0.631,
			drop = 0.17,
			times = { { 0.235, 0.46 } },
		},
		Lands = 0.3,
	},
	Hack = {
		Rest = COMBAT_REST,
		Swings = { HACK, RIP, SWEEP },
		Draw = COMBAT_DRAW,
		Low = 0.54,
		Lean = Vector3.new(-0.8, 0.7, 1.2),
		Marks = { "Hook", "Hook", "Slash" },
		Strikes = { 0.18, 0.19, 0.18 },
		Rigid = true,
		Follows = true,
		Cut = {
			ways = {
				{ Vector3.new(1.98, 0.89, -0.69), Vector3.new(0.73, 0.07, -1.95), Vector3.new(-2.32, -0.92, -1.9) },
				{ Vector3.new(-1.92, -1.28, -0.81), Vector3.new(-0.05, -0.42, -2.34), Vector3.new(2.57, 0.28, -2.49) },
				{ Vector3.new(2.35, -0.04, -0.62), Vector3.new(0.69, 0.03, -2.02), Vector3.new(-2.29, -0.04, -1.87) },
			},
			from = 0.12,
			to = 0.27,
			tip = 0.914,
			times = { { 0.12, 0.27 }, { 0.13, 0.27 }, { 0.12, 0.27 } },
		},
	},
	Plunge = {
		Rest = COMBAT_REST,
		Swings = { PLUNGE },
		Low = 0.9,
		Lean = Vector3.zero,
		Marks = { "Stab" },
		Rigid = true,
		Follows = true,
		Over = Vector3.zero,
		Cut = {
			ways = { { Vector3.new(-0.7, 0.4, -1.9), Vector3.new(-0.35, 0.18, -3.45), Vector3.new(0, -0.04, -5) } },
			from = 0.22,
			to = 0.31,
			tip = 0.914,
			times = { { 0.24, 0.305 } },
		},
		Lands = 0.3,
	},
	Flip = {
		Rest = FLIP_REST,
		Swings = { FLIP_CUT, FLIP_BACK, FLIP_DOWN },
		Draw = FLIP_DRAW,
		Low = 0.54,
		Lean = Vector3.new(-0.3, 0.7, 1.1),
		Marks = { "Slash", "Slash", "Slash" },
		Strikes = { 0.18, 0.19, 0.18 },
		Rigid = true,
		Follows = true,
		Flips = { "Drop", "Back", "Down" },
		Cut = {
			ways = {
				{ Vector3.new(1.94, -0.34, -1.47), Vector3.new(0.49, 0.35, -1.64), Vector3.new(-1.62, 0.18, -1.02) },
				{ Vector3.new(-1.61, -0.2, -1), Vector3.new(-0.09, 0.15, -1.38), Vector3.new(1.46, 0.36, -1.16) },
				{ Vector3.new(1.6, 0.46, -1.18), Vector3.new(0.38, 0.22, -2), Vector3.new(-1.47, -0.27, -1.42) },
			},
			from = 0.13,
			to = 0.27,
			tip = 0.914,
			drop = -0.148,
			times = { { 0.13, 0.262 }, { 0.12, 0.262 }, { 0.13, 0.262 } },
		},
	},
	Spike = {
		Rest = FLIP_REST,
		Swings = { SPIKE },
		Low = 0.9,
		Lean = Vector3.new(-1.2, 0.3, 0),
		Marks = { "Stab" },
		Rigid = true,
		Follows = true,
		Flips = { "Over" },
		Waits = 0.24,
		Cut = {
			ways = { { Vector3.new(0.9, 0.5, -1.9), Vector3.new(0.45, 0.22, -3.45), Vector3.new(0, -0.04, -5) } },
			from = 0.22,
			to = 0.31,
			tip = 0.914,
			drop = -0.148,
			times = { { 0.24, 0.305 } },
		},
		Lands = 0.3,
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
onBody.Rest, onBody.Swings, onBody.Rigid = REST, { HEAVY_SEEN }, nil
KnifeSwing.Styles.HeavySeen = onBody
-- And the Skeleton's.
onBody = table.clone(KnifeSwing.Styles.Jab)
onBody.Rest, onBody.Swings, onBody.Rigid = REST, { HEAVY_SEEN }, nil
KnifeSwing.Styles.JabSeen = onBody
-- The combat knife's: the same swings, but from where a body holds it, and straight back there once they have been.
local ON_BODY: Pose = { 0.6, -0.6, -1.75, 64, 28, -10 }
local function fromBody(style: Style, been: { number }, rest: Pose?): Style
	local seen, on = table.clone(style), rest or ON_BODY
	seen.Rest, seen.Swings, seen.Flips = on, {}, nil
	for which, path in style.Swings do
		local own: Path = {}
		for _, key in path do
			if key.at < been[which] then
				table.insert(own, key)
			end
		end
		table.insert(own, { at = path[#path].at, pose = on })
		seen.Swings[which] = own
	end
	return seen
end
KnifeSwing.Styles.Combat = fromBody(KnifeSwing.Styles.Hack, { 0.6, 0.5, 0.6 })
onBody = table.clone(KnifeSwing.Styles.Plunge)
onBody.Swings, onBody.Rigid = { HEAVY_SEEN }, nil
KnifeSwing.Styles.PlungeSeen = fromBody(onBody, { 1 })
-- And the butterfly knife's, without the flips, and turned a little otherwise where its wrist would bend too far.
onBody = table.clone(KnifeSwing.Styles.Flip)
onBody.Swings = { table.clone(FLIP_CUT), table.clone(FLIP_BACK), table.clone(FLIP_DOWN) }
onBody.Swings[1][4] = { at = 0.215, pose = { -0.33, -0.45, -1.2, 61, 56, -3 } }
onBody.Swings[1][5] = { at = 0.262, pose = { -1.03, -0.53, -1.1, 49, 64, 42 } }
onBody.Swings[2][4] = { at = 0.145, pose = { -0.54, -0.6, -1.17, 40, 83, 132 } }
onBody.Swings[2][5] = { at = 0.18, pose = { 0.2, -0.63, -1.43, 52, 83, 101 } }
onBody.Swings[2][6] = { at = 0.215, pose = { 0.88, -0.61, -1.34, 73, 71, 68 } }
onBody.Swings[2][7] = { at = 0.262, pose = { 1.31, -0.54, -0.94, 114, 150, 151 } }
onBody.Swings[3][4] = { at = 0.215, pose = { -0.21, -0.56, -1.36, 28, 36, -90 } }
onBody.Swings[3][5] = { at = 0.262, pose = { -0.82, -0.77, -1.35, 35, 48, -101 } }
KnifeSwing.Styles.Butterfly = fromBody(onBody, { 0.3, 0.3, 0.3 }, BUTTERFLY_REST)
onBody = table.clone(KnifeSwing.Styles.Spike)
onBody.Rigid = nil
onBody.Swings = { {
	{ at = 0.09, pose = { 0.29, -0.67, -1.5, 53, 9, -109 } },
	{ at = 0.19, pose = { 0.24, -0.59, -1.3, 47, 12, -112 } },
	{ at = 0.25, pose = { 0.11, -0.51, -1.77, 37, 9, -117 } },
	{ at = 0.295, pose = { -0.04, -0.46, -2.2, 30, 1, -117 } },
	{ at = 0.38, pose = { -0.09, -0.46, -2.26, 30, -2, -108 } },
	{ at = 0.56, pose = { 0, -0.5, -2.12, 35, 3, -115 } },
	{ at = 0.8, pose = { 0.34, -0.62, -1.73, 55, 5, -114 } },
	{ at = 1.2, pose = BUTTERFLY_REST },
} }
KnifeSwing.Styles.SpikeSeen = fromBody(onBody, { 1 }, BUTTERFLY_REST)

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
KnifeSwing.Styles.Reap.Turn, KnifeSwing.Styles.Reap.Hold = KnifeSwing.Styles.Hook.Turn, KnifeSwing.Styles.Hook.Hold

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
	swinger.late = nil
end

-- A curve through places (Catmull-Rom): where it is `elapsed` seconds in, between the one before `index` and that one.
-- `at` gives each place and when it is there. `flows`: it is already on its way as it begins.
local function between(at: (number) -> (number, Pose), index: number, last: number, elapsed: number, flows: boolean?): Pose
	local t1, from = at(index - 1)
	local t2, to = at(index)
	local span = t2 - t1
	local x = (elapsed - t1) / span
	local result = {}
	for i = 1, math.max(#from, #to) do
		local a, b = from[i] or 0, to[i] or 0
		-- how fast it goes through each end; still at the very start and end
		local v1, v2 = if index == 1 and flows then (b - a) / span else 0, 0
		if index > 1 then
			local t0, before = at(index - 2)
			v1 = (b - (before[i] or 0)) / (t2 - t0)
		end
		if index < last then
			local t3, after = at(index + 1)
			v2 = ((after[i] or 0) - a) / (t3 - t1)
		end
		local x2, x3 = x * x, x * x * x
		result[i] = (2 * x3 - 3 * x2 + 1) * a + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * b + (x3 - x2) * span * v2
	end
	return result
end

-- Which way a pose has it turned, the shortest turn from one to another (its axis, as long as the angle), and a turn by one.
local function turned(pose: Pose): CFrame
	return CFrame.fromEulerAnglesYXZ(math.rad(pose[4]), math.rad(pose[5]), math.rad(pose[6]))
end
local function toward(from: CFrame, to: CFrame): Vector3
	local axis, angle = from:ToObjectSpace(to):ToAxisAngle()
	return axis * angle
end
local function by(turn: Vector3): CFrame
	local angle = turn.Magnitude
	return if angle > 1e-4 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
end
-- How fast it goes through a place, from how fast it comes and goes: not at all where it turns back.
local function settled(coming: number, going: number): number
	return if coming * going <= 0 then 0 else 2 * coming * going / (coming + going)
end
local function settledTurn(coming: Vector3, going: Vector3): Vector3
	return Vector3.new(settled(coming.X, going.X), settled(coming.Y, going.Y), settled(coming.Z, going.Z))
end

-- The same as a hand does it, for a style whose hand turns with the knife (Rigid) and for the empty one: never past a
-- place, at rest where it turns back, and turning as the arm and wrist do, straight from one to the next.
local function carried(at: (number) -> (number, Pose), index: number, last: number, elapsed: number): Pose
	local t1, from = at(index - 1)
	local t2, to = at(index)
	local t0, before, t3, after = 0, nil :: Pose?, 0, nil :: Pose?
	if index > 1 then
		t0, before = at(index - 2)
	end
	if index < last then
		t3, after = at(index + 1)
	end
	local span = t2 - t1
	local x = (elapsed - t1) / span
	local x2, x3 = x * x, x * x * x
	local a, b = turned(from), turned(to)
	local speed = toward(a, b) / span
	local first = if before then settledTurn(toward(turned(before), a) / (t1 - t0), speed) * span / 3 else Vector3.zero
	local final = if after then settledTurn(speed, toward(b, turned(after)) / (t3 - t2)) * span / 3 else Vector3.zero
	local middle = toward(a * by(first), b * by(-final))
	local pitch, yaw, roll = (a * by(first * (1 - (1 - x) ^ 3)) * by(middle * (3 * x2 - 2 * x3)) * by(final * x3)):ToEulerAnglesYXZ()
	local result = { 0, 0, 0, math.deg(pitch), math.deg(yaw), math.deg(roll) }
	for i = 1, math.max(#from, #to) do
		if i < 4 or i > 6 then
			local p, q = from[i] or 0, to[i] or 0
			local going = (q - p) / span
			local v1 = if before then settled((p - (before[i] or 0)) / (t1 - t0), going) else 0
			local v2 = if after then settled(going, ((after[i] or 0) - q) / (t3 - t2)) else 0
			result[i] = (2 * x3 - 3 * x2 + 1) * p + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * q + (x3 - x2) * span * v2
		end
	end
	return result
end

-- How many seconds into its swing it is. One that Waits begins `late`, and is below 0 until then.
function KnifeSwing.since(swinger: Swinger): number
	local elapsed = os.clock() - (swinger.swungAt + (swinger.held or 0))
	local late, by = swinger.late, swinger.style.Waits
	if not late or not by or elapsed >= by then
		return elapsed
	end
	return if elapsed < late then elapsed - late else (elapsed - late) * by / (by - late)
end

-- Where the knife is now: a curve through the swing's places, so it never stops on one. `again`: another
-- swing is coming right after this one.
function KnifeSwing.step(swinger: Swinger, again: boolean): Pose
	local drawing = swinger.drawnAt ~= nil and swinger.style.Draw or nil
	local elapsed = if drawing then os.clock() - swinger.drawnAt :: number else KnifeSwing.since(swinger)
	local swings = swinger.style.Swings
	local rest = swinger.style.Rest
	local path = if drawing then drawing.Path else swings[swinger.which] or swings[1]
	local last = #path
	if elapsed >= path[last].at then
		swinger.pose = rest
		swinger.drawnAt = nil
		return rest
	end
	local start = swinger.startPose
	if swinger.late and swinger.style.Waits and not drawing then -- first back to how it is held
		if elapsed < 0 then
			swinger.pose = KnifeSwing.along({ { at = swinger.late, pose = rest } }, start, elapsed + swinger.late)
			return swinger.pose
		end
		start = rest
	end
	local function at(index: number): (number, Pose)
		if index < 1 then
			return 0, start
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
	if index == last - 1 and swinger.turning == nil and not drawing and not swinger.style.Flips then
		swinger.turning = again -- the hand turns now, ready for the next swing
	end
	local result = if swinger.style.Rigid then carried(at, index, last, elapsed) else between(at, index, last, elapsed, swinger.style.Flows)
	swinger.pose = result
	return result
end

-- Where a hand is `elapsed` seconds along places of its own, having begun at `start`.
function KnifeSwing.along(path: Path, start: Pose, elapsed: number): Pose
	if elapsed >= path[#path].at then
		return path[#path].pose
	end
	local index = 1
	while elapsed > path[index].at do
		index += 1
	end
	return carried(function(key: number): (number, Pose)
		if key < 1 then
			return 0, start
		end
		return path[key].at, path[key].pose
	end, index, #path, elapsed)
end

-- Where the empty left hand is now, for a style that has one (Loose): along its own places in the same way.
function KnifeSwing.loose(swinger: Swinger): Pose
	local loose = swinger.style.Loose :: { Rest: Pose, Swings: { Path } }
	local path = loose.Swings[swinger.which]
	local elapsed = os.clock() - swinger.swungAt - (swinger.held or 0)
	local result = if path and elapsed < path[#path].at then KnifeSwing.along(path, swinger.looseFrom or loose.Rest, elapsed) else loose.Rest
	swinger.loose = result
	return result
end

return KnifeSwing
