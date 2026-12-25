-- Animates every player's and bot's body on this client, going by how it moves: nothing about animations is sent,
-- and the server plays none (PoseService takes away what Roblox adds for that). The arms on a gun, knife swings, the
-- tilt of the upper body and crouching come on top of this: see Shared/CharacterPose.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local Bots = require(Shared:WaitForChild("Bots"))
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Locomotion = require(Shared:WaitForChild("Locomotion"))
local MovementSimulation = require(Shared:WaitForChild("MovementSimulation"))
local Ragdoll = require(Shared:WaitForChild("Utils"):WaitForChild("Ragdoll"))
local byInstance = require(Shared:WaitForChild("Utils"):WaitForChild("byInstance"))

local FADE = 0.2
local SET_OFF, STOP = 1.5, 0.75 -- studs/second: starts stepping above the first, stands still below the second
local RISING = MovementSimulation.jumpSpeed() * 0.4 -- leaving the ground faster than this is a jump
local JUMP_TIME = 0.31 -- of the jump animation, before the falling one
local PRIORITY = Enum.AnimationPriority
-- Roblox's own R15 ones; the jump is ours if there is an Assets.Anims.Jump. Walking is Shared/Locomotion's.
local ANIMATIONS: { [string]: { id: string, priority: Enum.AnimationPriority, once: boolean? } } = {
	idle = { id = "rbxassetid://507766388", priority = PRIORITY.Idle },
	jump = { id = "rbxassetid://507765000", priority = PRIORITY.Movement, once = true },
	fall = { id = "rbxassetid://507767968", priority = PRIORITY.Movement },
	hold = { id = "rbxassetid://507768375", priority = PRIORITY.Action }, -- an arm out for anything that isn't a gun
}

type Body = {
	humanoid: Humanoid,
	animator: Animator,
	tracks: { [string]: AnimationTrack },
	steps: any,
	doing: string?, -- "idle", "walk", "jump" or "fall"
	airborne: boolean,
	jumpedAt: number,
	holding: boolean,
}
local bodies: { [Model]: Body } = byInstance()

local AnimationController = {}

local function jumpId(): string
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local anims = assets and assets:FindFirstChild("Anims")
	local jump = anims and anims:FindFirstChild("Jump")
	return if jump and jump:IsA("Animation") then jump.AnimationId else ANIMATIONS.jump.id
end

local function build(character: Model, humanoid: Humanoid): Body
	-- one made by the server would send what we play to everyone, and Roblox's script would play its own
	local animate = character:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, child in humanoid:GetChildren() do
		if child:IsA("Animator") then
			child:Destroy()
		end
	end
	local animator = Instance.new("Animator")
	animator.Parent = humanoid
	local tracks = {}
	for name, entry in ANIMATIONS do
		local animation = Instance.new("Animation")
		animation.AnimationId = if name == "jump" then jumpId() else entry.id
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if ok and track then
			track.Looped = not entry.once
			track.Priority = entry.priority
			tracks[name] = track
		end
	end
	return {
		humanoid = humanoid,
		animator = animator,
		tracks = tracks,
		steps = Locomotion.new(animator, humanoid, Bots.isBot(character)), -- bots walk, whatever their speed
		doing = nil,
		airborne = false,
		jumpedAt = -math.huge,
		holding = false,
	}
end

local function onGround(character: Model, humanoid: Humanoid, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.CollisionGroup = CharacterCollider.BulletGroup -- not other characters' colliders
	params.RespectCanCollide = true
	local legs = humanoid.HipHeight + root.Size.Y / 2
	-- a little wider than a line, or standing on an edge looks like falling
	return workspace:Spherecast(root.Position, 0.5, Vector3.new(0, -legs - 0.1, 0), params) ~= nil
end

local function play(body: Body, want: string)
	if body.doing == want then
		return
	end
	local old = body.doing and body.tracks[body.doing]
	if old then
		old:Stop(FADE)
	end
	local track = body.tracks[want]
	if track then
		track:Play(if want == "jump" then 0.1 else FADE)
	end
	body.doing = want
end

local function animate(character: Model, body: Body, root: BasePart, now: number)
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	-- (bots don't jump: what sends them up is a step)
	local grounded = onGround(character, body.humanoid, root) and (velocity.Y < RISING or Bots.isBot(character))
	if not grounded and not body.airborne and velocity.Y >= RISING and not Bots.isBot(character) then
		body.jumpedAt = now
	end
	body.airborne = not grounded

	local want = "idle"
	if not grounded then
		want = if now - body.jumpedAt < JUMP_TIME then "jump" else "fall"
	elseif speed > (if body.doing == "walk" then STOP else SET_OFF) then
		want = "walk"
	end
	play(body, want)
	if want == "walk" then
		body.steps:update(velocity, root.CFrame.LookVector)
	else
		body.steps:stop()
	end

	local tool = Held.look(character) -- a copy of what is in its hand (Shared/Held)
	local holding = tool ~= nil and tool:GetAttribute("GunType") == nil
	if holding ~= body.holding then
		body.holding = holding
		local hold = body.tracks.hold
		if hold then
			if holding then
				hold:Play(0.1)
			else
				hold:Stop(0.1)
			end
		end
	end
end

function AnimationController.start(_self)
	RunService.PreAnimation:Connect(function()
		local now = os.clock()
		local everyone = Bots.allCharacters()
		for _, enemy in CollectionService:GetTagged("TutorialEnemy") do -- the tutorial's defenders
			table.insert(everyone, enemy :: Model)
		end
		for _, character in everyone do
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not humanoid or not root or not character:IsDescendantOf(workspace) then
				continue
			end
			local body = bodies[character]
			if humanoid.Health <= 0 or Ragdoll.isRagdolled(character) then
				continue
			end
			if not body or body.humanoid ~= humanoid or body.animator.Parent ~= humanoid then -- new, or streamed in again
				body = build(character, humanoid)
				bodies[character] = body
			end
			animate(character, body, root, now)
		end
	end)
end

return AnimationController
