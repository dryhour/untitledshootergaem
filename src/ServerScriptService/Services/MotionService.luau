-- Tells every client where each bot is, which way it faces and how fast it goes, many times a second. Roblox sends
-- the bodies too, but the server steers bots by turning them every frame, and bodies moved like that reach
-- clients in steps and with no speed. MotionController draws the bots from this instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Roster = require(script.Parent.Parent.Modules.Roster)

local INTERVAL = 1 / 30 -- seconds between updates
local PER_MESSAGE = 12 -- bots in one message: unreliable ones have to stay under 1000 bytes

local MotionService = {}

function MotionService.init(_self)
	local remote = Instance.new("UnreliableRemoteEvent") -- a lost update doesn't matter: the next one is on its way
	remote.Name = "BotMotion"
	remote.Parent = ReplicatedStorage

	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited < INTERVAL then
			return
		end
		waited %= INTERVAL
		if #Players:GetPlayers() == 0 then
			return
		end
		local now = os.clock()
		local list: { any } = {} -- for each bot: UserId, position, velocity, yaw
		for _, bot in Roster.bots() do
			local character = bot.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not root or not humanoid or humanoid.Health <= 0 or not root:IsDescendantOf(workspace) then
				continue
			end
			local look = root.CFrame.LookVector
			table.insert(list, bot.UserId)
			table.insert(list, root.Position)
			table.insert(list, root.AssemblyLinearVelocity)
			table.insert(list, math.atan2(-look.X, -look.Z))
			if #list >= PER_MESSAGE * 4 then
				remote:FireAllClients(now, list)
				list = {}
			end
		end
		if #list > 0 then
			remote:FireAllClients(now, list)
		end
	end)
end

return MotionService
