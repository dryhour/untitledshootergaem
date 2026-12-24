-- Takes health off (shields first) and tells a player who was hurt where it came from, so their screen
-- can point that way (DamageArcs). It also keeps count of who has hurt whom, for assists and the combat report
-- (CombatReportService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage:WaitForChild("Shared").Shop)
local Networker = require(ReplicatedStorage.Packages.Networker)
local Roster = require(script.Parent.Parent.Modules.Roster)
local byInstance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("byInstance"))

local DamageService = {
	onHurt = nil :: ((Model, Vector3) -> ())?, -- set by BotService: a body was hurt from there
	ceasefire = false, -- nobody can be hurt (DeathmatchService, once someone has won)
	absorbed = nil :: ((Model, number) -> ())?, -- set by AgentAbilities: Flame Armor just took a hit
	attacked = nil :: ((Model) -> ())?, -- set by DeathmatchService: this body fired, threw or stabbed
	watching = nil :: ((Model) -> ())?, -- set by TutorialService: the same
}

-- What did it: the weapon's name, which gun it is (for its picture), the kind of damage, and for bullets how many hit where.
export type How = { weapon: string, source: string, gun: string?, head: number?, body: number?, legs: number? }
-- What one has done to another, shield included.
export type Tally = { damage: number, head: number, body: number, legs: number }
type Tallies = { [Model]: { [any]: Tally } }

local received: Tallies = byInstance() -- [body] = { [who hurt it] = ... }
local given: Tallies = byInstance() -- [body] = { [who it hurt, or a dummy itself] = ... }
local last: { [Model]: { by: any, amount: number, how: How? } } = byInstance() -- what hurt it last

local function add(tallies: Tallies, body: Model, who: any, amount: number, how: How?)
	local list = tallies[body] or {}
	tallies[body] = list
	local tally = list[who] or { damage = 0, head = 0, body = 0, legs = 0 }
	list[who] = tally
	tally.damage += amount
	if how then
		tally.head += how.head or 0
		tally.body += how.body or 0
		tally.legs += how.legs or 0
	end
end

-- This body fired, threw or stabbed.
function DamageService.attack(character: Model)
	if DamageService.attacked then
		DamageService.attacked(character)
	end
	if DamageService.watching then
		DamageService.watching(character)
	end
end

-- Counts damage. `damage` calls it; only for what kills some other way (the bomb) is it called from outside.
function DamageService.note(_self, character: Model, amount: number, by: any?, how: How?)
	last[character] = { by = by, amount = amount, how = how }
	if not by then
		return
	end
	add(received, character, by, amount, how)
	if by.Character then
		add(given, by.Character, Roster.fromCharacter(character) or character, amount, how)
	end
end

-- For the combat report: what this body took this life and from whom, what it did to others, and what hurt it last.
function DamageService.tallies(_self, character: Model): ({ [any]: Tally }, { [any]: Tally }, any)
	return received[character] or {}, given[character] or {}, last[character]
end

-- A shield (the character's Shield attribute) soaks up Shop.Absorb of each hit until it is used up.
-- `by` is the player or bot who did it, `how` what with (see note).
function DamageService.damage(self, humanoid: Humanoid, amount: number, by: any?, how: How?)
	local character = humanoid.Parent :: Model
	if DamageService.ceasefire then
		return
	end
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
	self:note(character, soaked + math.min(amount, math.max(humanoid.Health, 0)), by, how) -- no more than there was to take
	humanoid:TakeDamage(amount)
end

-- Everyone who hurt this body by at least `least` this life.
function DamageService.hurtBy(_self, character: Model, least: number): { any }
	local found = {}
	for who, tally in received[character] or {} do
		if tally.damage >= least then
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
