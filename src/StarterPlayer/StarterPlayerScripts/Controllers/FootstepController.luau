-- Plays footsteps from every character near us, to suit what it walks on, and its jumps and landings,
-- in place of Roblox's own sounds; landing on sand throws up some dust, and feet on a wet floor water. Each client works them out from how the characters move, so nothing is sent.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Config = require(Shared:WaitForChild("FootstepConfig"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local Ground = require(Shared:WaitForChild("Ground"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local MovementSimulation = require(Shared:WaitForChild("MovementSimulation"))
local Audio = require(Shared:WaitForChild("Audio"))
local Agents = require(Shared:WaitForChild("Agents"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))
local byInstance = require(Shared:WaitForChild("Utils"):WaitForChild("byInstance"))
local EffectsController = require(script.Parent:WaitForChild("EffectsController"))

local FULL_SPEED = MovementConfig.RunSpeed * 2 / 3 -- what running gets to against friction; loudest from here on

local travelled: { [Model]: number } = byInstance() -- studs since the last step
-- Whether each character is off the ground, how fast it has fallen since, and how fast it went up last frame
type Air = { off: boolean, fall: number, rise: number }
local airs: { [Model]: Air } = byInstance()
local JUMP_SPEED = MovementSimulation.jumpSpeed()
local player = Players.LocalPlayer
local DEFAULT_SOUNDS = { "Running", "Jumping", "Landing" } -- Roblox's own, on the root part

local FootstepController = {}

-- How far apart the feet land in the walk and run animations.
local function stepLength(speed: number): number
	return 1.5 + 0.2 * speed
end

-- What the character stands on, or nil in the air. `reach`: how far under its feet that can be.
local function floorUnder(character: Model, humanoid: Humanoid, root: BasePart, reach: number?): RaycastResult?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.CollisionGroup = CharacterCollider.BulletGroup -- not other characters' colliders
	params.RespectCanCollide = true
	local legs = humanoid.HipHeight + root.Size.Y / 2
	return workspace:Raycast(root.Position, Vector3.new(0, -legs - (reach or 0.5), 0), params)
end

local function playFrom(root: Instance, source: string, volume: number)
	Audio.play("Footstep", root, { Sound = source, Volume = volume })
end

-- The footsteps and jump that are `agent`'s alone, or nil.
local function ownOf(agent: string?): { Step: string, Jump: string }?
	local info = if agent then Agents.All[agent] else nil
	return if info and info.Steps then Config.Own[info.Steps] else nil
end

-- The agent of whoever's body this is, ours or a puppet, or nil.
local function agentOf(character: Model): string?
	local owner: Instance? = if character == player.Character then player else Bodies.ownerOf(character)
	local agent = owner and owner:GetAttribute("Agent")
	return if type(agent) == "string" then agent else nil
end

-- Whether it rains on this map, so that its floors are wet.
local function isWet(): boolean
	local map = CurrentMap.get()
	return map ~= nil and map:GetAttribute("Weather") == "Storm"
end

-- What a step on `material` sounds like, and landing on it (nil: there is no telling what it is).
local function stepOn(material: Enum.Material): string
	return if isWet() then Config.Wet.Step else Config.Surfaces[material] or Config.Default
end

local function landOn(material: Enum.Material?): string
	return if isWet() then Config.Wet.Land else material and Config.LandSurfaces[material] or Config.LandDefault
end

-- The splash of a foot on a wet floor: under whichever foot of `character` is down, or (nil) right where `floor` was hit.
local function splashOn(floor: RaycastResult?, character: Model?, hard: number, replay: boolean?)
	if not floor or not isWet() then
		return
	end
	local at, normal = floor.Position, floor.Normal
	local left = character and character:FindFirstChild("LeftFoot") :: BasePart?
	local right = character and character:FindFirstChild("RightFoot") :: BasePart?
	if left and right then
		local foot = if left.Position.Y < right.Position.Y then left.Position else right.Position
		at = foot - normal * (foot - at):Dot(normal)
	end
	EffectsController:splash(at, normal, hard, replay)
end

