-- Looking over the weapon in our own hands (T): how far it is moved and turned from where it is held, at every moment.
-- GunController and KnifeController each keep an Inspector and add what step() gives. Only we see it, and anything else
-- done with the weapon stops it.
local HandPose = require(script.Parent:WaitForChild("HandPose"))
local InspectHolds = require(script.Parent:WaitForChild("InspectHolds"))
local KnifeSwing = require(script.Parent:WaitForChild("KnifeSwing"))

local InspectPose = {}

-- { right, up, back (studs), pitch, yaw, roll (degrees) }, as a KnifeSwing pose: on top of how it is held.
-- Guns have a seventh: how far the left hand has let go (0 to 1).
export type Offset = { number }
type Key = { at: number, pose: Offset }
-- Something the knife does by itself while the hand stays: from `at`, for `time` seconds, it turns `turns` times round
-- (whole ones; below 0 the other way) about `axis` through `pivot`, both in the knife's space. With a `height` it is
-- thrown up that many studs and caught; without, it goes round a finger. Half turns are kept: it stays the other way round
-- in the hand until another half turns it back.
-- `behind`: the hand takes it from above. It keeps this far away (studs, as we see it) while it comes down, goes up to it,
-- and comes onto it from there as they fall together. `even`: it goes round as fast from the first moment to the last, on
-- from the trick before and into the one after, as what spins on the tip of a finger does. Thrown off that, it slows down
-- until it is caught.
type Trick = { at: number, time: number, turns: number, axis: Vector3, pivot: Vector3, height: number?, behind: Vector3?, even: boolean? }
-- Settles: it comes to rest at each place where it turns back, rather than swinging a little past.
-- WhipAt: when it spins as it does being drawn (KnifeSwing.spin).
-- Sounds: what is heard of the hand moving on it. The tricks and the whip bring their own (soundsOf).
-- Fingers: what the right hand's do meanwhile, at so many seconds in (HandPose.along). Besides HandPose.Poses there is
-- "grip", how they hold it, "Loose", the same but half let go to show it, and "Hook", with only the index finger in it.
-- Hands: both hands have it in turn. Right and Left: where each is, as in KnifeSwing (Right has the knife's place, for that
-- hand holding it; Left the hand's own, as a style's Loose), from how they are held at rest and back to it. It begins in the
-- right one, and each of Passes throws it over to the other: as a Trick, but from the one hand to the other. Fingers: the
-- left hand's. The Path then only says how long it is.
-- Flows: the fingers go on through each of those, without stopping at it as they do otherwise.
-- Home: how a knife gets back into the fist when something stops it, for one that is often half out of it. Each is { until
-- when, a, b, c }: stopped before that (and after the one before), it goes from a moment between a and b, as far between them
-- as it had got, on or back to c, all in STOP_TIME. With a 1 after those it was half out of the hand, which first opens.
-- Leads: the Path is the hand's, as if the knife were in the fist, and the knife lies wherever the fingers have it. Otherwise
-- it's the knife's, and the fingers only have the hand move on it.
-- Swings: the parts of a butterfly knife go on through its Folds, as the fingers do with Flows, for what was worked out from
-- their weight and the way the hand goes. A Fold's `turn` is then how far round it has gone in the hand, all of it (degrees, in
-- the plane of the blade), about the first of Turns, or, for as much as its `thumb` says (0 to 1), about the second: where
-- the tip of the index finger is, and that of the thumb.
type Pass = { at: number, time: number, turns: number, pivot: Vector3, height: number }
type Hands = { Right: { Key }, Left: { Key }, Passes: { Pass }, Fingers: HandPose.Keys }
type Look = {
	Path: { Key },
	Tricks: { Trick }?,
	Settles: boolean?,
	WhipAt: number?,
	Flows: boolean?,
	Leads: boolean?,
	Swings: boolean?,
	Turns: { Vector3 }?,
	Home: { { number } }?,
	Sounds: { Heard }?,
	Fingers: HandPose.Keys?,
	Folds: { Fold }?,
	Hands: Hands?,
	Arms: Arms?,
}
-- For a gun: where the shoulders go while it is looked over (camera space), so that the arms can follow it, and how the left
-- hand hangs once it has let go.
export type Arms = { Right: Vector3, Left: Vector3, Hangs: CFrame }
-- How far a butterfly knife is folded by then, degrees: the blade about the handle in the hand, and the other handle about
-- the blade. 0 and 0 is open, SHUT and SHUT closed: the blade comes back over the top, the other handle under it.
type Fold = { at: number, blade: number, bite: number, turn: number?, thumb: number? }
-- A sound (SoundConfig) at that many seconds in, `volume` times as loud and `speed` times as fast.
export type Heard = { at: number, name: string, volume: number?, speed: number? }
export type Inspector = { look: Look, startedAt: number?, stoppedAt: number?, sounds: { Heard }, heard: number }

local STILL: Offset = { 0, 0, 0, 0, 0, 0, 0 }
local STOP_TIME = 0.14 -- seconds it takes to go back to normal when something stops it

local SHUT = -180 -- how far a butterfly knife's blade and other handle turn to close it (Fold)

local FLAT = Vector3.zAxis -- turning in the plane of the blade
local ALONG = Vector3.xAxis -- rolling about its length
local BIG_HOLE = Vector3.new(-0.194, 0, 0) -- the middle of the Skeleton's, between its blade and its handle (as its Pivot in KnifeConfig)

-- A hand that hangs loose (camera space): the ways its wrist and its thumb point.
local function hanging(wrist: Vector3, thumb: Vector3): CFrame
	local up = wrist.Unit
	local back = -(thumb - up * thumb:Dot(up)).Unit
	return CFrame.fromMatrix(Vector3.zero, up:Cross(back), up, back)
end

