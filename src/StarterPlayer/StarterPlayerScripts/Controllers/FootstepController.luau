-- Plays footsteps from every character near us, to suit what it walks on, and its jumps and landings,
-- in place of Roblox's own sounds. Each client works them out from how the characters move, so nothing is sent.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Config = require(Shared:WaitForChild("FootstepConfig"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local Volume = require(Shared:WaitForChild("Volume"))

local FULL_SPEED = MovementConfig.RunSpeed * 2 / 3 -- what running gets to against friction; loudest from here on

local rng = Random.new()
local travelled: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- studs since the last step
-- Whether each character is off the ground, how fast it has fallen since, and how fast it went up last frame
type Air = { off: boolean, fall: number, rise: number }
local airs: { [Model]: Air } = setmetatable({}, { __mode = "k" }) :: any
local JUMP_SPEED = math.sqrt(2 * workspace.Gravity * MovementConfig.JumpHeight)
local DEFAULT_SOUNDS = { "Running", "Jumping", "Landing" } -- Roblox's own, on the root part
local warned: { [string]: boolean } = {}

local FootstepController = {}

-- How far apart the feet land in the walk and run animations.
local function stepLength(speed: number): number
	return 1.5 + 0.2 * speed
end

local function findSound(name: string, folderName: string?): Sound?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local folder = if folderName then sounds and sounds:FindFirstChild(folderName) else sounds
	local sound = folder and folder:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		return sound
	end
	if not warned[name] then
		warned[name] = true
		warn(`No sound called "{name}" in Assets.Sounds{if folderName then "." .. folderName else ""}`)
	end
	return nil
end

-- What the character stands on, or nil in the air.
local function floorMaterial(character: Model, humanoid: Humanoid, root: BasePart): Enum.Material?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.CollisionGroup = CharacterCollider.BulletGroup -- not other characters' colliders
	params.RespectCanCollide = true
	local legs = humanoid.HipHeight + root.Size.Y / 2
	local result = workspace:Raycast(root.Position, Vector3.new(0, -legs - 0.5, 0), params)
	return result and result.Material
end

local function playFrom(root: BasePart, source: Sound, volume: number)
	local sound = source:Clone()
	sound.SoundGroup = Volume.group()
	sound.Volume = source.Volume * volume
	sound.PlaybackSpeed = source.PlaybackSpeed * (1 + rng:NextNumber(-Config.Pitch, Config.Pitch))
	sound.RollOffMode = Enum.RollOffMode.InverseTapered -- natural up close, and really silent at the far end
	sound.RollOffMinDistance = SoundConfig.Footstep.Near
	sound.RollOffMaxDistance = SoundConfig.Footstep.Far
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 2)
end

local function playStep(root: BasePart, material: Enum.Material, speed: number)
	local source = findSound(Config.Surfaces[material] or Config.Default, "Footsteps")
	if source then
		playFrom(root, source, Config.Volume * math.clamp(speed / FULL_SPEED, 0.4, 1))
	end
end

-- Jumps and landings. They go by how the body moves, since only its own player knows when it jumps.
-- Returns true if it just landed.
local function updateAir(character: Model, humanoid: Humanoid, root: BasePart): boolean
	local air = airs[character]
	if not air then
		air = { off = false, fall = 0, rise = math.huge, peak = -math.huge }
		airs[character] = air
	end
	local rise = root.AssemblyLinearVelocity.Y
	local jumped = rise > JUMP_SPEED * 0.6 and air.rise <= JUMP_SPEED * 0.6
	local height = root.Position.Y
	air.rise = rise
	local landed = false
	local grounded = floorMaterial(character, humanoid, root) ~= nil
	if air.off and (grounded or jumped) then -- hopping on can be too quick to see it on the ground
		-- only after a real drop: hopping up a small step stays quiet
		landed = air.peak - height >= Config.LandHeight
		if landed then
			local source = findSound("Land")
			if source then
				playFrom(root, source, Config.LandVolume * math.clamp(air.fall / JUMP_SPEED, 0.5, Config.LandLoudest))
			end
		end
		air.off, air.fall, air.peak = false, 0, -math.huge
	end
	if not grounded then
		air.off = true
		air.fall = math.max(air.fall, -rise)
		air.peak = math.max(air.peak, height)
	end
	if jumped then
		local source = findSound("Jump")
		if source then
			playFrom(root, source, Config.JumpVolume)
		end
	end
	return landed
end

local function update(dt: number)
	local ear = workspace.CurrentCamera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not root or not humanoid then
			continue
		end
		-- Roblox's script starts and stops its sounds but leaves their volume alone
		for _, name in DEFAULT_SOUNDS do
			local default = root:FindFirstChild(name) :: any
			if default and default:IsA("Sound") and default.Volume > 0 then
				default.Volume = 0
			end
		end

		if humanoid.Health <= 0 or (root.Position - ear).Magnitude > SoundConfig.Footstep.Far then
			airs[character] = nil
		elseif updateAir(character, humanoid, root) then
			travelled[character] = 0 -- the landing stands in for a footstep
		end

		local velocity = root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local step = stepLength(speed)
		if speed < 1 or humanoid.Health <= 0 then
			travelled[character] = step / 2 -- so the first step comes soon after setting off
			continue
		end
		local far = (travelled[character] or 0) + speed * dt
		if far < step then
			travelled[character] = far
			continue
		end
		if speed <= Config.SilentSpeed or (root.Position - ear).Magnitude > SoundConfig.Footstep.Far then
			travelled[character] = 0
			continue
		end
		local material = floorMaterial(character, humanoid, root)
		if material then
			travelled[character] = 0
			playStep(root, material, speed)
		else
			travelled[character] = step -- in the air: the next step is the landing
		end
	end
end

function FootstepController.start(_self)
	RunService.PostSimulation:Connect(update)
end

return FootstepController
