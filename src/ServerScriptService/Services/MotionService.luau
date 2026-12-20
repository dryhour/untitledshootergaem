-- Tells each client where the bodies it is shown are (VisibilityService, PuppetService: players' and bots'), which
-- way they face and look and how fast they go, many times a second. Clients draw everyone else from this as puppets
-- (PuppetController, MotionController). A player's own body is theirs: they are not sent it.
--
-- Bodies a client isn't shown can still be heard: for those near enough to hear and moving loud enough (running,
-- jumping, landing), it is sent just where they are and how they move, a few times a second, for their steps
-- (MotionController, FootstepController.replay). Walking and crouching make no sound, so they send nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CharacterPose = require(Shared.CharacterPose)
local FootstepConfig = require(Shared.FootstepConfig)
local SoundConfig = require(Shared.SoundConfig)

local PuppetService = require(script.Parent.PuppetService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local INTERVAL = 1 / 30 -- seconds between updates
local STEPS_EVERY = 3 -- updates between the steps of those not shown
local PER_MESSAGE = 10 -- bodies in one message: unreliable ones have to stay under 1000 bytes
local HEARD = SoundConfig.Footstep.Far + 10 -- studs

type Motion = { id: number, position: Vector3, velocity: Vector3, yaw: number, pitch: number }

local MotionService = {}

local function motions(): { Motion }
	local list = {}
	for _, who in Roster.all() do
		local character = who.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 or not root:IsDescendantOf(workspace) then
			continue
		end
		local look = root.CFrame.LookVector
		table.insert(list, {
			id = who.UserId,
			position = root.Position,
			velocity = root.AssemblyLinearVelocity,
			yaw = math.atan2(-look.X, -look.Z),
			pitch = (character:GetAttribute(CharacterPose.Attribute) or 0) :: number,
		})
	end
	return list
end

local function loud(motion: Motion): boolean
	local velocity = motion.velocity
	return math.abs(velocity.Y) > 1 or Vector3.new(velocity.X, 0, velocity.Z).Magnitude > FootstepConfig.SilentSpeed
end

function MotionService.init(_self)
	local remote = Instance.new("UnreliableRemoteEvent") -- a lost update doesn't matter: the next one is on its way
	remote.Name = "BotMotion" -- (everyone's, now)
	remote.Parent = ReplicatedStorage
	local steps = Instance.new("UnreliableRemoteEvent")
	steps.Name = "UnseenSteps"
	steps.Parent = ReplicatedStorage

	local waited = 0
	local count = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited < INTERVAL then
			return
		end
		waited %= INTERVAL
		count += 1
		local players = Players:GetPlayers()
		if #players == 0 then
			return
		end
		local now = os.clock()
		local all = motions()
		local withSteps = count % STEPS_EVERY == 0
		for _, viewer in players do
			local list: { any } = {} -- for each body: UserId, position, velocity, yaw, pitch
			local heard: { any } = {} -- for each: UserId, position, velocity
			local ear = viewer.Character and viewer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			for _, motion in all do
				if motion.id == viewer.UserId then
					continue
				end
				if PuppetService:isShown(viewer, motion.id) then
					table.insert(list, motion.id)
					table.insert(list, motion.position)
					table.insert(list, motion.velocity)
					table.insert(list, motion.yaw)
					table.insert(list, motion.pitch)
					if #list >= PER_MESSAGE * 5 then
						remote:FireClient(viewer, now, list)
						list = {}
					end
				elseif withSteps and ear and loud(motion) and (motion.position - ear.Position).Magnitude < HEARD then
					table.insert(heard, motion.id)
					table.insert(heard, motion.position)
					table.insert(heard, motion.velocity)
				end
			end
			if #list > 0 then
				remote:FireClient(viewer, now, list)
			end
			if #heard > 0 then
				steps:FireClient(viewer, heard)
			end
		end
	end)
end

return MotionService