InspectPose.Looks = {
	-- its left side, muzzle up and to the left; over to its right side, in one hand; and back
	Gun = {
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.5, pose = { -0.35, 0.3, -0.35, 39, 47, 5, 0 } },
			{ at = 1.35, pose = { -0.37, 0.32, -0.35, 42, 51, 1, 0 } },
			{ at = 2, pose = { -0.22, 0.35, -0.35, 61, 22, 82, 1 } },
			{ at = 2.85, pose = { -0.24, 0.37, -0.35, 63, 19, 86, 1 } },
			{ at = 3.45, pose = STILL },
		},
		Settles = true,
		Arms = {
			Right = Vector3.new(1.1, -1.05, 0.8),
			Left = Vector3.new(-1.3, -1.15, -0.05),
			Hangs = hanging(Vector3.new(-0.05, 0, 0.9), Vector3.new(-0.86, -0.5, 0)), -- palm up, as it was under the gun
		},
	},
	-- the same, closer
	Sidearm = {
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.5, pose = { -0.2, 0.22, 0.2, 50, 27, -8, 0 } },
			{ at = 1.35, pose = { -0.22, 0.24, 0.2, 53, 31, -12, 0 } },
			{ at = 2, pose = { -0.22, 0.31, 0.32, 42, 30, 97, 1 } },
			{ at = 2.85, pose = { -0.24, 0.33, 0.32, 44, 27, 101, 1 } },
			{ at = 3.45, pose = STILL },
		},
		Settles = true,
		Arms = {
			Right = Vector3.new(1, -1.1, 0.8),
			Left = Vector3.new(-1.2, -1.1, 0.2),
			Hangs = hanging(Vector3.new(-0.2, 0.35, 0.9), Vector3.new(0.5, 0.8, 0)), -- thumb up
		},
	},
	-- knives, by their name in KnifeConfig
	-- thrown up end over end at once and caught from above; then its side, its back, flat on the open hand, and the other side
	Default = {
		Settles = true,
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.07, pose = { -0.01, -0.04, -0.03, 18, 15, -10 } }, -- already turning over
			{ at = 0.18, pose = { 0.01, 0.06, -0.4, 68, -39, -113 } }, -- up, and lets go
			{ at = 0.319, pose = { -0.02, 0.07, -0.36, 37, 34, -22 } }, -- the hand turns over under it
			{ at = 0.459, pose = { -0.02, 0.14, -0.28, 5, 14, -15 } },
			{ at = 0.59, pose = { 0.01, 0.35, -0.16, -20, -2, -2 } }, -- and takes it from above
			{ at = 0.68, pose = { 0.03, 0.2, -0.14, -26, -3, -5 } },
			{ at = 0.82, pose = { 0.03, 0.38, -0.15, -19, -4, -2 } },
			{ at = 1.01, pose = { 0.16, 0.35, -0.02, -1, -3, 0 } }, -- its side
			{ at = 1.23, pose = { 0.16, 0.32, -0.03, 1, -2, -2 } },
			{ at = 1.43, pose = { 0.16, 0.29, -0.1, 15, 1, -15 } }, -- its back
			{ at = 1.56, pose = { 0.1, 0.27, -0.16, 47, 35, -25 } },
			{ at = 1.71, pose = { 0.05, 0.26, -0.22, 83, 26, -75 } }, -- lying in the open hand
			{ at = 2.04, pose = { 0.07, 0.29, -0.23, 84, 16, -75 } },
			{ at = 2.19, pose = { 0.07, 0.26, -0.17, 56, -50, -131 } },
			{ at = 2.33, pose = { 0.07, 0.23, -0.12, 33, -18, -87 } }, -- the blade up, the other side
			{ at = 2.75, pose = { 0.04, 0.26, -0.14, 37, -11, -97 } },
			{ at = 2.92, pose = { 0.06, 0.13, -0.06, 19, 2, -34 } },
			{ at = 3.09, pose = { -0.01, -0.05, 0, 0, 0, 0 } },
			{ at = 3.29, pose = STILL },
		},
		Tricks = {
			{
				at = 0.155,
				time = 0.435,
				turns = -1,
				axis = FLAT,
				pivot = Vector3.new(-0.14, 0, 0),
				height = 0.74,
				behind = Vector3.new(0.22, -0.17, 0.22),
			},
		},
		Fingers = {
			{ 0, "grip" },
			{ 0.095, "grip" },
			{ 0.175, "Palm" },
			{ 0.225, "Splayed" },
			{ 0.42, "Splayed" },
			{ 0.51, "Catch" },
			{ 0.58, "Catch" },
			{ 0.64, "Cup" },
			{ 0.71, "grip" },
			{ 1.49, "grip" },
			{ 1.69, "Palm", true },
			{ 2.04, "Palm" },
			{ 2.21, "grip", true },
		},
		Sounds = { -- (the ring as it leaves the hand, a swish and the catch come with the trick)
			{ at = 0, name = "KnifeSleeve", volume = 0.75 },
			{ at = 0.105, name = "KnifeToss" },
			{ at = 0.18, name = "KnifeWhirl" },
			{ at = 0.36, name = "KnifeWhirl", volume = 0.85, speed = 1.1 },
			{ at = 0.59, name = "KnifePalm" },
			{ at = 0.68, name = "KnifeGrip", volume = 0.75 },
			{ at = 0.8, name = "KnifeSleeve", volume = 0.65, speed = 1.05 }, -- up to its side
			{ at = 1.27, name = "KnifeSleeve", volume = 0.55, speed = 0.95 }, -- its back
			{ at = 1.5, name = "KnifeSleeve", volume = 0.65 },
			{ at = 1.69, name = "KnifeGrip", speed = 0.92 }, -- it lies down in the open hand
			{ at = 2.05, name = "KnifeSleeve", volume = 0.65, speed = 1.08 },
			{ at = 2.19, name = "KnifeGrip" }, -- the fingers close again
			{ at = 2.24, name = "KnifeFlick", volume = 0.4, speed = 0.92 },
			{ at = 2.8, name = "KnifeSleeve", volume = 0.65 }, -- and back down
			{ at = 3.07, name = "KnifeGrip", volume = 0.6, speed = 1.05 },
		},
	},
	-- three times round the finger, by the big hole; thrown up and over to the left hand, which looks at both its sides; and back again
	Skeleton = {
		Path = { { at = 0, pose = STILL }, { at = 7.35, pose = STILL } },
		Tricks = {
			{ at = 0.5, time = 1.5, turns = 3, axis = FLAT, pivot = BIG_HOLE },
		},
		Fingers = {
			{ 0, "grip" },
			{ 0.18, "grip" },
			{ 0.32, "Open" },
			{ 0.48, "Clear" },
			{ 0.61, "Clear" },
			{ 0.73, "Hook" },
			{ 1.56, "Hook" },
			{ 1.7, "Clear" },
			{ 1.8, "Clear" },
			{ 1.92, "Caught" },
			{ 2.06, "Open" },
			{ 2.24, "grip", true },
			{ 2.71, "grip" },
			{ 2.78, "Open" },
			{ 3.06, "Open" },
			{ 3.56, "Idle" },
			{ 5.32, "Idle" },
			{ 5.65, "Open" },
			{ 5.88, "Open" },
			{ 5.96, "grip" },
		},
		Hands = {
			Right = {
				{ at = 0.42, pose = { 0.26, -0.45, -1.11, 59, -66, -132 } },
				{ at = 1.2, pose = { 0.27, -0.42, -1.09, 59, -66, -132 } },
				{ at = 1.98, pose = { 0.26, -0.48, -1.11, 59, -66, -132 } },
				{ at = 2.32, pose = { 0.39, -0.57, -1.22, 55, -36, -108 } },
				{ at = 2.63, pose = { 0.53, -0.84, -1.23, 44, -51, -125 } }, -- down with it,
				{ at = 2.7, pose = { 0.51, -0.73, -1.25, 47, -47, -120 } },
				{ at = 2.76, pose = { 0.47, -0.47, -1.32, 56, -13, -87 } }, -- up, and it leaves the hand,
				{ at = 2.795, pose = { 0.43, -0.32, -1.32, 57, -8, -78 } },
				{ at = 2.86, pose = { 0.41, -0.26, -1.32, 57, -7, -75 } }, -- which goes on after it
				{ at = 3, pose = { 0.49, -0.38, -1.3, 55, -6, -76 } },
				{ at = 3.51, pose = { 0.94, -0.93, -1.2, 71, -12, -51 } },
				{ at = 5.32, pose = { 0.94, -0.93, -1.2, 71, -12, -51 } },
				{ at = 5.68, pose = { 0.55, -0.72, -1.18, 130, -47, 6 } },
				{ at = 5.85, pose = { 0.44, -0.33, -1.23, 131, -41, 12 } }, -- meets it,
				{ at = 5.9, pose = { 0.41, -0.36, -1.3, 129, -35, 13 } },
				{ at = 5.98, pose = { 0.48, -0.61, -1.3, 124, -27, 15 } }, -- and gives as it takes it
				{ at = 6.1, pose = { 0.46, -0.68, -1.25, 126, -37, 10 } },
				{ at = 6.4, pose = { 0.34, -0.52, -1.16, 144, -67, 2 } },
				{ at = 6.75, pose = { 0.34, -0.52, -1.15, 145, -66, 1 } },
				{ at = 7.35, pose = { 0.68, -0.73, -1.26, 148, -81, -26 } },
			},
			Left = {
				{ at = 2, pose = { -0.58, -0.56, -1.25, 30, -57, 2 } },
				{ at = 3, pose = { -0.69, -0.74, -1.13, 59, 25, 82 } },
				{ at = 3.19, pose = { -0.58, -0.36, -1.19, 62, 30, 89 } }, -- meets it,
				{ at = 3.24, pose = { -0.55, -0.4, -1.27, 60, 26, 90 } },
				{ at = 3.32, pose = { -0.62, -0.65, -1.29, 55, 22, 95 } }, -- and gives as it takes it
				{ at = 3.44, pose = { -0.6, -0.71, -1.21, 57, 23, 89 } },
				{ at = 3.72, pose = { -0.42, -0.53, -1.01, 64, 30, 69 } },
				{ at = 4.1, pose = { -0.41, -0.51, -0.98, 65, 32, 68 } },
				{ at = 4.32, pose = { -0.55, -0.64, -1.33, 28, -45, 90 } }, -- turned over
				{ at = 4.54, pose = { -0.27, -0.64, -1.18, 22, -95, 140 } },
				{ at = 5.04, pose = { -0.28, -0.63, -1.16, 19, -93, 140 } },
				{ at = 5.29, pose = { -0.46, -0.94, -1.33, 52, -62, 143 } }, -- down,
				{ at = 5.36, pose = { -0.46, -0.83, -1.34, 48, -65, 141 } },
				{ at = 5.42, pose = { -0.45, -0.59, -1.4, 25, -76, 134 } }, -- and back
				{ at = 5.455, pose = { -0.42, -0.44, -1.41, 20, -75, 133 } },
				{ at = 5.52, pose = { -0.4, -0.39, -1.4, 19, -73, 131 } },
				{ at = 5.66, pose = { -0.48, -0.5, -1.38, 19, -75, 134 } },
				{ at = 6.52, pose = { -0.58, -0.56, -1.25, 30, -57, 2 } },
			},
			Passes = {
				{ at = 2.76, time = 0.48, turns = 1, pivot = BIG_HOLE, height = 0.75 },
				{ at = 5.42, time = 0.48, turns = 1, pivot = BIG_HOLE, height = 0.75 },
			},
			Fingers = {
				{ 0, "Idle" },
				{ 2.66, "Idle" },
				{ 2.99, "Open" },
				{ 3.22, "Open" },
				{ 3.3, "grip" },
				{ 5.37, "grip" },
				{ 5.44, "Open" },
				{ 5.72, "Open" },
				{ 6.42, "Idle" },
			},
		},
		Sounds = { -- (those of the turns round the finger come with the trick)
			{ at = 0, name = "KnifeSleeve", volume = 0.75 },
			{ at = 1.92, name = "KnifePalm", volume = 0.6 }, -- the handle back in the hand
			{ at = 2.1, name = "KnifeGrip", volume = 0.7 },
			{ at = 2.46, name = "KnifeSleeve", volume = 0.5 },
			{ at = 2.69, name = "KnifeToss" }, -- up, and over to the left hand
			{ at = 2.79, name = "KnifeWhirl", volume = 0.9, speed = 1 },
			{ at = 3.23, name = "KnifePalm" },
			{ at = 3.29, name = "KnifeGrip", volume = 0.8 },
			{ at = 3.54, name = "KnifeSleeve", volume = 0.55 },
			{ at = 4.19, name = "KnifeSleeve", volume = 0.6, speed = 0.95 }, -- its other side
			{ at = 5.12, name = "KnifeSleeve", volume = 0.5 },
			{ at = 5.35, name = "KnifeToss", speed = 1.06 }, -- and back
			{ at = 5.45, name = "KnifeWhirl", volume = 0.9, speed = 1.07 },
			{ at = 5.89, name = "KnifePalm", volume = 1.05 },
			{ at = 5.95, name = "KnifeGrip", volume = 0.85 },
			{ at = 6.2, name = "KnifeSleeve", volume = 0.55, speed = 1.05 },
			{ at = 6.9, name = "KnifeSleeve", volume = 0.6 }, -- back down
			{ at = 7.22, name = "KnifeGrip", volume = 0.55, speed = 1.05 },
		},
	},
	-- tossed up off the fist to spin on the tip of the index finger, the point up; thrown off it, caught; and a jab
	["T-Dagger"] = {
		Settles = true,
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.08, pose = { -0.11, -0.17, -0.01, 17, -1, -24 } },
			{ at = 0.13, pose = { -0.28, 0.07, -0.06, 38, -10, -50 } }, -- and tossed up
			{ at = 0.4, pose = { -0.31, 0.62, 0.02, 45, 50, -72 } }, -- onto the finger
			{ at = 0.52, pose = { -0.23, 0.5, -0.01, 54, 37, -105 } },
			{ at = 0.78, pose = { -0.24, 0.55, -0.03, 55, 24, -119 } },
			{ at = 1.06, pose = { -0.25, 0.52, -0.02, 53, 33, -113 } },
			{ at = 1.34, pose = { -0.23, 0.54, 0, 56, 41, -98 } },
			{ at = 1.5, pose = { -0.24, 0.4, 0, 54, 29, -107 } }, -- dips, to throw it
			{ at = 1.6, pose = { -0.26, 0.61, 0, 54, 43, -101 } },
			{ at = 1.92, pose = { -0.41, 0.02, 0.37, 42, 5, -142 } },
			{ at = 2.22, pose = { -0.41, 0.08, 0.26, 42, 4, -142 } },
			{ at = 2.33, pose = { -0.4, -0.07, 0.25, 40, 2, -135 } }, -- gives as it lands
			{ at = 2.58, pose = { 0.41, -0.04, 0.13, -6, 6, -2 } }, -- drawn back
			{ at = 2.65, pose = { 0.47, -0.04, 0.17, -6, 8, 4 } },
			{ at = 2.74, pose = { -0.25, 0.36, -1.2, -24, -13, 3 } }, -- and in
			{ at = 2.86, pose = { -0.17, 0.27, -1.07, -20, -13, 5 } },
			{ at = 3.36, pose = STILL },
		},
		Tricks = {
			{ at = 0.13, time = 0.27, turns = -0.5, axis = ALONG, pivot = Vector3.zero, height = 0.3, even = true },
			{ at = 0.4, time = 1.2, turns = -4.5, axis = ALONG, pivot = Vector3.zero, even = true },
			{ at = 1.6, time = 0.62, turns = -1, axis = ALONG, pivot = Vector3.zero, height = 0.75, behind = Vector3.new(0.05, -0.04, -0.24) },
		},
		Fingers = {
			{ 0, "grip" },
			{ 0.04, "grip" },
			{ 0.13, "Palm" }, -- opens under it
			{ 0.165, "Off" },
			{ 0.38, "Tip" }, -- the index finger under the middle of its bar, the others out of the way
			{ 1.61, "Tip" },
			{ 1.92, "Splayed" },
			{ 2.02, "Splayed" },
			{ 2.18, "Palm" },
			{ 2.31, "grip" }, -- shuts round its bar
		},
		Sounds = {
			{ at = 2.68, name = "KnifeSpin", volume = 1.3, speed = 0.85 }, -- the jab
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
		Fingers = {
			{ 0, "grip" },
			{ 0.55, "Loose", true },
			{ 1.2, "Loose" },
			{ 1.55, "grip", true },
			{ 2.4, "grip" },
			{ 2.55, "Hook" },
			{ 2.84, "Hook" },
			{ 3.08, "grip", true },
		},
	},
	-- its toothed back; tossed over to point down out of the fist, and a cut with it that way; tossed back; the other side
	Combat = {
		Settles = true,
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.2, pose = { -0.3, 0.18, 0.08, -42, 59, -7 } },
			{ at = 0.42, pose = { -0.34, 0.42, -0.02, -87, 55, -59 } },
			{ at = 1.05, pose = { -0.36, 0.5, -0.02, -98, 59, -63 } },
			{ at = 1.22, pose = { -0.35, 0.2, -0.02, -81, 68, -54 } }, -- dips, to throw it
			{ at = 1.34, pose = { -0.41, 0.42, -0.12, -91, 40, -71 } },
			{ at = 1.66, pose = { -0.4, 0.24, -0.08, -88, 95, -23 } }, -- gives as it lands
			{ at = 1.78, pose = { -0.68, 0.26, 0.04, -47, -27, -115 } },
			{ at = 1.9, pose = { -1.13, 0.58, 0.02, -25, 28, -25 } },
			{ at = 2.02, pose = { -1.52, 0.99, -0.09, 8, 18, -5 } },
			{ at = 2.12, pose = { -1.68, 1.18, -0.15, 20, 19, 5 } }, -- raised on the left, as the default's jab
			{ at = 2.25, pose = { -1.73, 1.24, -0.12, 20, 20, 7 } },
			{ at = 2.285, pose = { -1.58, 0.85, -0.43, 25, 10, 1 } },
			{ at = 2.315, pose = { -1.42, 0.37, -0.69, 30, 3, -6 } }, -- down into the middle
			{ at = 2.36, pose = { -1.47, 0.44, -0.5, 29, 6, -4 } },
			{ at = 2.54, pose = { -1.48, 0.41, -0.45, 28, 7, -5 } },
			{ at = 2.66, pose = { -1.36, 0.2, -0.18, 4, 16, -15 } },
			{ at = 2.78, pose = { -1.07, 0.08, -0.03, -32, 19, -40 } },
			{ at = 2.89, pose = { -0.69, 0.09, 0.01, -68, 129, 36 } },
			{ at = 2.98, pose = { -0.42, 0.16, -0.04, -83, 97, -22 } },
			{ at = 3.1, pose = { -0.43, 0.36, -0.12, -94, 62, -57 } },
			{ at = 3.52, pose = { -0.41, 0.2, -0.1, -78, 79, -33 } },
			{ at = 3.76, pose = { -0.48, 0.14, -0.12, -31, 17, -40 } },
			{ at = 4.02, pose = { -0.38, 0.18, -0.23, 5, 0, -7 } }, -- its other side
			{ at = 4.55, pose = { -0.39, 0.22, -0.24, 13, -1, 0 } },
			{ at = 5.05, pose = STILL },
		},
		Tricks = {
			{ at = 1.34, time = 0.3, turns = 0.5, axis = FLAT, pivot = Vector3.zero, height = 0.42 },
			{ at = 3.1, time = 0.42, turns = -1.5, axis = FLAT, pivot = Vector3.zero, height = 0.6 },
		},
		Fingers = {
			{ 0, "grip" },
			{ 1.23, "grip" },
			{ 1.34, "Open", true }, -- it lies on the open hand
			{ 1.4, "Open" },
			{ 1.56, "ReverseOpen" },
			{ 1.68, "Reverse" }, -- caught
			{ 2.99, "Reverse" },
			{ 3.1, "ReverseOpen", true },
			{ 3.2, "ReverseOpen" },
			{ 3.4, "Open" },
			{ 3.46, "Open" },
			{ 3.57, "grip" },
		},
		Sounds = {
			{ at = 2.25, name = "KnifeSpin", volume = 1.5, speed = 0.8 }, -- the jab
		},
	},
	-- what one does with a butterfly knife, the hand turned up to show it: shut, and open again; let go to swing round between the
	-- first two fingers, half way round in the hand, and held there from the side; shut once more, and rolled open over the thumb
	Butterfly = {
		Settles = true,
		Flows = true,
		Leads = true,
		Swings = true,
		Turns = { Vector3.new(-0.2105, 0.0789, 0), Vector3.new(-0.1789, 0.0789, 0) },
		Path = {
			{ at = 0, pose = STILL },
			{ at = 0.07, pose = { -0.079, 0.045, -0.023, 13.2, -57.3, -36.6 } },
			{ at = 0.14, pose = { -0.142, 0.146, -0.116, -11.7, -93.8, -54.5 } },
			{ at = 0.203, pose = { -0.208, 0.19, -0.131, -18.9, -87.3, -55.2 } },
			{ at = 0.265, pose = { -0.252, 0.218, -0.091, -10, -75.4, -69.1 } },
			{ at = 0.328, pose = { -0.24, 0.23, -0.103, -10.8, -44.5, -68.9 } },
			{ at = 0.39, pose = { -0.251, 0.238, -0.115, -17.7, -18.6, -59.4 } },
			{ at = 0.47, pose = { -0.251, 0.227, -0.099, -9.9, -33.6, -65.6 } },
			{ at = 0.53, pose = { -0.276, 0.227, -0.098, -7, -61, -76.3 } },
			{ at = 0.59, pose = { -0.327, 0.234, -0.106, -10.8, -84.6, -72.8 } },
			{ at = 0.647, pose = { -0.352, 0.247, -0.132, -17.6, -100.3, -70.9 } },
			{ at = 0.703, pose = { -0.329, 0.258, -0.126, -34.1, -123.1, -74.1 } },
			{ at = 0.76, pose = { -0.304, 0.227, -0.066, -43.8, -114, -94.9 } },
			{ at = 0.83, pose = { -0.307, 0.228, -0.07, -44.9, -116.4, -94.9 } },
			{ at = 0.9, pose = { -0.338, 0.237, -0.099, -39.7, -107, -83.7 } },
			{ at = 0.96, pose = { -0.338, 0.235, -0.099, -36.6, -98.4, -82.3 } },
			{ at = 1.02, pose = { -0.382, 0.241, -0.064, -21, -88.5, -78.7 } },
			{ at = 1.08, pose = { -0.431, 0.285, -0.103, -17.3, -55.5, -47.1 } },
			{ at = 1.14, pose = { -0.452, 0.302, -0.151, -26.3, -25.3, -30.1 } },
			{ at = 1.2, pose = { -0.343, 0.301, -0.15, -25.7, -67, -66.7 } },
			{ at = 1.26, pose = { -0.251, 0.265, -0.148, -39.2, -93.6, -96.1 } },
			{ at = 1.32, pose = { -0.223, 0.228, -0.176, -61.3, -106, -87.3 } },
			{ at = 1.38, pose = { -0.262, 0.228, -0.109, -55.9, -108.1, -80.8 } },
			{ at = 1.447, pose = { -0.296, 0.225, -0.067, -39.8, -110.9, -74.5 } },
			{ at = 1.513, pose = { -0.351, 0.205, -0.052, -28.1, -122.3, -84.6 } },
			{ at = 1.58, pose = { -0.266, 0.193, -0.074, -46.8, -121.1, -79 } },
			{ at = 1.64, pose = { -0.277, 0.21, -0.101, -38.5, -111.2, -78.1 } },
			{ at = 1.7, pose = { -0.315, 0.216, -0.103, -21.9, -107.5, -77.4 } },
			{ at = 1.76, pose = { -0.396, 0.208, -0.134, -0.1, -117.5, -73.3 } },
			{ at = 1.82, pose = { -0.453, 0.192, -0.145, 8.6, -179.4, -120.9 } },
			{ at = 1.89, pose = { -0.462, 0.192, -0.084, 5.4, -177.9, -125.7 } },
			{ at = 1.96, pose = { -0.497, 0.197, -0.08, 4.9, -163, -113 } },
			{ at = 2.02, pose = { -0.364, 0.171, -0.16, -10.9, -140.5, -66.1 } },
			{ at = 2.08, pose = { -0.368, 0.17, -0.094, -6.4, -112.7, -78.4 } },
			{ at = 2.14, pose = { -0.366, 0.178, -0.075, -28, -96.6, -84.4 } },
			{ at = 2.2, pose = { -0.288, 0.236, -0.079, -30.7, -104.7, -87.6 } },
			{ at = 2.26, pose = { -0.345, 0.283, -0.104, -26, -113.5, -85 } },
			{ at = 2.32, pose = { -0.366, 0.26, -0.114, -33.7, -115, -91.9 } },
			{ at = 2.38, pose = { -0.374, 0.223, -0.094, -32.6, -119.5, -103.6 } },
			{ at = 2.44, pose = { -0.324, 0.207, -0.099, -40.5, -117.2, -102.4 } },
			{ at = 2.502, pose = { -0.306, 0.202, -0.089, -39.6, -116.6, -105.8 } },
			{ at = 2.565, pose = { -0.332, 0.198, -0.057, -22.9, -117.7, -114.2 } },
			{ at = 2.623, pose = { -0.323, 0.174, -0.054, -13.8, -111.9, -113.4 } },
			{ at = 2.682, pose = { -0.312, 0.177, -0.057, -6.4, -100.3, -101.5 } },
			{ at = 2.74, pose = { -0.29, 0.182, -0.058, -3.6, -93.3, -92.5 } },
			{ at = 2.8, pose = { -0.253, 0.174, -0.055, -2.5, -90.8, -88.1 } },
			{ at = 2.86, pose = { -0.203, 0.152, -0.047, -0.3, -85.2, -81.5 } },
			{ at = 2.92, pose = { -0.144, 0.114, -0.036, 3.3, -71.1, -67.2 } },
			{ at = 2.98, pose = { -0.083, 0.067, -0.023, 5.7, -43.7, -40.1 } },
			{ at = 3.04, pose = { -0.032, 0.024, -0.01, 3.5, -14.5, -12.1 } },
			{ at = 3.1, pose = STILL },
		},
		Folds = {
			{ at = 0, blade = 0, bite = 0 },
			{ at = 0.142, blade = 0, bite = 0 },
			{ at = 0.154, blade = -3.5, bite = -8.5 },
			{ at = 0.188, blade = -18.9, bite = -42.9 },
			{ at = 0.275, blade = -69, bite = -126.8 },
			{ at = 0.354, blade = -140, bite = -164.9 },
			{ at = 0.408, blade = -179.9, bite = SHUT },
			{ at = 0.454, blade = SHUT, bite = SHUT },
			{ at = 0.5, blade = -163.5, bite = -135.8 },
			{ at = 0.583, blade = -118.1, bite = -51.6 },
			{ at = 0.65, blade = -73.6, bite = -24.8 },
			{ at = 0.7, blade = -44.3, bite = -12.7 },
			{ at = 0.725, blade = -14.3, bite = -3.1 },
			{ at = 0.733, blade = -6.8, bite = -1.4 },
			{ at = 0.767, blade = 0, bite = 0 },
			{ at = 0.892, blade = 0, bite = -0.1 },
			{ at = 0.933, blade = -8.7, bite = -29.2, turn = 4 },
			{ at = 1.012, blade = -38.2, bite = -97.7, turn = 18 },
			{ at = 1.083, blade = -96.3, bite = -135.6, turn = 48 },
			{ at = 1.129, blade = -122.4, bite = -147.6, turn = 76 },
			{ at = 1.217, blade = -104.1, bite = -96.9, turn = 114 },
			{ at = 1.233, blade = -94.9, bite = -74.4, turn = 125 },
			{ at = 1.275, blade = -68.4, bite = -28.8, turn = 150 },
			{ at = 1.317, blade = -33.5, bite = -11.1, turn = 168 },
			{ at = 1.363, blade = -6.1, bite = -1.8, turn = 178 },
			{ at = 1.379, blade = -0.1, bite = 0, turn = 180 },
			{ at = 1.571, blade = 0, bite = 0, turn = 180 },
			{ at = 1.592, blade = -2.7, bite = -6.2, turn = 180 },
			{ at = 1.608, blade = -10.4, bite = -23, turn = 180 },
			{ at = 1.633, blade = -25.8, bite = -54.8, turn = 180 },
			{ at = 1.704, blade = -81.1, bite = -138.7, turn = 180 },
			{ at = 1.733, blade = -113, bite = -156, turn = 180, thumb = 0.01 },
			{ at = 1.783, blade = -159, bite = -173.4, turn = 180, thumb = 0.07 },
			{ at = 1.821, blade = SHUT, bite = SHUT, turn = 180, thumb = 0.14 },
			{ at = 1.867, blade = SHUT, bite = SHUT, turn = 180, thumb = 0.41 },
			{ at = 1.883, blade = SHUT, bite = SHUT, turn = 180, thumb = 0.62 },
			{ at = 1.954, blade = SHUT, bite = SHUT, turn = 180, thumb = 1 },
			{ at = 1.967, blade = -177.5, bite = -173.8, turn = 181, thumb = 1 },
			{ at = 2, blade = -168.4, bite = -152, turn = 184, thumb = 1 },
			{ at = 2.017, blade = -160.3, bite = -133.8, turn = 187, thumb = 1 },
			{ at = 2.092, blade = -130.8, bite = -88.1, turn = 201, thumb = 1 },
			{ at = 2.167, blade = -107, bite = -84.7, turn = 240, thumb = 1 },
			{ at = 2.212, blade = -93, bite = -82.7, turn = 264, thumb = 1 },
			{ at = 2.333, blade = -29.4, bite = -56.3, turn = 334, thumb = 1 },
			{ at = 2.383, blade = -6.9, bite = -17.5, turn = 354, thumb = 1 },
			{ at = 2.438, blade = 0, bite = 0, turn = 360, thumb = 1 },
		},
		Fingers = {
			{ 0, "grip" }, { 0.037, "grip" }, { 0.075, "Look1" }, { 0.113, "Look2" }, { 0.141, "Look3" }, { 0.186, "Look4" },
			{ 0.246, "Look5" }, { 0.3, "Look6" }, { 0.361, "Look7" }, { 0.41, "Look8" }, { 0.455, "Look8" },
			{ 0.509, "Look9" }, { 0.571, "Look10" }, { 0.627, "Look11" }, { 0.706, "Look12" }, { 0.73, "Look13" },
			{ 0.735, "Look14" }, { 0.778, "Look15" }, { 0.794, "Look16" }, { 0.842, "Look17" }, { 0.89, "Let" },
			{ 0.924, "Look18" }, { 0.974, "Look19" }, { 0.994, "Look20" }, { 1.038, "Look21" }, { 1.088, "Look22" },
			{ 1.129, "Look23" }, { 1.174, "Look24" }, { 1.219, "Look25" }, { 1.268, "Look26" }, { 1.307, "Look27" },
			{ 1.347, "Look28" }, { 1.378, "Look29" }, { 1.426, "Look30" }, { 1.465, "Look31" }, { 1.51, "Look31" },
			{ 1.522, "Look32" }, { 1.53, "Look33" }, { 1.536, "Look34" }, { 1.541, "Look35" }, { 1.593, "Look36" },
			{ 1.666, "Look37" }, { 1.721, "Look38" }, { 1.802, "Look39" }, { 1.843, "Look40" }, { 1.876, "Look41" },
			{ 1.915, "Look42" }, { 1.955, "Look43" }, { 2.005, "Look44" }, { 2.068, "Look45" }, { 2.122, "Look46" },
			{ 2.162, "Look47" }, { 2.211, "Look48" }, { 2.268, "Look49" }, { 2.338, "Look50" }, { 2.394, "Look51" },
			{ 2.405, "Look52" }, { 2.459, "Look53" }, { 2.474, "Look54" }, { 2.497, "Look55" }, { 2.537, "Look56" },
			{ 2.577, "grip" }, { 3.1, "grip" },
		},
		Home = {
			{ 0.476, 0, 0.476, 0 },
			{ 0.621, 2.357, 2.357, 2.577, 1 },
			{ 0.728, 2.166, 2.166, 2.577, 1 },
			{ 0.785, 2.326, 2.326, 2.577, 1 },
			{ 0.904, 2.474, 2.474, 2.577, 1 },
			{ 0.959, 2.326, 2.326, 2.577, 1 },
			{ 1.375, 2.166, 2.166, 2.577, 1 },
			{ 1.557, 2.326, 2.326, 2.577, 1 },
			{ 1.822, 2.166, 2.166, 2.577, 1 },
			{ 1.961, 2.326, 2.326, 2.577, 1 },
			{ 2.015, 2.248, 2.248, 2.577, 1 },
			{ 2.079, 2.326, 2.326, 2.577, 1 },
			{ 2.129, 2.129, 2.129, 2.577, 1 },
			{ 2.577, 2.129, 2.577, 2.577 },
			{ 3.1, 2.577, 2.577, 2.577 },
		},
		Sounds = {
			{ at = 0, name = "KnifeSleeve", volume = 0.75 },
			{ at = 0.14, name = "KnifeFlick", volume = 0.7 },
			{ at = 0.23, name = "KnifeSpin", volume = 0.8, speed = 1.05 },
			{ at = 0.4, name = "KnifeCatch", volume = 0.8, speed = 1.25 },
			{ at = 0.46, name = "KnifeFlick", volume = 0.6 },
			{ at = 0.55, name = "KnifeSpin", volume = 0.8, speed = 1.1 },
			{ at = 0.75, name = "KnifeCatch", speed = 1.15 },
			{ at = 0.89, name = "KnifeFlick", volume = 0.6 },
			{ at = 1.02, name = "KnifeSpin", volume = 0.8, speed = 1.05 },
			{ at = 1.22, name = "KnifeSpin", volume = 0.8, speed = 1.15 },
			{ at = 1.37, name = "KnifeCatch", volume = 0.9, speed = 1.2 },
			{ at = 1.46, name = "KnifeGrip", volume = 0.4 },
			{ at = 1.57, name = "KnifeFlick", volume = 0.6 },
			{ at = 1.68, name = "KnifeSpin", volume = 0.8, speed = 1.1 },
			{ at = 1.81, name = "KnifeCatch", volume = 0.7, speed = 1.3 },
			{ at = 1.97, name = "KnifeFlick", volume = 0.6 },
			{ at = 2.09, name = "KnifeSpin", volume = 0.8 },
			{ at = 2.26, name = "KnifeSpin", volume = 0.8, speed = 1.12 },
			{ at = 2.42, name = "KnifeCatch", speed = 1.15 },
			{ at = 2.54, name = "KnifeGrip", volume = 0.6 },
			{ at = 2.86, name = "KnifeSleeve", volume = 0.5 },
		},
	},
} :: { [string]: Look }

