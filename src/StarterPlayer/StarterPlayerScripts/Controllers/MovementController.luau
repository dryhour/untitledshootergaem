-- Client side of movement. The rules live in Shared/MovementSimulation; under server authority this
-- is the prediction of what the server will do, otherwise the client moves itself.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterCollider = require(Shared:WaitForChild("CharacterCollider"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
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

-- The server makes our movement actions (MovementService), on the keys they come with; here they go on ours.
local ACTIONS = {
	Jump = { [Enum.KeyCode.Space] = "Jump" },
	Walk = { [Enum.KeyCode.LeftShift] = "Walk" },
	Crouch = { [Enum.KeyCode.LeftControl] = "Crouch", [Enum.KeyCode.C] = "Crouch2" },
	Aim = { [Enum.KeyCode.MouseRightButton] = "Aim" },
}
local function bindKeys()
	local context = player:WaitForChild(Simulation.ContextName)
	for name, keys in ACTIONS do
		local action = context:WaitForChild(name)
		for key, id in keys do
			local binding = action:WaitForChild(key.Name, 10)
			if binding then
				Keybinds.register(name, action :: InputAction)
				Keybinds.track(id, binding :: InputBinding)
			end
		end
	end
end

-- Roblox's own jump, which counts as ours too (its button on phones), is on Space as well.
local function bindRobloxJump()
	for _ = 1, 60 do
		local context = Simulation.characterContext(player)
		local jump = context and context:FindFirstChild("JumpAction")
		if jump then
			for _, item in jump:GetDescendants() do
				if item:IsA("InputBinding") and item.KeyCode == Enum.KeyCode.Space then
					Keybinds.track("Jump", item)
				end
			end
			return
		end
		task.wait(0.5)
	end
end

function MovementController.start(_self)
	CharacterCollider.start()
	task.spawn(bindKeys)
	task.spawn(bindRobloxJump)
	if Simulation.isServerAuthoritative() then
		Simulation.bind(step)
	else
		-- just after Roblox's control script, so our Move wins
		RunService:BindToRenderStep("MovementController", Enum.RenderPriority.Input.Value + 1, step)
	end
end

return MovementController
