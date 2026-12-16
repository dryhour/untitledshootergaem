-- Hands out guns. Nothing sits in StarterPack: players get Modules/Loadout when they spawn, and any
-- server script can call LoadoutService:give(player, "Uzi") or LoadoutService:take(player, "Uzi").
local Players = game:GetService("Players")

local Modules = script.Parent.Parent:WaitForChild("Modules")
local GunBuilder = require(Modules.GunBuilder)
local Loadout = require(Modules.Loadout)

local LoadoutService = {}

local built: { [string]: Tool } = {} -- finished guns, ready to copy

local function find(place: Instance?, gunType: string): Tool?
	if place then
		for _, tool in place:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("GunType") == gunType then
				return tool
			end
		end
	end
	return nil
end

local function owned(player: Player, gunType: string): Tool?
	return find(player:FindFirstChildOfClass("Backpack"), gunType) or find(player.Character, gunType)
end

-- Puts a gun in the player's backpack and returns it. They never get the same gun twice.
function LoadoutService.give(_self, player: Player, gunType: string): Tool?
	local existing = owned(player, gunType)
	if existing then
		return existing
	end
	local source = built[gunType] or GunBuilder:build(gunType)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not source or not backpack then
		return nil
	end
	built[gunType] = source
	local tool = source:Clone()
	tool.Parent = backpack
	return tool
end

function LoadoutService.take(_self, player: Player, gunType: string)
	local tool = owned(player, gunType)
	if tool then
		tool:Destroy()
	end
end

function LoadoutService.init(self)
	local function onSpawn(player: Player)
		player:WaitForChild("Backpack")
		for _, gunType in Loadout do
			self:give(player, gunType)
		end
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			onSpawn(player)
		end)
		if player.Character then
			task.spawn(onSpawn, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return LoadoutService