-- What some knives do in the hand while they are taken out, on top of the way the hand goes (KnifeSwing's Draw). Their
-- Path only says how long that is: until it can be swung.
InspectPose.Draws = {
	-- tossed over off the open hand on its way up
	Combat = {
		Path = { { at = 0, pose = STILL }, { at = 0.65, pose = STILL } },
		Tricks = {
			{ at = 0.2, time = 0.26, turns = 1, axis = FLAT, pivot = Vector3.zero, height = 0.45 },
		},
		Fingers = {
			{ 0, "grip" },
			{ 0.12, "grip" },
			{ 0.21, "Open", true },
			{ 0.4, "Open" },
			{ 0.49, "grip" },
		},
	},
	-- up shut, held by the one handle; the rest of it is whipped over, and the other handle swings round into the hand
	Butterfly = {
		Path = { { at = 0, pose = STILL }, { at = 0.65, pose = STILL } },
		Flows = true,
		Leads = true,
		Swings = true,
		Folds = {
			{ at = 0.09, blade = SHUT, bite = SHUT },
			{ at = 0.134, blade = -168, bite = SHUT },
			{ at = 0.159, blade = -149, bite = SHUT },
			{ at = 0.2, blade = -102, bite = SHUT },
			{ at = 0.286, blade = -12, bite = SHUT },
			{ at = 0.323, blade = 0, bite = -174 },
			{ at = 0.382, blade = 0, bite = -133 },
			{ at = 0.409, blade = 0, bite = -103 },
			{ at = 0.455, blade = 0, bite = -51 },
			{ at = 0.488, blade = 0, bite = -21 },
			{ at = 0.509, blade = 0, bite = -9 },
			{ at = 0.548, blade = 0, bite = 0 },
		},
		Fingers = {
			{ 0, "Cast" }, { 0.29, "Cast" }, { 0.32, "Over1" }, { 0.35, "Over2" }, { 0.38, "Let" }, { 0.52, "Let" },
			{ 0.555, "Take1" }, { 0.583, "Take2" }, { 0.61, "grip" },
		},
		Sounds = {
			{ at = 0.11, name = "KnifeFlick" },
			{ at = 0.2, name = "KnifeSpin", volume = 0.9, speed = 1.15 },
			{ at = 0.31, name = "KnifeCatch", volume = 0.5, speed = 1.4 },
			{ at = 0.4, name = "KnifeSpin", volume = 0.7, speed = 1.05 },
			{ at = 0.54, name = "KnifeCatch", speed = 1.15 },
			{ at = 0.59, name = "KnifeGrip", volume = 0.5 },
		},
	},
} :: { [string]: Look }

-- And what a knife does in the hand while it is swung (KnifeSwing: Flips). Their Path only says how long that is.
InspectPose.Flips = {
	-- after a cut: the other handle let go of as the hand comes back, to swing out to the back of the blade and round again
	Drop = {
		Path = { { at = 0, pose = STILL }, { at = 0.661, pose = STILL } },
		Flows = true,
		Leads = true,
		Swings = true,
		Folds = {
			{ at = 0.3, blade = 0, bite = 0 },
			{ at = 0.327, blade = 0, bite = -15 },
			{ at = 0.342, blade = 0, bite = -33 },
			{ at = 0.365, blade = 0, bite = -73 },
			{ at = 0.406, blade = 0, bite = -147 },
			{ at = 0.421, blade = 0, bite = -166 },
			{ at = 0.448, blade = 0, bite = SHUT },
			{ at = 0.477, blade = 0, bite = -163 },
			{ at = 0.492, blade = 0, bite = -143 },
			{ at = 0.529, blade = 0, bite = -75 },
			{ at = 0.552, blade = 0, bite = -35 },
			{ at = 0.567, blade = 0, bite = -16 },
			{ at = 0.594, blade = 0, bite = 0 },
		},
		Fingers = {
			{ 0, "grip" }, { 0.235, "grip" }, { 0.259, "Let1" }, { 0.282, "Let2" }, { 0.305, "Let" }, { 0.565, "Let" },
			{ 0.601, "Take1" }, { 0.631, "Take2" }, { 0.661, "grip" },
		},
		Sounds = {
			{ at = 0.3, name = "KnifeFlick", volume = 0.56 },
			{ at = 0.37, name = "KnifeSpin", volume = 0.64 },
			{ at = 0.44, name = "KnifeCatch", volume = 0.32, speed = 1.4 },
			{ at = 0.52, name = "KnifeSpin", volume = 0.56, speed = 1.05 },
			{ at = 0.58, name = "KnifeCatch", volume = 0.8, speed = 1.15 },
			{ at = 0.65, name = "KnifeGrip", volume = 0.4 },
		},
	},
	-- turned over in the hand on the way up; and rolled back upright along the fingers into the palm, and flipped as those are, on the way back
	Over = {
		Path = { { at = 0, pose = STILL }, { at = 1.092, pose = STILL } },
		Flows = true,
		Swings = true,
		Folds = {
			{ at = 0.726, blade = 0, bite = 0 },
			{ at = 0.753, blade = 0, bite = -14 },
			{ at = 0.768, blade = 0, bite = -32 },
			{ at = 0.793, blade = 0, bite = -74 },
			{ at = 0.824, blade = 0, bite = -132 },
			{ at = 0.834, blade = 0, bite = -148 },
			{ at = 0.849, blade = 0, bite = -166 },
			{ at = 0.876, blade = 0, bite = SHUT },
			{ at = 0.903, blade = 0, bite = -166 },
			{ at = 0.918, blade = 0, bite = -148 },
			{ at = 0.928, blade = 0, bite = -132 },
			{ at = 0.959, blade = 0, bite = -74 },
			{ at = 0.984, blade = 0, bite = -32 },
			{ at = 0.999, blade = 0, bite = -14 },
			{ at = 1.026, blade = 0, bite = 0 },
		},
		Fingers = {
			{ 0, "grip" }, { 0.005, "grip" }, { 0.052, "Roll1" }, { 0.1, "Roll2" }, { 0.155, "Roll3" }, { 0.21, "Reverse" },
			{ 0.46, "Reverse" }, { 0.504, "Back1" }, { 0.576, "Back2" }, { 0.603, "Back3" }, { 0.661, "Back4" },
			{ 0.67, "Back5" }, { 0.693, "Back6" }, { 0.726, "Back7" }, { 0.746, "Let" }, { 0.996, "Let" }, { 1.032, "Take1" },
			{ 1.062, "Take2" }, { 1.092, "grip" },
		},
		Sounds = {
			{ at = 0.09, name = "KnifeSpin", volume = 0.7, speed = 0.95 },
			{ at = 0.2, name = "KnifeGrip", volume = 0.8 },
			{ at = 0.53, name = "KnifeSpin", volume = 0.6, speed = 0.95 },
			{ at = 0.7, name = "KnifeCatch", volume = 0.35, speed = 1.3 },
			{ at = 0.74, name = "KnifeFlick", volume = 0.56 },
			{ at = 0.81, name = "KnifeSpin", volume = 0.64 },
			{ at = 0.87, name = "KnifeCatch", volume = 0.32, speed = 1.4 },
			{ at = 0.95, name = "KnifeSpin", volume = 0.56, speed = 1.05 },
			{ at = 1.01, name = "KnifeCatch", volume = 0.8, speed = 1.15 },
			{ at = 1.08, name = "KnifeGrip", volume = 0.4 },
		},
	},
} :: { [string]: Look }

-- How far round the finger it is, for how much of the time has gone: off quickly, on evenly, and slowing down for the
-- hand to close on it; and the other way about.
local OFF, BACK = 0.12, 0.35 -- of the time
local TOP = 1 / (1 - OFF / 2 - BACK / 2)
local function spun(x: number): number
	if x < OFF then
		return TOP * x * x / (2 * OFF)
	elseif x < 1 - BACK then
		return TOP * (x - OFF / 2)
	end
	return 1 - TOP * (1 - x) ^ 2 / (2 * BACK)
end
local function spunAt(part: number): number
	if part < spun(OFF) then
		return math.sqrt(2 * OFF * part / TOP)
	elseif part < spun(1 - BACK) then
		return part / TOP + OFF / 2
	end
	return 1 - math.sqrt(2 * BACK * (1 - part) / TOP)
end

-- All there is to hear of one, in order: its own, and for each trick the flick that sends it off, a swish every time
-- round and the hand closing on it at the end.
local function soundsOf(look: Look): { Heard }
	local sounds: { Heard } = table.clone(look.Sounds or {} :: { Heard })
	local function add(at: number, name: string, volume: number?, speed: number?)
		table.insert(sounds, { at = at, name = name, volume = volume, speed = speed })
	end
	local tricks = look.Tricks or {} :: { Trick }
	local function follows(first: Trick?, second: Trick?): boolean -- the one goes straight on from the other
		return first ~= nil and second ~= nil and second.at - first.at - first.time < 0.02
	end
	for i, trick in tricks do
		local turns = math.abs(trick.turns)
		if trick.height or not follows(tricks[i - 1], trick) then
			add(trick.at, "KnifeFlick")
		end
		for turn = 1, math.ceil(turns) do
			local round = (turn - 0.5) / turns -- as it is half way round
			if not trick.height and not trick.even then -- that does not go evenly (InspectPose.trick): when it has got that far
				round = spunAt(round)
			end
			add(trick.at + trick.time * round, "KnifeSpin", nil, 1 + 0.06 * (turn - 1))
		end
		if trick.height and follows(trick, tricks[i + 1]) then -- only onto a fingertip
			add(trick.at + trick.time, "KnifeCatch", 0.4, 1.25)
		elseif trick.height then
			add(trick.at + trick.time, "KnifeCatch")
		elseif not trick.even then -- round a finger: it only comes to rest in the hand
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

-- `look` for a gun with its own places: the times and the drifting stay.
local DRIFT_LEFT, DRIFT_RIGHT = { -0.02, 0.02, 0, 3, 4, -4 }, { -0.02, 0.02, 0, 2, -3, 4 }
local function lookOf(look: Look, hold: { Left: { number }, Right: { number } }): Look
	local function key(index: number, place: { number }, drift: { number }?): Key
		local pose = {}
		for i, value in place do
			pose[i] = value + (if drift then drift[i] else 0)
		end
		pose[7] = look.Path[index].pose[7]
		return { at = look.Path[index].at, pose = pose }
	end
	local own = table.clone(look)
	own.Path = {
		look.Path[1],
		key(2, hold.Left),
		key(3, hold.Left, DRIFT_LEFT),
		key(4, hold.Right),
		key(5, hold.Right, DRIFT_RIGHT),
		look.Path[6],
	}
	return own
end

-- `gun`: which gun it is, for one held as InspectHolds has it.
function InspectPose.new(name: string, gun: string?): Inspector
	local look = InspectPose.Looks[name] or InspectPose.Looks.Default
	local hold = if gun then InspectHolds[gun] else nil
	return InspectPose.of(if hold then lookOf(look, hold) else look)
end

-- What the knife of that name does while it is taken out, already started; nil if it does nothing of its own.
function InspectPose.draw(name: string): Inspector?
	local look = InspectPose.Draws[name]
	local inspector = look and InspectPose.of(look)
	if inspector then
		InspectPose.start(inspector)
	end
	return inspector
end

function InspectPose.of(look: Look): Inspector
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

-- As HandPose.along, for a look that Flows: a curve through the poses.
local function flowing(keys: HandPose.Keys, own: { [string]: HandPose.Pose }, at: number): HandPose.Pose
	local function named(index: number): HandPose.Pose
		return own[keys[index][2]] or HandPose.Poses[keys[index][2]] or own.grip
	end
	local last = #keys
	if at <= keys[1][1] then
		return named(1)
	elseif at >= keys[last][1] then
		return named(last)
	end
	local index = 2
	while at > keys[index][1] do
		index += 1
	end
	local from, to = named(index - 1), named(index)
	if from == to then
		return to
	end
	local before, after = if index > 2 then named(index - 2) else nil, if index < last then named(index + 1) else nil
	local span = keys[index][1] - keys[index - 1][1]
	local x = (at - keys[index - 1][1]) / span
	local x2, x3 = x * x, x * x * x
	local result = table.create(#from)
	for i = 1, math.max(#from, #to) do
		local a, b = from[i] or 0, to[i] or 0
		local speed = (b - a) / span
		local v1 = if before then settled((a - (before[i] or 0)) / (keys[index - 1][1] - keys[index - 2][1]), speed) else 0
		local v2 = if after then settled(speed, ((after[i] or 0) - b) / (keys[index + 1][1] - keys[index][1])) else 0
		result[i] = (2 * x3 - 3 * x2 + 1) * a + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * b + (x3 - x2) * span * v2
	end
	return result
end

-- Stopped at `stopped` seconds in, with `share` of the time it takes left, for a look with a way Home: the moment it is at as it
-- goes home, how much there still is of how it was, the moment it goes home from, and how much there still is of how the knife
-- was turned and folded.
local OUT_BY, IN_FROM = 0.5, 0.3 -- one in the air or going round the finger is back first, and the hand closes on it after
local OPEN_BY, COMES, LANDS, CLOSES = 0.3, 0.12, 0.62, 0.5 -- the hand opens, the knife comes round into it, and it closes
local function homeward(look: Look, stopped: number, share: number): (number, number, number, number)
	local after, from, to, opens = 0, 0, 0, false
	for _, way in look.Home :: { { number } } do
		if stopped < way[1] then
			from, to, opens = way[2] + (way[3] - way[2]) * (stopped - after) / (way[1] - after), way[4], way[5] ~= nil
			break
		end
		after = way[1]
	end
	local x, left = 1 - share, share
	if opens then
		local come = math.clamp((x - COMES) / (LANDS - COMES), 0, 1)
		return from + (to - from) * math.max((x - CLOSES) / (1 - CLOSES), 0), math.max(1 - x / OPEN_BY, 0), from, 1 - come * come * (3 - 2 * come)
	end
	for _, trick in look.Tricks or {} :: { Trick } do
		if stopped > trick.at and stopped < trick.at + trick.time then
			x, left = math.max((x - IN_FROM) / (1 - IN_FROM), 0), math.max(1 - x / OUT_BY, 0)
		end
	end
	return from + (to - from) * x, left, from, left
end

-- How the right hand's fingers are now, for one that holds it as `own.grip` ("Loose" and "Hook" are in there too: see
-- Look); nil when it isn't being looked over.
function InspectPose.fingers(inspector: Inspector, own: { [string]: HandPose.Pose }): HandPose.Pose?
	local elapsed, share = progress(inspector)
	local keys = inspector.look.Fingers
	if not elapsed or not keys then
		return nil
	end
	if not inspector.look.Flows then
		return HandPose.lerp(own.grip, HandPose.along(keys, own, elapsed), share)
	elseif not inspector.stoppedAt or not inspector.look.Home then
		return HandPose.lerp(own.grip, flowing(keys, own, elapsed), share)
	end
	local at, left, from = homeward(inspector.look, elapsed, share)
	local result, was, instead = table.clone(flowing(keys, own, at)), flowing(keys, own, elapsed), flowing(keys, own, from)
	for i = 1, #was do
		result[i] = (result[i] or 0) + (was[i] - (instead[i] or 0)) * left
	end
	return result
end

-- How far what it holds hangs on its index finger alone, going round that: 0 to 1.
local DRIVE = math.rad(5) -- how far the wrist goes to and fro as it does
local HOOK_IN, HOOK_OUT = 0.16, 0.2 -- seconds for it to slide out to the finger, and back into the hand
function InspectPose.hooked(inspector: Inspector): number
	local elapsed, share = progress(inspector)
	for _, trick in if elapsed then inspector.look.Tricks or {} else {} do
		if not trick.height then
			local since, left = elapsed :: number - (trick.at - HOOK_IN), trick.at + trick.time + 0.06 - elapsed :: number
			if since > 0 and left > 0 then
				local x = math.min(since / HOOK_IN, left / HOOK_OUT, 1)
				return x * x * (3 - 2 * x) * share
			end
		end
	end
	return 0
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

-- How far the blade and the other handle of a butterfly knife are folded `elapsed` seconds in, degrees, and how far it is
-- turned in the hand (Swings).
local function foldedAt(look: Look, elapsed: number): (number, number, number, number)
	local folds = look.Folds :: { Fold }
	local index = 1
	while index < #folds and elapsed > folds[index].at do
		index += 1
	end
	local to = folds[index]
	local from = folds[index - 1] or to
	local x = if to == from then 1 else math.clamp((elapsed - from.at) / (to.at - from.at), 0, 1)
	if look.Swings then
		local before, after = folds[index - 2], folds[index + 1]
		local span = math.max(to.at - from.at, 0.001)
		local x2, x3 = x * x, x * x * x
		local function through(of: (Fold) -> number): number
			local a, b = of(from), of(to)
			local speed = (b - a) / span
			local v1 = if before then settled((a - of(before)) / (from.at - before.at), speed) else 0
			local v2 = if after then settled(speed, (of(after) - b) / (after.at - to.at)) else 0
			return (2 * x3 - 3 * x2 + 1) * a + (x3 - 2 * x2 + x) * span * v1 + (3 * x2 - 2 * x3) * b + (x3 - x2) * span * v2
		end
		return through(function(fold)
			return fold.blade
		end), through(function(fold)
			return fold.bite
		end), through(function(fold)
			return fold.turn or 0
		end), through(function(fold)
			return fold.thumb or 0
		end)
	end
	-- it is flung: soon under way, and stopped by the hand or the other handle
	x = math.sin(x ^ 1.4 * math.pi / 2)
	return from.blade + (to.blade - from.blade) * x, from.bite + (to.bite - from.bite) * x, 0, 0
end

-- The same by now, on its way home too.
local function foldedNow(inspector: Inspector, elapsed: number, share: number): (number, number, number, number)
	local look = inspector.look
	local blade, bite, turn, thumb = foldedAt(look, elapsed)
	if inspector.stoppedAt and look.Home then
		local at, _, from, left = homeward(look, elapsed, share)
		local toBlade, toBite, toTurn, toThumb = foldedAt(look, at)
		local offBlade, offBite, offTurn, offThumb = foldedAt(look, from)
		return toBlade + (blade - offBlade) * left,
			toBite + (bite - offBite) * left,
			toTurn + ((turn - offTurn + 180) % 360 - 180) * left, -- the short way round
			toThumb + (thumb - offThumb) * left
	end
	return blade * share, bite * share, turn * share, thumb
end

-- How far they are now (Fold), radians.
function InspectPose.folded(inspector: Inspector): (number, number)
	local elapsed, share = progress(inspector)
	if not elapsed or not inspector.look.Folds then
		return 0, 0
	end
	local blade, bite = foldedNow(inspector, elapsed, share)
	return math.rad(blade), math.rad(bite)
end

-- Whether the hand goes where the path has it, with the knife wherever the fingers have that (Leads).
function InspectPose.leads(inspector: Inspector?): boolean
	return inspector ~= nil and inspector.look.Leads == true and progress(inspector) ~= nil
end

-- Where that moves its blade and its other handle, in the space of the one in the hand. `pins`: KnifeConfig's Folds.
function InspectPose.foldedParts(pins: { [string]: Vector3 }, blade: number, bite: number, scale: number): { [string]: CFrame }
	local function about(pin: Vector3, angle: number): CFrame
		return CFrame.new(pin * scale) * CFrame.Angles(0, 0, angle) * CFrame.new(-pin * scale)
	end
	local moved = about(pins.Blade, blade)
	return { Blade = moved, Bite = moved * about(pins.Bite, bite) }
end

local function eased(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- The knife (in camera space) and the hand on it (in the knife's), with whatever trick it is doing by now. `scale`: how
-- big it is drawn.
function InspectPose.trick(inspector: Inspector, knife: CFrame, hand: CFrame, scale: number): (CFrame, CFrame)
	local elapsed, share = progress(inspector)
	local turns = inspector.look.Turns
	if not elapsed then
		return knife, hand
	elseif turns then
		local _, _, turn, thumb = foldedNow(inspector, elapsed, share)
		local pivot = turns[1]:Lerp(turns[2], thumb) * scale
		local over = CFrame.new(pivot) * CFrame.fromAxisAngle(FLAT, math.rad(turn)) * CFrame.new(-pivot)
		return knife * over, over:Inverse() * hand
	elseif inspector.stoppedAt and inspector.look.Home then
		local _, left = homeward(inspector.look, elapsed, share)
		share = left
	end
	local kept = 0 -- half turns made so far
	local tricks = inspector.look.Tricks or {} :: { Trick }
	for i, trick in tricks do
		local x = (elapsed - trick.at) / trick.time
		if x >= 1 then
			kept = (kept + trick.turns) % 1
			if kept > 0 then
				local over = CFrame.new(trick.pivot * scale) * CFrame.fromAxisAngle(trick.axis, kept * 2 * math.pi * share) * CFrame.new(-trick.pivot * scale)
				if i == #tricks or elapsed < tricks[i + 1].at then
					return knife * over, over:Inverse() * hand
				end
			end
			continue
		elseif x <= 0 then
			continue
		end
		local height = trick.height
		local turned = if height or trick.even then x else spun(x) -- in the air it goes round evenly
		if height and not trick.even and i > 1 and tricks[i - 1].even then -- thrown with the spin it has, which is gone as it is caught
			turned = x + math.sin(math.pi * x) / math.pi
		end
		local angle = ((kept + trick.turns * turned) * 2 * math.pi + math.pi) % (2 * math.pi) - math.pi -- the short way back if it is stopped
		local pivot = CFrame.new(trick.pivot * scale)
		local lift = 4 * (height or 0) * x * (1 - x) * share
		local moved = CFrame.new(0, lift, 0)
			* knife
			* pivot
			* CFrame.fromAxisAngle(trick.axis, angle * share)
			* pivot:Inverse()
		local hold = knife * hand
		if not height and not trick.even then -- the finger keeps it going
			local drive = DRIVE * math.sin(angle) * math.min(x / 0.1, (1 - x) / 0.25, 1) * share
			hold = knife * pivot * CFrame.fromAxisAngle(trick.axis, drive) * pivot:Inverse() * hand
		end
		if trick.behind then
			local with, back = eased((x - 0.35) / 0.4), eased((x - 0.2) / 0.35) * (1 - eased((x - 0.76) / 0.24))
			hold += Vector3.new(0, lift * with, 0) + trick.behind * back * share
		end
		return moved, moved:Inverse() * hold
	end
	return knife, hand
end

-- What a knife is doing in the hand as it is swung, for a style with Flips (KnifeSwing); nil for any other. Asked for every
-- frame, before KnifeSwing.step. A swing that begins before the last one's flip is over, or while the knife is still being
-- looked over, begins with what is left of that, hurried: `doing` is that one until then, and `lead` has the arm go on from
-- where it was.
local HURRIES, HURRIES_IN = 0.13, 0.1 -- seconds that takes at most; and before a swing that Waits
export type Flip = {
	swungAt: number, -- which swing it is for
	doing: Inspector,
	own: Inspector,
	last: Inspector?, -- the one before, with how far that had got and how much there was left of it
	at: number,
	left: number,
	late: number, -- seconds until it has the hand to itself
	elapsed: number,
	from: CFrame?, -- where the hand was as it began, and where it is now (camera space)
	hand: CFrame?,
}
function InspectPose.flip(swinger: KnifeSwing.Swinger, looking: Inspector?): Flip?
	local names = swinger.style.Flips
	if not names then
		return nil
	end
	local now = os.clock()
	local flip = swinger.flip :: Flip?
	if not flip or flip.swungAt ~= swinger.swungAt then
		local own = InspectPose.of(InspectPose.Flips[names[swinger.which]])
		local at = if flip then flip.elapsed else 0
		local path = if flip then flip.own.look.Path else nil
		local left = if path then path[#path].at - at else 0
		local late = if left > 0 then math.min(left, if swinger.style.Waits then HURRIES_IN else HURRIES) else 0
		if looking and progress(looking) then
			late = math.max(late, STOP_TIME)
		end
		local begun: Flip = {
			swungAt = swinger.swungAt,
			doing = own,
			own = own,
			last = if left > 0 and flip then flip.own else nil,
			at = at,
			left = left,
			late = late,
			elapsed = 0,
			from = if late > 0 and flip then flip.hand else nil,
			hand = nil,
		}
		flip = begun
		swinger.flip, swinger.late = begun, if late > 0 then late else nil
	end
	local this = flip :: Flip
	this.elapsed = math.max(KnifeSwing.since(swinger), 0)
	this.own.startedAt = now - this.elapsed
	this.doing = this.own
	local since = now - swinger.swungAt - (swinger.held or 0)
	if this.last and since < this.late then
		this.last.startedAt = now - (this.at + this.left * since / this.late)
		this.doing = this.last
	end
	return this
end

-- Where the knife is, for that hand on it (in its own space), which goes on from where it was as the swing began. `to`: where
-- the swing has the hand by itself (camera space).
function InspectPose.lead(flip: Flip, swinger: KnifeSwing.Swinger, knife: CFrame, hand: CFrame, to: CFrame): CFrame
	local x = (os.clock() - swinger.swungAt - (swinger.held or 0)) / flip.late
	if flip.from and x < 1 then
		knife = flip.from:Lerp(to, x) * hand:Inverse()
	end
	flip.hand = knife * hand
	return knife
end

-- For a look with both hands (Hands): where the right one has the knife and where the left one is, at `at` seconds in or by
-- now, and how much of it there is (0 to 1); nil without. `style`: how it is held at rest (KnifeSwing).
local HANDS_IN = 0.2 -- seconds until it is all there
function InspectPose.hands(inspector: Inspector, style: any, at: number?): (Offset?, Offset, number)
	local elapsed, share = progress(inspector)
	local both = inspector.look.Hands
	if not elapsed or not both or not style.Loose then
		return nil, STILL, 0
	end
	local by = at or elapsed
	return KnifeSwing.along(both.Right, style.Rest, by), KnifeSwing.along(both.Left, style.Loose.Rest, by), share * eased(elapsed / HANDS_IN)
end

-- And where the knife is, when it isn't in the right hand (nil if it is): in the left, or on its way. `held`: where that hand
-- has it then (true for the left).
function InspectPose.passed(inspector: Inspector, scale: number, held: (boolean, number) -> CFrame): CFrame?
	local elapsed = progress(inspector)
	local both = inspector.look.Hands
	if not elapsed or not both then
		return nil
	end
	local left = false
	for _, pass in both.Passes do
		local x = (elapsed - pass.at) / pass.time
		if x <= 0 then
			break
		elseif x < 1 then
			local from, to = held(left, pass.at), held(not left, pass.at + pass.time)
			local pivot = pass.pivot * scale
			local round = math.min(x / 0.88, 1) -- (straight again just before it is caught)
			local angle = pass.turns * (round - 0.04 * math.sin(2 * math.pi * round)) * 2 * math.pi -- (nearly evenly, as it does in the air)
			return CFrame.new((from * pivot):Lerp(to * pivot, x) + Vector3.new(0, 4 * pass.height * x * (1 - x), 0))
				* from.Rotation:Lerp(to.Rotation, eased(x))
				* CFrame.fromAxisAngle(FLAT, angle)
				* CFrame.new(-pivot)
		end
		left = not left
	end
	return if left then held(true, elapsed) else nil
end

-- What the left hand's fingers do in it (as the right hand's: fingers).
function InspectPose.others(inspector: Inspector, own: { [string]: HandPose.Pose }): HandPose.Pose?
	local elapsed = progress(inspector)
	local both = inspector.look.Hands
	return if elapsed and both then HandPose.along(both.Fingers, own, elapsed) else nil
end

-- How far the arms go along with a gun that is looked over (0 to 1), and how: for ViewmodelController.loosen. They do so
-- soon after it begins, and until it is nearly back.
local ARMS_IN, ARMS_OUT = 0.35, 0.42 -- seconds
function InspectPose.arms(inspector: Inspector): (number, Arms?)
	local elapsed, share = progress(inspector)
	local look = inspector.look
	if not elapsed or not look.Arms then
		return 0, nil
	end
	local function eased(x: number): number
		x = math.clamp(x, 0, 1)
		return x * x * (3 - 2 * x)
	end
	return eased(elapsed / ARMS_IN) * eased((look.Path[#look.Path].at - elapsed) / ARMS_OUT) * share, look.Arms
end

-- The same as a turn about `pivot`, in the space of what is held.
function InspectPose.about(offset: Offset, pivot: Vector3): CFrame
	return CFrame.new(pivot + Vector3.new(offset[1], offset[2], offset[3]))
		* CFrame.fromEulerAnglesYXZ(math.rad(offset[4]), math.rad(offset[5]), math.rad(offset[6]))
		* CFrame.new(-pivot)
end

return InspectPose
