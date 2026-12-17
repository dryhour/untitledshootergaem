-- Cmdr (F2 in game): commands for admins, to change FLAGS while the game runs. Admins are whoever is
-- testing in Studio, the game's creator, and the user ids in ADMINS (add yours if a group owns the game).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ADMINS: { number } = {}

local CmdrService = {}

local function isAdmin(player: Player): boolean
	if RunService:IsStudio() or table.find(ADMINS, player.UserId) then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

function CmdrService.init(_self)
	local packages = ReplicatedStorage:FindFirstChild("Packages")
	local module = packages and packages:FindFirstChild("Cmdr")
	if not module then
		warn("Cmdr isn't installed: run `wally install`")
		return
	end
	local Cmdr = require(module) :: any
	-- no built-in commands that change the game: only ours, and help
	Cmdr.Registry:RegisterDefaultCommands({ "Help" })
	Cmdr.Registry:RegisterCommandsIn(ServerScriptService:WaitForChild("CmdrCommands"))
	Cmdr.Registry:RegisterHook("BeforeRun", function(context)
		if not context.Executor or not isAdmin(context.Executor) then
			return "You can't use commands here."
		end
		return nil
	end)
	local function onPlayer(player: Player)
		if isAdmin(player) then
			player:SetAttribute("Admin", true)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return CmdrService
