-- Takes health off (shields first) and tells a player who was hurt where it came from, so their screen
-- can point that way (DamageArcs).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage:WaitForChild("Shared").Shop)
local Networker = require(ReplicatedStorage.Packages.Networker)
local byInstance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("byInstance"))

local DamageService = {
	onHurt = nil :: ((Model, Vector3) -> ())?, -- set by BotService: a body was hurt from there
	absorbed = nil :: ((Model, number) -> ())?, -- set by AgentAbilities: Flame Armor just took a hit
}

-- [body] = { [who] = how much they have hurt it this life, shield included }
local dealt: { [Model]: { [any]: number } } = byInstance()

-- A shield (the character's Shield attribute) soaks up Shop.Absorb of each hit until it is used up.
-- `by` is the player or bot who did it, for assists.
function DamageService.damage(_self, humanoid: Humanoid, amount: number, by: any?)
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
	local soaked = 0
	local shield = (character:GetAttribute("Shield") or 0) :: number
	if shield > 0 then
		soaked = math.min(shield, math.round(amount * Shop.Absorb))
		character:SetAttribute("Shield", shield - soaked)
		amount -= soaked
	end
	if by then
		local list = dealt[character] or {}
		dealt[character] = list
		list[by] = (list[by] or 0) + soaked + math.min(amount, math.max(humanoid.Health, 0)) -- no more than there was to take
	end
	humanoid:TakeDamage(amount)
end

-- Everyone who hurt this body by at least `least` this life.
function DamageService.hurtBy(_self, character: Model, least: number): { any }
	local found = {}
	local list: { [any]: number } = dealt[character] or {}
	for who, amount in list do
		if amount >= least then
			table.insert(found, who)
		end
	end
	return found
end

-- `from` is where the shot was fired or the blast went off; `bullet` if a bullet did it.
function DamageService.hurt(self, humanoid: Humanoid, from: Vector3, bullet: boolean?)
	local player = humanoid.Parent and Players:GetPlayerFromCharacter(humanoid.Parent :: Model)
	if self.onHurt and humanoid.Parent then
		self.onHurt(humanoid.Parent :: Model, from)
	end
	if player then
		self.networker:fire(player, "hurt", from, bullet == true)
	end
end

function DamageService.init(self)
	self.networker = Networker.server.new("DamageService", self, {})
end

return DamageService
