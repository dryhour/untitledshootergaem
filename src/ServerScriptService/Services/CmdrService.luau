-- Cmdr ([ in game): commands for admins, to change FLAGS while the game runs. Admins are whoever is
-- testing in Studio, the game's creator (or the Admins and the Owner of the group, when a group owns it), and the
-- user ids in ADMINS. An admin can also give someone access in one server until they leave (giveadmin).
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ADMINS: { number } = {}
local ADMIN_RANK = 254 -- in the group that owns the game: its Admin role; the Owner is 255
local RANK_TRIES = 5 -- asking Roblox for a rank can fail

local GRANTED = "GrantedAdmin" -- on a player given access by giveadmin, not an admin of the game

local CmdrService = {}

-- Whether they were given access in this server (giveadmin), rather than being one of the game's admins.
function CmdrService.isGranted(player: Player?): boolean
	return player ~= nil and player:GetAttribute(GRANTED) == true
end

-- Lets them use commands until they leave this server: nothing is saved.
function CmdrService.grant(player: Player)
	player:SetAttribute(GRANTED, true)
	player:SetAttribute("Admin", true)
end

-- Takes back what grant gave.
function CmdrService.revoke(player: Player)
	if CmdrService.isGranted(player) then
		player:SetAttribute(GRANTED, nil)
		player:SetAttribute("Admin", nil)
	end
end

-- May take a moment: it can have to ask Roblox for their rank.
local function isAdmin(player: Player): boolean
	if RunService:IsStudio() or table.find(ADMINS, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	for try = 1, RANK_TRIES do
		local ok, found = pcall(function()
			return GroupService:GetRolesInGroupAsync(player.UserId, game.CreatorId)
		end)
		if ok then
			for _, role in found.Roles do
				if role.Rank >= ADMIN_RANK then
					return true
				end
			end
			return false
		end
		warn(`Cmdr: couldn't get {player.Name}'s group rank: {found}`)
		task.wait(try * 2)
	end
	return false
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
	-- the main menu place has its own commands
	Cmdr.Registry:RegisterCommandsIn(ServerScriptService:FindFirstChild("MenuCommands") or ServerScriptService:WaitForChild("CmdrCommands"))
	Cmdr.Registry:RegisterHook("BeforeRun", function(context)
		if not context.Executor or context.Executor:GetAttribute("Admin") ~= true then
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
