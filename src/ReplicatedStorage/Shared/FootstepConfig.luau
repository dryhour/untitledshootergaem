-- Footstep sounds. The names are of sounds in ReplicatedStorage.Assets.Sounds.
local Material = Enum.Material
local Movement = require(script.Parent:WaitForChild("MovementConfig"))

-- Walking (the walk key) levels off where its push matches friction, as running does (see
-- MovementSimulation): about 10.7 studs/second, against running's 20.
local WALK_TOP_SPEED = Movement.WalkSpeed * math.min(Movement.Accelerate / Movement.Friction, 1)

return {
	-- How far they carry, and how much each one differs, is in SoundConfig.

	Volume = 1, -- multiplies each sound's own Volume
	SilentSpeed = WALK_TOP_SPEED + 1.5, -- studs/second; walking, crouching and anything slower make no sound. 0 for never silent

	-- Jumping and landing (LandSurfaces below), heard from as far as footsteps
	JumpVolume = 1,
	LandVolume = 1, -- for a jump on flat ground; longer falls are louder, up to LandLoudest times
	LandLoudest = 1.6,
	LandHeight = 2.2, -- studs fallen from the highest point; less than this lands silently (a jump on the flat falls 3)

	Jump = "PlayerSounds/Jump",
	LandDefault = "LandSounds/Land", -- for every material not listed here
	LandSurfaces = {
		[Material.Wood] = "LandSounds/Wood",
		[Material.WoodPlanks] = "LandSounds/Wood",
		[Material.Metal] = "LandSounds/Metal",
		[Material.DiamondPlate] = "LandSounds/Metal",
		[Material.CorrodedMetal] = "LandSounds/Metal",
		[Material.Sand] = "LandSounds/LandSand",
		[Material.Salt] = "LandSounds/LandSand",
		[Material.Grass] = "LandSounds/Soft",
		[Material.LeafyGrass] = "LandSounds/Soft",
		[Material.Ground] = "LandSounds/Soft",
		[Material.Mud] = "LandSounds/Soft",
		[Material.Snow] = "LandSounds/Soft",
		[Material.Fabric] = "LandSounds/Soft",
		[Material.Carpet] = "LandSounds/Soft",
	} :: { [Enum.Material]: string },

	-- On a map where it rains (its attribute Weather is "Storm": the Oilrig), whatever the floor is made of
	Wet = { Step = "Footsteps/Water", Land = "LandSounds/Water" },

	-- An agent's own, whatever it walks on (Agents: Steps). It lands like everyone else.
	Own = {
		Robot = { Step = "PlayerSounds/Foosteps/Robot/Walk", Jump = "PlayerSounds/Robot/Jump" },
	} :: { [string]: { Step: string, Jump: string } },

	Default = "Footsteps/Normal", -- for every material not listed here
	Surfaces = {
		[Material.Wood] = "Footsteps/Wood",
		[Material.WoodPlanks] = "Footsteps/Wood",

		[Material.Grass] = "Footsteps/Grass",
		[Material.LeafyGrass] = "Footsteps/Grass",
		[Material.Ground] = "Footsteps/Grass",
		[Material.Mud] = "Footsteps/Grass",

		[Material.Concrete] = "Footsteps/Stone",
		[Material.Brick] = "Footsteps/Stone",
		[Material.Cobblestone] = "Footsteps/Stone",
		[Material.Pavement] = "Footsteps/Stone",
		[Material.Asphalt] = "Footsteps/Stone",
		[Material.Rock] = "Footsteps/Stone",
		[Material.Slate] = "Footsteps/Stone",
		[Material.Granite] = "Footsteps/Stone",
		[Material.Marble] = "Footsteps/Stone",
		[Material.Basalt] = "Footsteps/Stone",
		[Material.Limestone] = "Footsteps/Stone",
		[Material.Sandstone] = "Footsteps/Stone",
		[Material.Pebble] = "Footsteps/Stone",
		[Material.CrackedLava] = "Footsteps/Stone",

		[Material.Sand] = "Footsteps/Sand",
		[Material.Salt] = "Footsteps/Sand",

		[Material.Fabric] = "PlayerSounds/Foosteps/CarpetFootstep",
		[Material.Carpet] = "PlayerSounds/Foosteps/CarpetFootstep",

		[Material.Snow] = "Footsteps/Snow",
		[Material.Glacier] = "Footsteps/Snow",
	} :: { [Enum.Material]: string },
}
