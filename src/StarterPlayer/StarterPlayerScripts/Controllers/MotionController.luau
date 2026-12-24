-- Moves everyone else's puppet (PuppetController) on this client, every frame, from what MotionService sends about
-- 30 times a second: between updates each carries on the way it was going, and what that got wrong is made up for
-- little by little. Their speed and where they look are set here too, for whatever reads them (animations,
-- footsteps, crouched legs, the pose).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))

local FootstepController = require(script.Parent.FootstepController)

local MAX_AHEAD = 0.12 -- seconds a bot carries on for when no update comes
local SETTLE = 0.07 -- seconds in which most of a wrong guess is made up for
local JUMP = 8 -- studs: further than this it was moved (spawned), and just appears there
local FORGET = 1 -- seconds without an update after which its body is left alone
local CLOCK_PULL = 2 -- how quickly our frame clock is drawn back to the real one, per second
local CREEP = 0.01 -- how fast, in seconds per second, we accept that the connection has become slower

type Motion = {
	character: Model,
	stamp: number, -- the server's clock
	position: Vector3,
	velocity: Vector3,
	yaw: number,
	turning: number, -- radians/second
	offBy: Vector3, -- how far what is shown is from the latest guess
	yawOffBy: number,
	heard: number, -- our clock, the frames' one
}

local MotionController = {}

local motions: { [number]: Motion } = {} -- by UserId
-- The time of the frame being drawn. It goes by the length of frames, as what is seen does: the real clock, read at
-- whatever moment we get to run in a frame, makes steady movement uneven.
local clock = os.clock()
local delay_: number? = nil -- our clock minus the server's, with the quickest trip lately in it

local function wrap(angle: number): number
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

-- Where the last update says it is by now.
local function guess(motion: Motion, now: number): (Vector3, number)
	local ahead = math.clamp(now - (delay_ or 0) - motion.stamp, 0, MAX_AHEAD)
	return motion.position + motion.velocity * ahead, motion.yaw + motion.turning * ahead
end

local function receive(stamp: number, list: { any })
	local now = os.clock()
	delay_ = if delay_ then math.min(delay_, now - stamp) else now - stamp
	now = clock
	local mine = Players.LocalPlayer.UserId
	for index = 1, #list, 5 do
		local id: number, position: Vector3, velocity: Vector3, yaw: number, pitch: number =
			list[index], list[index + 1], list[index + 2], list[index + 3], list[index + 4]
		local character = if id ~= mine then Bodies.of(id) else nil
		if not character then
			motions[id] = nil
			continue
		end
		local old: Motion? = motions[id]
		if old and old.character ~= character then
			old = nil -- a new life
		end
		if old and stamp <= old.stamp then
			continue -- overtaken on the way
		end
		if math.abs(((character:GetAttribute(CharacterPose.Attribute) or 0) :: number) - pitch) > 1e-3 then
			character:SetAttribute(CharacterPose.Attribute, pitch)
		end
		local motion: Motion = {
			character = character,
			stamp = stamp,
			position = position,
			velocity = velocity,
			yaw = yaw,
			turning = 0,
			offBy = Vector3.zero,
			yawOffBy = 0,
			heard = now,
		}
		if old and now - old.heard < FORGET then
			motion.turning = wrap(yaw - old.yaw) / math.max(stamp - old.stamp, 1 / 60)
			-- goes on from exactly where it is drawn
			local at, facing = guess(motion, now)
			local before, faced = guess(old, now)
			motion.offBy = before + old.offBy - at
			motion.yawOffBy = wrap(faced + old.yawOffBy - facing)
			if motion.offBy.Magnitude > JUMP then
				motion.offBy, motion.yawOffBy, motion.turning = Vector3.zero, 0, 0
			end
		end
		motions[id] = motion
	end
end

local function update(dt: number)
	if delay_ then
		delay_ += CREEP * dt
	end
	clock += dt
	local behind = os.clock() - clock
	clock = if math.abs(behind) > 0.25 then os.clock() else clock + behind * math.min(CLOCK_PULL * dt, 1)
	local now = clock
	local keep = math.exp(-dt / SETTLE)
	for id, motion in motions do
		local character = motion.character
		if now - motion.heard > FORGET or not character.Parent then
			motions[id] = nil
			continue
		end
		motion.offBy *= keep
		motion.yawOffBy *= keep
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			continue -- streamed out, or dead: DeathController's
		end
		local at, yaw = guess(motion, now)
		root.CFrame = CFrame.new(at + motion.offBy) * CFrame.Angles(0, yaw + motion.yawOffBy, 0)
		root.AssemblyLinearVelocity = motion.velocity
	end
end

-- The steps of those we aren't shown but can hear (MotionService): they are only sounds, where they are.
local UNSEEN_EVERY = 0.1 -- seconds between them
local unseen: { [number]: { walk: any, heard: number } } = {}
local function receiveSteps(list: { any })
	local now = os.clock()
	for index = 1, #list, 3 do
		local id: number, position: Vector3, velocity: Vector3 = list[index], list[index + 1], list[index + 2]
		if Bodies.of(id) then
			unseen[id] = nil -- shown now: its puppet steps for itself
			continue
		end
		local entry = unseen[id]
		if not entry or now - entry.heard > 1 then
			entry = { walk = { agent = AgentLooks.agentOf(id) }, heard = now }
			unseen[id] = entry
		end
		-- they come STEPS_EVERY updates apart (MotionService), however bunched up they arrive
		FootstepController:replay(entry.walk, position, velocity, math.abs(velocity.Y) > 1, UNSEEN_EVERY)
		entry.heard = now
	end
end

function MotionController.start(_self)
	local remote = ReplicatedStorage:WaitForChild("BotMotion") :: UnreliableRemoteEvent
	remote.OnClientEvent:Connect(receive)
	local steps = ReplicatedStorage:WaitForChild("UnseenSteps") :: UnreliableRemoteEvent
	steps.OnClientEvent:Connect(receiveSteps)
	-- before the cameras and everything else that looks at where they are
	RunService:BindToRenderStep("MotionController", Enum.RenderPriority.First.Value, update)
end

return MotionController
