-- Grenades: hands them out, throws them, hurts people and decides what cover is blown out.
-- Smoke grenades too: those fly the same way, but have no fuse in the hand and only leave a cloud.
-- Everyone sees and feels the blast through GrenadeController.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared.Held)
local Config = require(Shared.GrenadeConfig)
local CharacterCollider = require(Shared.CharacterCollider)
local Ballistics = require(Shared.Ballistics)
local AbilityConfig = require(Shared.AbilityConfig)
local CoverBreak = require(Shared.CoverBreak)
local CurrentMap = require(Shared.CurrentMap)
local GrenadeFlight = require(Shared.GrenadeFlight)
local Networker = require(ReplicatedStorage.Packages.Networker)

local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)
local ServerCover = require(script.Parent.Parent.Modules.ServerCover)

local COVER_WALLS = { "Floor", "Walls", "Cover", "Ramps" } -- folders of Workspace.Map that stop a blast
local PREPARE_TIME = 1 -- clients start cutting cover this long before the bang

local rng = Random.new()
local flights: { [number]: GrenadeFlight.State } = {} -- grenades in the air or on the ground
-- A grenade with its pin out.
type Live = {
	id: number,
	player: Player,
	tool: Tool,
	root: BasePart, -- the holder's
	conns: { RBXScriptConnection }, -- while it is in hand
	flight: GrenadeFlight.State?, -- once it has left the hand
	exploded: boolean,
	smoke: boolean,
	flash: boolean, -- a flashbang: blinds instead of hurting
	burst: number?, -- os.clock() when cover breaks, once clients are cutting it
	expected: Vector3?, -- and where they expect that to be
}
local cooking: { [Player]: Live } = {} -- still in hand
local thrown = 0
local lockedUntil = 0 -- workspace:GetServerTimeNow() when throwables may be used
local blasts: { { id: number, position: Vector3, radius: number?, spared: { Vector3 }? } } = {} -- that broke cover, for whoever joins later

local smokes: { [number]: { position: Vector3, ends: number, owner: Player } } = {} -- clouds still up

local armor: { [BasePart]: number } = {} -- what reinforced cover can still take (PassiveService)

local GrenadeService = { onReset = nil :: (() -> ())?, onBang = nil :: ((Vector3, Player) -> ())?, flashed = nil :: ((Vector3, Player) -> ())?, blasted = nil :: ((Vector3) -> ())? } -- flashed: set by AbilityService, which knows who is blinded; blasted: by CoffinWall, which a blast breaks

local function build(smoke: boolean, flash: boolean?): Tool
	local tool = Instance.new("Tool")
	tool.Name = if smoke then "Smoke" elseif flash then "Flashbang" else "Grenade"
	tool.CanBeDropped = false

	local parts = GrenadeFlight.parts(smoke, flash)
	for index, part in parts do
		if index > 1 then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = parts[1], part
			w.Parent = part
		end
		part.Parent = tool
	end

	CollectionService:AddTag(tool, if smoke then "SmokeGrenade" else "Grenade") -- a flashbang is held and cooked like a grenade
	if flash then
		tool:SetAttribute("Kind", "Flash")
	end
	return tool
end

