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
local KnifeSwing = require(Shared.KnifeSwing)
local Skins = require(Shared.Skins)
local byInstance = require(Shared.Utils.byInstance)
local Networker = require(ReplicatedStorage.Packages.Networker)

local AbilityService = require(script.Parent.AbilityService)
local BombService = require(script.Parent.BombService)
local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local GunService = require(script.Parent.GunService)
local TeamService = require(script.Parent.TeamService)
local LoadoutService = require(script.Parent.LoadoutService)
local SkinService = require(script.Parent.SkinService)
local Roster = require(script.Parent.Parent.Modules.Roster)
local SkinLook = require(script.Parent.Parent.Modules.SkinLook)

local MAX_ORIGIN_DISTANCE = 6 -- how far from the head a swing may say it started

local nextSwing: { [Player]: number } = byInstance()
local forced: { [any]: string } = byInstance() -- skins given by the setknife command, until they leave

local KnifeService = {
	force = nil :: any, -- (who, skin name): gives them that knife until they leave (the setknife command)
}

-- A knife tool of that skin (KnifeConfig.Skins): its meshes ("Blade") welded to an unseen "Handle" in the middle of the
-- handle, which has the blade along -X with its edge down and its flat to the side, whichever way the model was made.
local function build(skin: any): Tool?
	local source = ReplicatedStorage.Assets.Models.Knives:FindFirstChild(skin.Model)
	if not source then
		warn(`No knife called "{skin.Model}" in Assets.Models.Knives`)
		return nil
	end
	local model = source:Clone()
	model:ScaleTo(model:GetScale() * Config.Scale * (skin.Size or 1))
	local parts: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
		end
	end
	if #parts == 0 then
		warn(`The knife "{skin.Model}" has no parts`)
		return nil
	end
	-- stood on its edge, as the first one is made
	local middle = model:GetBoundingBox().Position
	model:PivotTo(CFrame.new(middle) * CFrame.Angles(math.rad(skin.Turn or 0), 0, 0) * CFrame.new(-middle) * model:GetPivot())
	-- held by the part furthest from the tip
	table.sort(parts, function(a, b)
		return a.Position.X > b.Position.X
	end)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CFrame = CFrame.new(parts[1].Position)
	local tool = Instance.new("Tool")
	tool.Name = "Knife"
	tool.CanBeDropped = false
	tool.Grip = CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(30), 0, 0) -- upright in the fist, leaning forward (one Shared/BodyGrips has is held as that says)
	tool:SetAttribute(Config.SkinAttribute, skin.Name)
	table.insert(parts, handle)
	for _, part in parts do
		if part ~= handle then
			part:SetAttribute(Config.FoldAttribute, skin.Parts and skin.Parts[part.Name])
			part.Name = "Blade"
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = handle, part
			weld.Parent = part
		end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = tool
	end
	model:Destroy()
	CollectionService:AddTag(tool, "Knife")
	return tool
end

