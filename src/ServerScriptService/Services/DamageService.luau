-- Takes health off (shields first) and tells a player who was hurt where it came from, so their screen
-- can point that way (DamageArcs).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage:WaitForChild("Shared").Shop)
local Networker = require(ReplicatedStorage.Packages.Networker)

local DamageService = {
	absorbed = nil :: ((Model, number) -> ())?, -- set by TowerAbilities: Flame Armor just took a hit
}

-- A shield (the character's Shield attribute) soaks up Shop.Absorb of each hit until it is used up.
function DamageService.damage(_self, humanoid: Humanoid, amount: number)
	local character = humanoid.Parent :: Model
	if character:FindFirstChildOfClass("ForceField") or character:GetAttribute("Phased") then
		return -- Phased: inside a Voltage Rift
	end
	-- Flame Armor takes the whole of one hit, however hard, and breaks
	if character:GetAttribute("FlameArmor") then
		character:SetAttribute("FlameArmor", nil)
		if DamageService.absorbed then
			task.spawn(DamageService.absorbed, character, amount)
		end
		return
	end
	local shield = (character:GetAttribute("Shield") or 0) :: number
	if shield > 0 then
		local soaked = math.min(shield, math.round(amount * Shop.Absorb))
		character:SetAttribute("Shield", shield - soaked)
		amount -= soaked
	end
	humanoid:TakeDamage(amount)
end

-- `from` is where the shot was fired or the blast went off; `bullet` if a bullet did it.
function DamageService.hurt(self, humanoid: Humanoid, from: Vector3, bullet: boolean?)
	local player = humanoid.Parent and Players:GetPlayerFromCharacter(humanoid.Parent :: Model)
	if player then
		self.networker:fire(player, "hurt", from, bullet == true)
	end
end

function DamageService.init(self)
	self.networker = Networker.server.new("DamageService", self, {})
end

return DamageService
