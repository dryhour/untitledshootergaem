-- The knife: builds it from Assets.Models.Knives, hands one to everyone on each life (LoadoutService) and decides
-- what a swing hits. It can't be dropped, and is as quick to run with as empty hands (MovementSimulation).
-- The player's side is KnifeController, the tuning Shared/KnifeConfig.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared.Bodies)
local Held = require(Shared.Held)
local Ballistics = require(Shared.Ballistics)
local Config = require(Shared.KnifeConfig)
local byInstance = require(Shared.Utils.byInstance)
local Networker = require(ReplicatedStorage.Packages.Networker)

local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local GunService = require(script.Parent.GunService)
local TeamService = require(script.Parent.TeamService)
local LoadoutService = require(script.Parent.LoadoutService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local MAX_ORIGIN_DISTANCE = 6 -- how far from the head a swing may say it started

local nextSwing: { [Player]: number } = byInstance()

local KnifeService = {}

local function build(): Tool?
	local source = ReplicatedStorage.Assets.Models.Knives:FindFirstChild(Config.Model)
	if not source then
		warn(`No knife called "{Config.Model}" in Assets.Models.Knives`)
		return nil
	end
	local model = source:Clone()
	model:ScaleTo(model:GetScale() * Config.Scale)
	-- held by the handle: the part furthest from the tip
	local parts: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
		end
	end
	table.sort(parts, function(a, b)
		return a.Position.X > b.Position.X
	end)
	local handle = parts[1]
	if not handle then
		warn(`The knife "{Config.Model}" has no parts`)
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = "Knife"
	tool.CanBeDropped = false
	tool.Grip = CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(30), 0, 0) -- upright in the fist, leaning forward
	for _, part in parts do
		part.Name = if part == handle then "Handle" else "Blade"
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		if part ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = handle, part
			weld.Parent = part
		end
		part.Parent = tool
	end
	model:Destroy()
	CollectionService:AddTag(tool, "Knife")
	return tool
end

-- Whoever a swing hits, or something of theirs that can be broken: straight ahead first, then to the sides.
local function strike(player: Player, character: Model, origin: Vector3, direction: Vector3): (RaycastResult?, Humanoid?)
	local aim = CFrame.lookAlong(origin, direction)
	local width = math.rad(Config.Width)
	for _, turn in { { 0, 0 }, { 0, 0.5 }, { 0, -0.5 }, { 0.5, 0 }, { -0.5, 0 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		local way = (aim * CFrame.Angles(turn[1] * width, turn[2] * width, 0)).LookVector
		local result = Ballistics.cast(origin, way, Config.Range, { character })
		if result then
			local humanoid = Ballistics.humanoidFromPart(result.Instance)
			if humanoid and humanoid.Health > 0 and not TeamService:areTeammates(player, Roster.fromCharacter(humanoid.Parent :: Model)) then
				return result, humanoid
			elseif not humanoid and turn[1] == 0 and turn[2] == 0 then
				AbilityService:shot(result.Instance, Config.Damage, player) -- drones and cameras
			end
		end
	end
	return nil, nil
end

-- Called by KnifeController.
function KnifeService.swing(self, player: Player, origin: any, direction: any)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or origin ~= origin then
		return
	end
	if not (math.abs(direction.Magnitude - 1) < 0.01) then -- (NaN fails this too)
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local tool = Held.get(player)
	if not character or not humanoid or humanoid.Health <= 0 or not head or not tool or not tool:HasTag("Knife") then
		return
	end
	if (origin - head.Position).Magnitude > MAX_ORIGIN_DISTANCE then
		return
	end
	local now = os.clock()
	if now < (nextSwing[player] or 0) - 0.1 then -- a little early is the network's doing
		return
	end
	nextSwing[player] = math.max(now, nextSwing[player] or 0) + Config.Interval
	BombService:stopUse(player) -- no defusing meanwhile
	self.networker:fireAllExcept(player, "swung", head.Position, player.UserId)
	if GunService.onFire then
		GunService.onFire(player, tool) -- for the kill cam
	end

	local result, victim = strike(player, character, origin, direction)
	if not result or not victim or not victim.Parent then
		return
	end
	local body = victim.Parent :: Model
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local flat = direction * Vector3.new(1, 0, 1)
	local behind = root ~= nil
		and flat.Magnitude > 0.05
		and flat.Unit:Dot((root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit) > math.cos(math.rad(Config.BackAngle))
	DamageService:damage(victim, if behind then Config.BackDamage else Config.Damage, player)
	DamageService:hurt(victim, origin)
	local killed = victim.Health <= 0
	if killed then
		DeathService:die(body, result.Instance, direction * Config.Knock, nil, { killer = player, weapon = "KNIFE" })
	end
	-- blood, and the hitmarker, as from a bullet
	GunService.networker:fireAll("wound", Bodies.partRef(result.Instance), result.Position, result.Normal)
	GunService.networker:fire(player, "hitConfirm", false, killed, result.Position)
	if GunService.onHit then
		GunService.onHit(player, false, killed)
	end
end

function KnifeService.init(self)
	self.networker = Networker.server.new("KnifeService", self, { self.swing })
	local made: Tool? = nil
	LoadoutService.knife = function(player: any)
		made = made or build()
		local backpack = player:FindFirstChildOfClass("Backpack")
		if made and backpack and not backpack:FindFirstChild("Knife") then
			made:Clone().Parent = backpack
		end
	end
end

return KnifeService
