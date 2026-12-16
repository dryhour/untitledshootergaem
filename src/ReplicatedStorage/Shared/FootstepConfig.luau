-- Footstep sounds. The sounds themselves are in ReplicatedStorage.Assets.Sounds.Footsteps.
local Material = Enum.Material
local Movement = require(script.Parent:WaitForChild("MovementConfig"))

-- Walking (the walk key) levels off where its push matches friction, as running does (see
-- MovementSimulation): about 10.7 studs/second, against running's 20.
local WALK_TOP_SPEED = Movement.WalkSpeed * math.min(Movement.Accelerate / Movement.Friction, 1)

return {
	-- Full volume up to NearDistance from the listener, then fading to nothing at FarDistance (studs).
	NearDistance = 8,
	FarDistance = 70,

	Volume = 1, -- multiplies each sound's own Volume
	Pitch = 0.15, -- each step sounds up to this much higher or lower (0.15 = 15%)
	SilentSpeed = WALK_TOP_SPEED + 1.5, -- studs/second; walking, crouching and anything slower make no sound. 0 for never silent

	-- Jumping and landing (Jump and Land in Assets.Sounds), heard from as far as footsteps
	JumpVolume = 1,
	LandVolume = 1, -- for a jump on flat ground; longer falls are louder, up to LandLoudest times
	LandLoudest = 1.6,
	LandSpeed = 10, -- studs/second of falling; stepping off anything lower makes no landing sound

	Default = "Normal", -- for every material not listed here
	Surfaces = {
		[Material.Wood] = "Wood",
		[Material.WoodPlanks] = "Wood",

		[Material.Grass] = "Grass",
		[Material.LeafyGrass] = "Grass",
		[Material.Ground] = "Grass",
		[Material.Mud] = "Grass",

		[Material.Concrete] = "Stone",
		[Material.Brick] = "Stone",
		[Material.Cobblestone] = "Stone",
		[Material.Pavement] = "Stone",
		[Material.Asphalt] = "Stone",
		[Material.Rock] = "Stone",
		[Material.Slate] = "Stone",
		[Material.Granite] = "Stone",
		[Material.Marble] = "Stone",
		[Material.Basalt] = "Stone",
		[Material.Limestone] = "Stone",
		[Material.Sandstone] = "Stone",
		[Material.Pebble] = "Stone",
		[Material.CrackedLava] = "Stone",

		[Material.Sand] = "Sand",
		[Material.Salt] = "Sand",

		[Material.Snow] = "Snow",
		[Material.Glacier] = "Snow",
	} :: { [Enum.Material]: string },
}
