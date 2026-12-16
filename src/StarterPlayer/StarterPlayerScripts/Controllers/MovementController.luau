-- Client side of movement. The rules live in Shared/MovementSimulation; under server authority this
-- is the prediction of what the server will do, otherwise the client moves itself.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Simulation = require(Shared:WaitForChild("MovementSimulation"))

local player = Players.LocalPlayer

local MovementController = {}

local function step(dt: number)
	Simulation.step(player, dt)
end

function MovementController.isCrouching(_self): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:GetAttribute("Crouching") == true
end

function MovementController.start(_self)
	CharacterCollider.start()
	if Simulation.isServerAuthoritative() then
		Simulation.bind(step)
	else
		-- just after Roblox's control script, so our Move wins
		RunService:BindToRenderStep("MovementController", Enum.RenderPriority.Input.Value + 1, step)
	end
end

return MovementController
