-- Tuning for player movement. Speeds are in studs/second, accelerations in studs/second^2.
return {
	RunSpeed = 25, -- default; there is no sprint
	WalkSpeed = 16, -- holding the walk key
	EmptyHandsSpeed = 28, -- running with the knife out (3 on the hotbar), or nothing in hand
	CrouchSpeed = 5,

	-- Ground, the Counter-Strike way: friction is always dragging and input pushes against it,
	-- so you glide after letting go and tapping the opposite key (counter-strafe) stops you sharply.
	Friction = 9, -- higher = shorter glide
	StopSpeed = 5, -- below this, friction stops you at a steady rate instead of crawling
	Accelerate = 6, -- higher = reach top speed sooner
	SlowAccelerate = 12, -- the same while crouched or aiming; has to be above Friction to reach those speeds

	-- Jumping and bunny hopping: pressing jump again just before you land skips the ground
	-- friction and keeps your speed. In the air your momentum follows the camera, and A/D strafe.
	JumpHeight = 3.25,
	-- Weight: on top of the world's gravity, players are pulled down by this much more, and by FallWeight times
	-- that again (and the world's) once they are on the way down, so a jump is quick up and snaps back to the floor.
	-- The jump itself is made faster to match, so it still reaches JumpHeight.
	ExtraGravity = 0,
	FallWeight = 0.8,
	JumpBuffer = 0.15, -- a press this long before landing still jumps
	JumpCooldown = 0.05, -- after landing, before you can jump again; keep it below JumpBuffer to bunny hop
	AirAcceleration = 90, -- how sharply air strafing bends your path
	AirCap = 12, -- how fast any direction key can push you that way in the air (what turning the camera while holding it builds on)
	AirFollow = 0, -- 0 to 1: how much your momentum turns with the camera by itself, with or without a key held
	MaxAirSpeed = 27, -- bunny hop speed limit
	KnifeAirSpeed = 20, -- the same with the knife out, or nothing in hand: no faster than running with it (EmptyHandsSpeed)
	AirBrake = 20, -- studs/second lost each second in the air by who is over their limit, having just taken the knife out

	CarryBrake = 32, -- studs/second lost each second over that limit by who let go of a Grapple (GrappleController)

	-- Falling (FallService): a drop of up to FallSafe studs, from the highest point, does nothing; each stud beyond
	-- it takes FallDamage health (shields soak it up as they do any hit). A jump on the flat falls about 4.
	FallSafe = 16,
	FallDamage = 3.5,

	-- Flying (the "fly" command, FlyService)
	FlySpeed = 60,
	FlySlowSpeed = 20, -- holding the walk key
	FlyResponse = 10, -- higher = up to speed, and stopped, sooner

	-- Short slows
	HitSlow = 0.45, -- speed multiplier just after taking damage
	HitSlowTime = 0.35,

	-- Crouch
	CrouchDrop = 1.3, -- studs
	CrouchRate = 8, -- studs/second going down or up

	-- The upright cylinder characters collide with
	ColliderRadius = 1, -- studs

	-- Gun accuracy
	AccurateSpeed = 0.3, -- below this fraction of RunSpeed, moving costs no accuracy
	AimAccurateSpeed = 2, -- studs/second; aiming, moving any faster than this costs accuracy
	CrouchSpread = 0.5, -- spread multiplier while crouched

	JumpKeys = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA },
	WalkKeys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 },
	CrouchKeys = { Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB },
	AimKeys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 }, -- aiming slows you to the gun's AimWalkSpeed
}
