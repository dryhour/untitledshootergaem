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

local LAND_EARLY, LAND_LATE = 0.12, 0.6 -- how far off its time a heavy attack may land, for the network

local nextSwing: { [Player]: number } = byInstance()
local heavies: { [Player]: { at: number, tool: Tool, style: string }? } = byInstance() -- a heavy attack that has yet to land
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

-- Whoever a swing hits, or something of theirs that can be broken: straight ahead first, then to the sides.
local function strike(player: Player, character: Model, origin: Vector3, direction: Vector3, damage: number): (RaycastResult?, Humanoid?)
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
				AbilityService:shot(result.Instance, damage, player) -- drones and cameras
			end
		end
	end
	return nil, nil
end

-- Who swings and with what, if they can from there.
local function swinging(player: Player, origin: any, direction: any): (Model?, BasePart?, Tool?)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or origin ~= origin then
		return nil
	end
	if not (math.abs(direction.Magnitude - 1) < 0.01) then -- (NaN fails this too)
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local tool = Held.get(player)
	if not character or not humanoid or humanoid.Health <= 0 or not head or not tool or not tool:HasTag("Knife") then
		return nil
	end
	if (origin - head.Position).Magnitude > MAX_ORIGIN_DISTANCE then
		return nil
	end
	return character, head, tool
end

-- The blade is there: hurts whoever it hits. `style`: how it is swung (KnifeSwing.Styles).
local function land(self, player: Player, character: Model, origin: Vector3, direction: Vector3, style: string, damage: number)
	local result, victim = strike(player, character, origin, direction, damage)
	if not result or not victim or not victim.Parent then
		return
	end
	local body = victim.Parent :: Model
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local flat = direction * Vector3.new(1, 0, 1)
	local behind = root ~= nil
		and flat.Magnitude > 0.05
		and flat.Unit:Dot((root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit) > math.cos(math.rad(Config.BackAngle))
	DamageService:damage(victim, if behind then Config.BackDamage else damage, player, {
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
	self.networker:fireAll("struck", player.UserId, style, Bodies.partRef(result.Instance), result.Position, result.Normal, direction, killed or behind)
	if GunService.onHit then
		GunService.onHit(player, false, killed)
	end
end

-- Called by KnifeController. `heavy`: it is the heavy attack, for a knife that has one: it lands later (land).
function KnifeService.swing(self, player: Player, origin: any, direction: any, heavy: any)
	local character, head, tool = swinging(player, origin, direction)
	if not character or not head or not tool then
		return
	end
	local now = os.clock()
	if now < (nextSwing[player] or 0) - 0.1 then -- a little early is the network's doing
		return
	end
	local skin = Config.skin(tool:GetAttribute(Config.SkinAttribute))
	local hard = heavy == true and skin.Heavy ~= nil
	local style = if hard then skin.Heavy else skin.Style
	nextSwing[player] = math.max(now, nextSwing[player] or 0) + (if hard then Config.HeavyInterval else Config.Interval)
	BombService:stopUse(player) -- no defusing meanwhile
	DamageService.attack(character)
	self.networker:fireAllExcept(player, "swung", head.Position, player.UserId, style, direction)
	if GunService.onFire then
		GunService.onFire(player, tool, hard) -- for the kill cam
	end
	heavies[player] = if hard then { at = now, tool = tool, style = style } else nil
	if not hard then
		land(self, player, character, origin, direction, style, Config.Damage)
	end
end

-- Called by KnifeController: the heavy attack they began gets there now, and this is where they look.
function KnifeService.land(self, player: Player, origin: any, direction: any)
	local heavy = heavies[player]
	heavies[player] = nil
	if not heavy then
		return
	end
	local off = os.clock() - heavy.at - (KnifeSwing.style(heavy.style).Lands or 0)
	local character, _, tool = swinging(player, origin, direction)
	if off < -LAND_EARLY or off > LAND_LATE or not character or tool ~= heavy.tool then
		return
	end
	land(self, player, character, origin, direction, heavy.style, Config.HeavyDamage)
end

function KnifeService.init(self)
	self.networker = Networker.server.new("KnifeService", self, { self.swing, self.land })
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
