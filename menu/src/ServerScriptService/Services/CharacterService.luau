-- Nobody gets a character in the menu; MenuCamera (client) is all there is to see through. Each player's
-- avatar is built into ReplicatedStorage.MenuCharacters instead, with a gun in its hands, for MenuCharacter (client) to show.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local GunBuilder = require(ServerScriptService:WaitForChild("Modules"):WaitForChild("GunBuilder"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))

local GUN = "Klobb M4-A1 TACTICAL" -- in Assets.Models.Guns

local CharacterService = {}

local characters: Folder

-- Puts the gun in its right hand, the way bodies hold one in the game.
local function arm(model: Model)
	local gun = GunBuilder:build(GUN)
	if gun then
		GunBuilder:fitToHand(gun, model)
		Held.dress(model, gun)
		gun:Destroy()
	end
end

local function build(player: Player)
	local starter = StarterPlayer:FindFirstChild("StarterCharacter")
	local ok, model = pcall(function(): Model
		if starter then
			starter.Archivable = true
			return starter:Clone() :: Model
		end
		return Players:CreateHumanoidModelFromUserIdAsync(math.max(player.UserId, 1))
	end)
	if not ok then
		warn(`Couldn't build {player.Name}'s menu character: {model}`)
	elseif player.Parent then
		for _, object in model:GetDescendants() do
			if object:IsA("BaseScript") then
				object:Destroy()
			end
		end
		local armed, problem = pcall(arm, model)
		if not armed then
			warn(`{player.Name}'s menu character has no gun: {problem}`)
		end
		model.Name = tostring(player.UserId)
		model.Parent = characters
	end
end

local function arrive(player: Player)
	task.spawn(build, player)
	-- with no character, this is what says which part of the world to stream to them
	local spawnLocation = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawnLocation then
		player.ReplicationFocus = spawnLocation
	end
	if player.Character then -- spawned before we were running
		player.Character:Destroy()
		player.Character = nil
	end
end

function CharacterService.init(_self)
	Players.CharacterAutoLoads = false
	characters = Instance.new("Folder")
	characters.Name = "MenuCharacters"
	characters.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player)
		local model = characters:FindFirstChild(tostring(player.UserId))
		if model then
			model:Destroy()
		end
	end)
	Players.PlayerAdded:Connect(arrive)
	for _, player in Players:GetPlayers() do
		arrive(player)
	end
end

return CharacterService
