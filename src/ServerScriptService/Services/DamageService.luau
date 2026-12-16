-- Tells a player who was hurt where it came from, so their screen can point that way (DamageController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local DamageService = {}

-- `from` is where the shot was fired or the blast went off.
function DamageService.hurt(self, humanoid: Humanoid, from: Vector3)
	local player = humanoid.Parent and Players:GetPlayerFromCharacter(humanoid.Parent :: Model)
	if player then
		self.networker:fire(player, "hurt", from)
	end
end

function DamageService.init(self)
	self.networker = Networker.server.new("DamageService", self, {})
end

return DamageService
