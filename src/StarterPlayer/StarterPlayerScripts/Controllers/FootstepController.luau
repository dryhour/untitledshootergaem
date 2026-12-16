-- Plays footsteps from every character near us, to suit what it walks on, in place of Roblox's own
-- running sound. Each client works them out from how the characters move, so nothing is sent.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Config = require(Shared:WaitForChild("FootstepConfig"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local Volume = require(Shared:WaitForChild("Volume"))

local FULL_SPEED = MovementConfig.RunSpeed * 2 / 3 -- what running gets to against friction; loudest from here on

local rng = Random.new()
local travelled: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- studs since the last step
local warned: { [string]: boolean } = {}

local FootstepController = {}

-- How far apart the feet land in the walk and run animations.
local function stepLength(speed: number): number
	return 1.5 + 0.2 * speed
end

local function findSound(name: string): Sound?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local folder = sounds and sounds:FindFirstChild("Footsteps")
	local sound = folder and folder:FindFirstChild(name)
	if sound and sound:IsA("Sound") then
		return sound
	end
	if not warned[name] then
		warned[name] = true
		warn(`No sound called "{name}" in Assets.Sounds.Footsteps`)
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

local function playStep(root: BasePart, material: Enum.Material, speed: number)
	local source = findSound(Config.Surfaces[material] or Config.Default)
	if not source then
		return
	end
	local sound = source:Clone()
	sound.Name = "Footstep"
	sound.SoundGroup = Volume.group()
	sound.Volume = source.Volume * Config.Volume * math.clamp(speed / FULL_SPEED, 0.4, 1)
	sound.PlaybackSpeed = source.PlaybackSpeed * (1 + rng:NextNumber(-Config.Pitch, Config.Pitch))
	sound.RollOffMode = Enum.RollOffMode.InverseTapered -- natural up close, and really silent at the far end
	sound.RollOffMinDistance = Config.NearDistance
	sound.RollOffMaxDistance = Config.FarDistance
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 2)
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
		-- Roblox's running loop; its script starts and stops it but leaves the volume alone
		local default = root:FindFirstChild("Running") :: any
		if default and default.Volume > 0 then
			default.Volume = 0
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
		if speed <= Config.SilentSpeed or (root.Position - ear).Magnitude > Config.FarDistance then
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