function GrenadeService.give(_self, player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _ = 1, Config.PerLife do
			build(false).Parent = backpack
		end
		for _ = 1, Config.SmokesPerLife do
			build(true).Parent = backpack
		end
	end
end

-- One more grenade, or smoke grenade with `smoke`, such as one bought in the shop (MatchService).
function GrenadeService.giveOne(_self, player: Player, smoke: boolean, flash: boolean?)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		build(smoke, flash).Parent = backpack
	end
end

local function mapFolders(names: { string }): { Instance }
	local map = CurrentMap.get()
	local found = {}
	for _, name in names do
		local folder = map and map:FindFirstChild(name)
		if folder then
			table.insert(found, folder)
		end
	end
	return found
end

-- Which arms and legs a killing blast takes off: whole ones or from the elbow or knee down.
function GrenadeService.blownLimbs(_self): { string }
	local limbs = { "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
	local names = {}
	for _ = 1, rng:NextInteger(Config.MinLimbsLost, Config.MaxLimbsLost) do
		local limb = table.remove(limbs, rng:NextInteger(1, #limbs))
		if limb then
			local side, kind = limb:match("^(%u%l+)(%u%l+)$")
			local half = if rng:NextNumber() < 0.5 then "Upper" else "Lower"
			table.insert(names, `{side}{half}{kind}`)
		end
	end
	return names
end

-- Whether any wall or cover is between the blast and the body.
local function exposed(blast: Vector3, character: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = mapFolders(COVER_WALLS)
	params.CollisionGroup = CharacterCollider.BulletGroup
	for _, name in { "Head", "HumanoidRootPart" } do
		local target = character:FindFirstChild(name) :: BasePart?
		if target and not CoverBreak.raycast(blast, target.Position - blast, params) then
			return true
		end
	end
	return false
end

-- `scale` for something weaker than a grenade, `weapon` for what the kill feed calls it.
-- `reach`: for a smaller blast (the drone's), how far it hurts instead of DamageRadius; the full-damage middle
-- shrinks with it.
function GrenadeService.damage(_self, position: Vector3, thrower: Player, scale: number?, weapon: string?, reach: number?)
	if GrenadeService.blasted then
		GrenadeService.blasted(position)
	end
	local outer = reach or Config.DamageRadius
	local inner = if reach then reach * Config.FullRadius / Config.DamageRadius else Config.FullRadius
	local characters = {}
	for _, player in Roster.all() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	for _, dummy in CollectionService:GetTagged("Dummy") do
		table.insert(characters, dummy)
	end

	local blast = position + Vector3.new(0, 0.5, 0)
	for _, character in characters do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 or character:FindFirstChildOfClass("ForceField") then
			continue
		end
		if TeamService:areTeammates(thrower, Roster.fromCharacter(character)) then
			continue
		end
		local distance = (root.Position - position).Magnitude
		if distance >= outer or not exposed(blast, character) then
			continue
		end
		local share = math.clamp((outer - distance) / (outer - inner), 0, 1)
		DamageService:damage(humanoid, math.round(Config.Damage * share * (scale or 1)), thrower, {
			weapon = weapon or "GRENADE",
			source = "EXPLOSION",
		})
		DamageService:hurt(humanoid, position)
		local killed = humanoid.Health <= 0
		if killed then
			local away = (root.Position - position) * Vector3.new(1, 0, 1)
			away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zero
			DeathService:die(character, root, (away + Vector3.yAxis).Unit * Config.Knock, {
				limbs = GrenadeService:blownLimbs(),
				from = position,
				speed = Config.LimbSpeed,
			}, { killer = thrower, weapon = weapon or "GRENADE" })
		end
	end
end

local function coverNear(position: Vector3, radius: number?): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = mapFolders({ "Cover" })
	return workspace:GetPartBoundsInRadius(position, radius or Config.BreakRadius, params)
end

-- `broken`: shot or blown off, rather than taken away for a new round (ReinforceController).
local function disarm(block: BasePart, broken: boolean?)
	armor[block] = nil
	block:SetAttribute("ArmorBroken", broken)
	block:RemoveTag(Ballistics.Armored)
end

-- Armors a block of cover, until it has been shot enough or something blows up beside it.
function GrenadeService.reinforce(_self, block: BasePart)
	armor[block] = AbilityConfig.Reinforce.Health
	block:AddTag(Ballistics.Armored)
end

-- Has a blast go through these blocks, here and for everyone. Reinforced ones only lose their armor (or with `keepArmor`
-- not even that); clients work out what a blast reaches for themselves, so they are told where those are.
local function blowOut(self, blocks: { BasePart }, id: number, position: Vector3, thrower: Player, radius: number?, keepArmor: boolean?)
	local open: { BasePart } = {}
	local spared: { Vector3 }? = nil
	for _, block in blocks do
		if armor[block] then
			local list: { Vector3 } = spared or {}
			table.insert(list, block.Position)
			spared = list
			if not keepArmor then
				disarm(block, true)
			end
		else
			table.insert(open, block)
		end
	end
	if #open == 0 then
		return
	end
	for _, block in open do
		CoverBreak.open(block, position, radius)
	end
	ServerCover.blast(open, id, position, radius)
	table.insert(blasts, { id = id, position = position, radius = radius, spared = spared })
	self.networker:fireAll("breakCover", id, position, thrower, radius, spared)
end

-- Where a grenade is: in the air, or with whoever is still holding it. Not the hand, which can be
-- through a wall.
local function positionOf(grenade: Live): Vector3
	return if grenade.flight then grenade.flight.position else grenade.root.Position
end

-- It is no longer in anyone's hand.
local function leaveHand(grenade: Live)
	for _, conn in grenade.conns do
		conn:Disconnect()
	end
	table.clear(grenade.conns)
	if cooking[grenade.player] == grenade then
		cooking[grenade.player] = nil
	end
	local tool = grenade.tool
	task.defer(function() -- it may be in the middle of being put away
		tool:Destroy()
	end)
end

-- Where a grenade will be `seconds` from now.
local function predict(grenade: Live, seconds: number): Vector3
	local flight = grenade.flight
	if not flight then
		return grenade.root.Position
	end
	local ahead = table.clone(flight)
	local params = GrenadeFlight.params()
	for _ = 1, math.round(seconds / GrenadeFlight.STEP) do
		GrenadeFlight.step(ahead, params)
	end
	return ahead.position
end

-- Has the clients start cutting the cover where this will go off, as that takes a moment.
function GrenadeService.prepare(self, grenade: Live)
	local expected = predict(grenade, math.max((grenade.burst or 0) - os.clock(), 0))
	grenade.expected = expected
	if #coverNear(expected) > 0 then
		self.networker:fireAll("prepareBreak", grenade.id, expected)
	end
end

function GrenadeService.launch(self, grenade: Live, flight: GrenadeFlight.State)
	local body = grenade.root.Parent :: Model?
	if body then
		DamageService.attack(body)
	end
	if grenade.exploded or grenade.flight then
		return
	end
	leaveHand(grenade)
	grenade.flight = flight
	flights[grenade.id] = flight
	-- each client flies its own copy from the same start
	self.networker:fireAll("flying", grenade.id, flight.position, flight.velocity, grenade.smoke, grenade.player, grenade.flash)
	if grenade.burst then -- thrown at the last moment: not where it was expected after all
		self:prepare(grenade)
	end
end

-- Sets off a grenade, thrown or still held. The cover bursts a moment before the flash and bang. Each
-- client breaks it for itself (CoverController); here the holes are noted down, and cut for moving about (ServerCover).
function GrenadeService.detonate(self, grenade: Live, bang: number)
	if grenade.flash then
		task.wait(math.max(bang - os.clock(), 0))
		local at = positionOf(grenade)
		grenade.exploded = true
		if not grenade.flight then
			leaveHand(grenade)
		end
		flights[grenade.id] = nil
		self.networker:fireAll("gone", grenade.id)
		if GrenadeService.onBang then
			GrenadeService.onBang(at, grenade.player)
		end
		if GrenadeService.flashed then
			GrenadeService.flashed(at, grenade.player)
		end
		return
	end
	local burst = bang - Config.BreakLead
	grenade.burst = burst
	self:prepare(grenade)
	task.wait(math.max(burst - os.clock(), 0))

	local position = positionOf(grenade)
	grenade.exploded = true
	if not grenade.flight then
		leaveHand(grenade)
	end
	self:damage(position, grenade.player) -- first, while the cover is still there to hide behind

	local expected = grenade.expected or position
	local center = if (position - expected).Magnitude < 2 then expected else position
	blowOut(self, coverNear(center), grenade.id, center, grenade.player)

	task.wait(math.max(bang - os.clock(), 0))
	flights[grenade.id] = nil
	self:blowAwaySmokes(position)
	self.networker:fireAll("exploded", grenade.id, position, grenade.player)
	if GrenadeService.onBang then
		GrenadeService.onBang(position, grenade.player)
	end
end

-- A blast right now, for abilities: hurts, blows out cover, and everyone sees it. `reach` and `radius` are for a smaller
-- one: how far it hurts, and how much cover it blows out.
function GrenadeService.explodeAt(self, position: Vector3, thrower: Player, scale: number, weapon: string, reach: number?, radius: number?)
	thrown += 1
	local id = thrown
	self:damage(position, thrower, scale, weapon, reach)
	blowOut(self, coverNear(position, radius), id, position, thrower, radius)
	self:blowAwaySmokes(position)
	self.networker:fireAll("exploded", id, position, thrower)
	if GrenadeService.onBang then
		GrenadeService.onBang(position, thrower)
	end
end

-- Blows out the cover around `position` with no blast of its own, for abilities (Fire Crackers): everyone sees
-- the hole, like a grenade's.
function GrenadeService.breakAt(self, position: Vector3, thrower: Player, radius: number?, keepArmor: boolean?)
	local blocks = coverNear(position, radius)
	if #blocks == 0 then
		return
	end
	thrown += 1
	blowOut(self, blocks, thrown, position, thrower, radius, keepArmor)
end

-- What a bullet hitting cover sounds like, by its material (Assets.Sounds.GunSounds.GunHits): as walls and floors do
-- (EffectsController's HIT_SOUNDS). Anything else is HitConcrete.
local COVER_SOUNDS: { [Enum.Material]: string } = {
	[Enum.Material.Glass] = "HitGlass",
	[Enum.Material.Wood] = "HitWood",
	[Enum.Material.WoodPlanks] = "HitWood",
	[Enum.Material.Metal] = "HitMetal",
	[Enum.Material.DiamondPlate] = "HitMetal",
	[Enum.Material.CorrodedMetal] = "HitMetal",
	[Enum.Material.Foil] = "HitMetal",
	[Enum.Material.Sand] = "HitSand",
	[Enum.Material.Fabric] = "HitSand",
	[Enum.Material.Rubber] = "HitSand",
	[Enum.Material.Cardboard] = "HitSand",
}

-- A bullet hit `part` at `position`. Cover that isn't wood or glass wears down and bursts like a grenade's
-- blast once enough has hit it; anything else is untouched.
local coverHealth: { [BasePart]: number } = {}
function GrenadeService.shootCover(self, part: Instance, position: Vector3, damage: number, shooter: Player)
	if not part:IsA("BasePart") then
		return
	end
	local covers = mapFolders({ "Cover" })
	local isCover = false
	for _, folder in covers do
		if part:IsDescendantOf(folder) then
			isCover = true
			break
		end
	end
	if not isCover then
		return
	end
	-- every shot at cover is heard, whatever it is made of
	local armored = armor[part]
	self.networker:fireAll("coverShot", position, if armored then "HitMetal" else COVER_SOUNDS[part.Material] or "HitConcrete")
	if armored then -- that wears off first
		if armored > damage then
			armor[part] = armored - damage
		else
			disarm(part, true)
		end
		return
	end
	if table.find(Config.UnshootableMaterials, part.Material) then
		return
	end
	local left = (coverHealth[part] or Config.CoverHealth) - damage
	if left > 0 then
		coverHealth[part] = left
		self.networker:fireAll("coverHit", part, left / Config.CoverHealth)
		return
	end
	coverHealth[part] = nil
	self:breakAt(position, shooter, Config.ShotBreakRadius, true)
end

-- A smoke grenade's cloud goes up at `position` with no grenade thrown (Reaper's Shroud).
function GrenadeService.smokeAt(self, player: Player, position: Vector3)
	thrown += 1
	local id = thrown
	smokes[id] = { position = position, ends = os.clock() + Config.SmokeTime, owner = player }
	self.networker:fireAll("smoked", id, position, Config.SmokeTime)
	task.delay(Config.SmokeTime, function()
		smokes[id] = nil
	end)
end

-- A blast at `position` blows away any smoke cloud it reaches.
function GrenadeService.blowAwaySmokes(self, position: Vector3)
	for id, smoke in smokes do
		local middle = smoke.position + Vector3.yAxis * Config.SmokeRise
		if (middle - position).Magnitude < Config.SmokeRadius + Config.SmokeBlowRadius then
			smokes[id] = nil
			self.networker:fireAll("smokeBlown", id)
		end
	end
end

-- For the minimap: each smoke cloud still up, as { id, position, radius, owner }.
function GrenadeService.smokeSpots(_self): { { id: any, position: Vector3, radius: number, owner: Player } }
	local list = {}
	for id, smoke in smokes do
		if os.clock() < smoke.ends then
			table.insert(list, { id = id, position = smoke.position, radius = Config.SmokeRadius, owner = smoke.owner })
		end
	end
	return list
end

-- Whether a smoke cloud is between two points.
function GrenadeService.smokeBetween(_self, from: Vector3, to: Vector3): boolean
	local line = to - from
	for _, smoke in smokes do
		local middle = smoke.position + Vector3.yAxis * Config.SmokeRise
		local along = if line.Magnitude > 0 then math.clamp((middle - from):Dot(line) / line:Dot(line), 0, 1) else 0
		if (from + line * along - middle).Magnitude < Config.SmokeRadius then
			return true
		end
	end
	return false
end

-- A new round: cover is whole again, and the smoke has gone.
function GrenadeService.reset(self)
	CoverBreak.reset()
	ServerCover.reset()
	table.clear(coverHealth)
	for block in table.clone(armor) do
		disarm(block)
	end
	table.clear(blasts)
	table.clear(smokes)
	table.clear(flights)
	self.networker:fireAll("reset")
	if GrenadeService.onReset then
		GrenadeService.onReset()
	end
end

-- Whether it is still too early in the round to throw or use anything.
-- (never for someone in the tutorial, whatever the match behind it is doing)
function GrenadeService.isLocked(_self, player: Player?): boolean
	if player and player:GetAttribute("InTutorial") then
		return false
	end
	return workspace:GetServerTimeNow() < lockedUntil - 0.25
end

-- Called by GrenadeController once it is listening: tells it what is broken and smoked already.
function GrenadeService.ready(self, player: Player)
	self.networker:fire(player, "brokenBefore", blasts)
	for id, smoke in smokes do
		self.networker:fire(player, "smoked", id, smoke.position, smoke.ends - os.clock())
	end
end

-- Called by RoundService: nothing can be thrown until this time (workspace:GetServerTimeNow()).
function GrenadeService.lockUntil(_self, time: number)
	lockedUntil = time
end

local function isLocked(player: Player): boolean
	if player:GetAttribute("InTutorial") then
		return false
	end
	return workspace:GetServerTimeNow() < lockedUntil - 0.25 -- a client's clock can be slightly ahead
end

-- Called by GrenadeController: the pin is out. From here it goes off after Fuse, whatever happens.
-- `lob`: with the right button. The tool says so for whoever watches them through their eyes (SpectateItemController).
function GrenadeService.cook(self, player: Player, lob: any)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tool = Held.get(player)
	if not humanoid or humanoid.Health <= 0 or not root or not tool then
		return
	end
	local pulled = if lob == true then "Lob" else "Throw"
	if CollectionService:HasTag(tool, "SmokeGrenade") and not isLocked(player) then
		tool:SetAttribute("PinPulled", pulled) -- that is all: one of these can be held ready, and put away again
		return
	end
	if not CollectionService:HasTag(tool, "Grenade") or cooking[player] or isLocked(player) then
		return
	end
	tool:SetAttribute("PinPulled", pulled)
	thrown += 1
	local grenade: Live = { id = thrown, player = player, tool = tool, root = root, conns = {}, flight = nil, exploded = false, smoke = false, flash = tool:GetAttribute("Kind") == "Flash" }
	cooking[player] = grenade

	-- putting it away or dying drops it at their feet
	local function drop()
		self:launch(grenade, { position = root.Position, velocity = root.AssemblyLinearVelocity * 0.5, resting = false })
	end
	local stopHeld = Held.onChanged(function(who, _now, was)
		if who == player and was == tool then
			drop() -- put away (Shared/Held)
		end
	end)
	table.insert(grenade.conns, { Disconnect = function()
		stopHeld()
	end } :: any)
	table.insert(grenade.conns, humanoid.Died:Connect(drop))

	local fuse = if grenade.flash then Config.FlashFuse else Config.Fuse
	local bang = os.clock() + fuse
	task.delay(if grenade.flash then fuse else math.max(fuse - PREPARE_TIME, 0), function()
		self:detonate(grenade, bang)
	end)
end

-- Throws the smoke grenade in someone's hand, if there is one, and sets it off where it stops.
function GrenadeService.throwSmoke(self, player: Player, direction: Vector3, lob: boolean?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local tool = Held.get(player)
	if not humanoid or humanoid.Health <= 0 or not root or not head or not tool then
		return
	end
	if not CollectionService:HasTag(tool, "SmokeGrenade") or tool:GetAttribute("Thrown") or isLocked(player) then
		return
	end
	tool:SetAttribute("Thrown", true)
	thrown += 1
	local grenade: Live = { id = thrown, player = player, tool = tool, root = root, conns = {}, flight = nil, exploded = false, smoke = true, flash = false }
	local flight = GrenadeFlight.launch(head.Position, direction, root.AssemblyLinearVelocity, GrenadeFlight.params(), lob)
	self:launch(grenade, flight)

	local latest = os.clock() + Config.SmokeFuse
	while not flight.resting and os.clock() < latest do
		task.wait()
	end
	grenade.exploded = true
	flights[grenade.id] = nil
	smokes[grenade.id] = { position = flight.position, ends = os.clock() + Config.SmokeTime, owner = player }
	self.networker:fireAll("smoked", grenade.id, flight.position, Config.SmokeTime)
	task.wait(Config.SmokeTime)
	smokes[grenade.id] = nil
end

-- Called by GrenadeController.
function GrenadeService.throw(self, player: Player, direction: Vector3, lob: any)
	if typeof(direction) ~= "Vector3" or not (math.abs(direction.Magnitude - 1) < 0.01) then
		return
	end
	lob = lob == true -- right click: an underhand lob
	local grenade = cooking[player]
	if not grenade then
		self:throwSmoke(player, direction, lob)
		return
	end
	local character = grenade and grenade.root.Parent
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not grenade or not head then
		return
	end
	self:launch(grenade, GrenadeFlight.launch(head.Position, direction, grenade.root.AssemblyLinearVelocity, GrenadeFlight.params(), lob))
end

function GrenadeService.init(self)
	Held.onChanged(function(_who, _now, was)
		if was and was:HasTag("SmokeGrenade") then
			was:SetAttribute("PinPulled", nil)
		end
	end)
	self.networker = Networker.server.new("GrenadeService", self, {
		self.cook,
		self.throw,
		self.ready,
	})

	local waiting = 0
	RunService.Heartbeat:Connect(function(dt)
		if not next(flights) then
			waiting = 0
			return
		end
		waiting = math.min(waiting + dt, 0.25)
		local params = GrenadeFlight.params()
		while waiting >= GrenadeFlight.STEP do
			waiting -= GrenadeFlight.STEP
			for _, flight in flights do
				GrenadeFlight.step(flight, params)
			end
		end
	end)
end

return GrenadeService
