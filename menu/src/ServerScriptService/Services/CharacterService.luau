-- Nobody gets a character in the menu; MenuCamera (client) is all there is to see through. Each player's
-- avatar is built into ReplicatedStorage.MenuCharacters instead, for MenuCharacter (client) to show.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterService = {}

local characters: Folder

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
