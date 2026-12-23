-- Server side of movement: hands each player their movement actions, sets up their jump and collider and,
-- under server authority, simulates everyone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterCollider = require(Shared.CharacterCollider)
local Config = require(Shared.MovementConfig)
local CurrentMap = require(Shared.CurrentMap)
local Simulation = require(Shared.MovementSimulation)

local MovementService = {}

local function addAction(context: InputContext, name: string, keys: { Enum.KeyCode })
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JumpHeight
	CharacterCollider.fit(character)
end

local function onPlayer(player: Player)
	-- inputs must sit under the Player for the server to receive them
	local context = Instance.new("InputContext")
	context.Name = Simulation.ContextName
	addAction(context, "Jump", Config.JumpKeys)
	addAction(context, "Walk", Config.WalkKeys)
	addAction(context, "Crouch", Config.CrouchKeys)
	addAction(context, "Aim", Config.AimKeys)
	context.Parent = player

	player.CharacterAdded:Connect(onCharacter)
	player.CharacterAppearanceLoaded:Connect(CharacterCollider.fit) -- avatars can change size as they load
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function MovementService.init(_self)
	CharacterCollider.registerGroups()
	CharacterCollider.fitMap(CurrentMap.get())
	CharacterCollider.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	if Simulation.isServerAuthoritative() then
		Simulation.bind(function(dt)
			for _, player in Players:GetPlayers() do
				Simulation.step(player, dt)
			end
		end)
	end
end

return MovementService