-- Which knife they carry, and the skin on it (Shared/Skins): the one they put on in the main menu, or the first
-- without; a bot's goes by who it is.
local function skinOf(who: any): (any, number?)
	local on = SkinService:knife(who)
	local knife = Config.Skins[1]
	if forced[who] then
		knife = Config.skin(forced[who])
	elseif not who:IsA("Player") then
		knife = Config.Skins[math.abs(tonumber(who:GetAttribute("UserId")) or 0) % #Config.Skins + 1]
	elseif on then
		local model = (Skins.All[on].Weapon :: Skins.Weapon).Model
		for _, each in Config.Skins do
			if each.Model == model then
				knife = each
			end
		end
	end
	local weapon = Skins.ByModel[knife.Model]
	local given = weapon and SkinService:forced(who, weapon)
	if given then
		return knife, given
	end
	return knife, if on and (Skins.All[on].Weapon :: Skins.Weapon).Model == knife.Model then on else nil
end

-- Where a swing is felt for, degrees up and to the left: every 7.5 across and a few rows, the nearest to the middle first.
local FEELS: { Vector2 } = {}
for side = -4, 4 do
	for row = -2, 2 do
		if math.abs(row) < 2 or math.abs(side) < 2 then
			table.insert(FEELS, Vector2.new(row / 2 * Config.Height, side / 4 * Config.Width))
		end
	end
end
table.sort(FEELS, function(a, b)
	return a.Magnitude < b.Magnitude
end)

-- Whoever a swing hits, or something of theirs that can be broken: straight ahead first, then to the sides.
local function strike(player: Player, character: Model, origin: Vector3, direction: Vector3): (RaycastResult?, Humanoid?)
	local aim = CFrame.lookAlong(origin, direction)
	for _, turn in FEELS do
		local way = (aim * CFrame.Angles(0, math.rad(turn.Y), 0) * CFrame.Angles(math.rad(turn.X), 0, 0)).LookVector
		local result = Ballistics.cast(origin, way, Config.Range, { character })
		if result then
			local humanoid = Ballistics.humanoidFromPart(result.Instance)
			if humanoid and humanoid.Health > 0 and not TeamService:areTeammates(player, Roster.fromCharacter(humanoid.Parent :: Model)) then
				return result, humanoid
			elseif not humanoid and turn == Vector2.zero then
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
	DamageService.attack(character)
	self.networker:fireAllExcept(player, "swung", head.Position, player.UserId, Config.skin(tool:GetAttribute(Config.SkinAttribute)).Style, direction)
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
	DamageService:damage(victim, if behind then Config.BackDamage else Config.Damage, player, {
		weapon = "KNIFE",
		source = if behind then "BACKSTAB" else "MELEE",
	})
	DamageService:hurt(victim, origin)
	local killed = victim.Health <= 0
	if killed then
		DeathService:die(body, result.Instance, direction * Config.Knock, nil, { killer = player, weapon = "KNIFE" })
	end
	-- blood, and the hitmarker, as from a bullet
	GunService.networker:fireAll("wound", Bodies.partRef(result.Instance), result.Position, result.Normal)
	GunService.networker:fire(player, "hitConfirm", false, killed, result.Position)
	-- and what a blade does besides (KnifeController)
	local style = Config.skin(tool:GetAttribute(Config.SkinAttribute)).Style
	self.networker:fireAll("struck", player.UserId, style, Bodies.partRef(result.Instance), result.Position, result.Normal, direction, killed or behind)
	if GunService.onHit then
		GunService.onHit(player, false, killed)
	end
end

function KnifeService.init(self)
	self.networker = Networker.server.new("KnifeService", self, { self.swing })
	local made: { [string]: Tool } = {} -- one of each, to be copied
	local function give(who: any)
		local backpack = who:FindFirstChildOfClass("Backpack")
		if not backpack then
			return
		end
		local skin, look = skinOf(who)
		local old = backpack:FindFirstChild("Knife")
		if old and old:GetAttribute(Config.SkinAttribute) == skin.Name and old:GetAttribute(SkinLook.Attribute) == look then
			return
		end
		local knife = made[skin.Name] or build(skin)
		if not knife then
			return
		end
		made[skin.Name] = knife
		local new = knife:Clone()
		if look then
			SkinLook.apply(new, look)
		end
		new.Parent = backpack
		if old then -- another was chosen: swapped, in hand if the old one was
			local inHand = Held.get(who) == old
			old:Destroy()
			if inHand then
				Held.equip(who, new)
			end
		end
	end
	-- just taken out: no swinging until it has been drawn
	Held.onChanged(function(who, tool)
		if tool and typeof(who) == "Instance" and who:IsA("Player") and tool:HasTag("Knife") then
			nextSwing[who] = math.max(nextSwing[who] or 0, os.clock() + KnifeSwing.DrawTime)
		end
	end)
	LoadoutService.knife = give
	table.insert(SkinService.changed, give)
	KnifeService.force = function(who: any, skin: string)
		forced[who] = skin
		give(who)
	end
end

return KnifeService
