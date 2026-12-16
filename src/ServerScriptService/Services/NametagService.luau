-- Hides the name and health bar Roblox draws over every player's head.
local Players = game:GetService("Players")

local NametagService = {}

local function hide(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(hide)
	if player.Character then
		task.spawn(hide, player.Character)
	end
end

function NametagService.init(_self)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return NametagService