local function playStep(root: Instance, agent: string?, material: Enum.Material, speed: number)
	local own = ownOf(agent)
	playFrom(root, if own then own.Step else stepOn(material), Config.Volume * math.clamp(speed / FULL_SPEED, 0.4, 1))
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
	local floor = floorUnder(character, humanoid, root)
	local grounded = floor ~= nil
	if air.off and (grounded or jumped) then -- hopping on can be too quick to see it on the ground
		-- only after a real drop: hopping up a small step stays quiet
		landed = air.peak - height >= Config.LandHeight
		if landed then
			local under = floor or floorUnder(character, humanoid, root, 2)
			if under then
				EffectsController:landDust(under, air.fall / JUMP_SPEED)
			end
			splashOn(under, nil, math.clamp(1.3 * air.fall / JUMP_SPEED, 1, 2))
			local source = landOn(under and Ground.material(under))
			playFrom(root, source, Config.LandVolume * math.clamp(air.fall / JUMP_SPEED, 0.5, Config.LandLoudest))
		end
		air.off, air.fall, air.peak = false, 0, -math.huge
	end
	if not grounded then
		air.off = true
		air.fall = math.max(air.fall, -rise)
		air.peak = math.max(air.peak, height)
	end
	if jumped then
		local own = ownOf(agentOf(character))
		playFrom(root, if own then own.Jump else Config.Jump, Config.JumpVolume)
	end
	return landed
end

local function update(dt: number)
	local ear = workspace.CurrentCamera.CFrame.Position
	for _, character in Bots.allCharacters() do -- bots' steps too
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			continue
		end
		-- Roblox's script starts and stops its sounds but leaves their volume alone
		for _, name in DEFAULT_SOUNDS do
			local default = root:FindFirstChild(name) :: any
			if default and default:IsA("Sound") and default.Volume > 0 then
				default.Volume = 0
			end
		end

		if root:GetAttribute("Flying") then -- (FlyService) no steps, jumps or landings
			airs[character], travelled[character] = nil, 0
			continue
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
		local floor = floorUnder(character, humanoid, root)
		if floor then
			travelled[character] = 0
			playStep(root, agentOf(character), Ground.material(floor), speed)
			splashOn(floor, character, math.clamp(speed / FULL_SPEED, 0.4, 1))
		else
			travelled[character] = step -- in the air: the next step is the landing
		end
	end
end

-- Under someone in the kill cam.
local function floorAt(position: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.CollisionGroup = CharacterCollider.BulletGroup
	params.RespectCanCollide = true
	return workspace:Raycast(position, Vector3.new(0, -5, 0), params)
end

-- The steps, jumps and landings of someone in the kill cam, by how they moved when it was recorded. `walk` is theirs,
-- with nothing but their agent in it to begin with.
type Walk = { agent: string?, travelled: number?, off: boolean?, peak: number?, fall: number? }
function FootstepController.replay(_self, walk: Walk, position: Vector3, velocity: Vector3, off: boolean, dt: number)
	local far = (position - workspace.CurrentCamera.CFrame.Position).Magnitude > SoundConfig.Footstep.Far
	local function heard(play: (at: Attachment) -> ())
		if far then
			return
		end
		local at = Instance.new("Attachment")
		at.Position = position
		at.Parent = workspace.Terrain
		play(at)
		Debris:AddItem(at, 2)
	end
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if off then
		if not walk.off and velocity.Y > JUMP_SPEED * 0.3 then
			heard(function(at)
				local own = ownOf(walk.agent)
				playFrom(at, if own then own.Jump else Config.Jump, Config.JumpVolume)
			end)
		end
		walk.off = true
		walk.peak = math.max(walk.peak or -math.huge, position.Y)
		walk.fall = math.max(walk.fall or 0, -velocity.Y)
		return
	end
	if walk.off then
		if (walk.peak or position.Y) - position.Y >= Config.LandHeight then
			local volume = Config.LandVolume * math.clamp((walk.fall or 0) / JUMP_SPEED, 0.5, Config.LandLoudest)
			local floor = if far then nil else floorAt(position)
			local source = landOn(floor and Ground.material(floor))
			heard(function(at)
				playFrom(at, source, volume)
			end)
			walk.travelled = 0
			if floor then
				EffectsController:landDust(floor, (walk.fall or 0) / JUMP_SPEED, true)
				splashOn(floor, nil, math.clamp(1.3 * (walk.fall or 0) / JUMP_SPEED, 1, 2), true)
			end
		end
		walk.off, walk.peak, walk.fall = false, nil, nil
	end
	local step = stepLength(speed)
	if speed < 1 then
		walk.travelled = step / 2
		return
	end
	walk.travelled = (walk.travelled or 0) + speed * dt
	if walk.travelled >= step then
		walk.travelled = 0
		if speed > Config.SilentSpeed and not far then
			local floor = floorAt(position)
			if floor then
				heard(function(at)
					playStep(at, walk.agent, Ground.material(floor), speed)
				end)
				splashOn(floor, nil, math.clamp(speed / FULL_SPEED, 0.4, 1), true)
			end
		end
	end
end

function FootstepController.start(_self)
	RunService.PostSimulation:Connect(update)
end

return FootstepController
