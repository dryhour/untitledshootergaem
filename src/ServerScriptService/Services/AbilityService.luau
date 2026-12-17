-- The agents' abilities (Q and E) and gadgets (slot 4), except the grenade and smoke, which are
-- GrenadeService's. Everything happens here; what it makes are parts in Workspace.Abilities, so everyone
-- sees them. AbilityController asks, flies drones and shows the flash. Tuning is in Shared/AbilityConfig.
-- The tower abilities (Voltage Rift, Shock, Flame Armor, Water Wall, Soothe, Fire Crackers, Dropcam, Mud
-- Puddle, Scan) are in Modules/TowerAbilities: bought once a round, then used again and again after a cooldown.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.AbilityConfig)
local GrenadeFlight = require(Shared.GrenadeFlight)
local CoverBreak = require(Shared.CoverBreak)
local Networker = require(ReplicatedStorage.Packages.Networker)

local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local TeamService = require(script.Parent.TeamService)
local Tower = require(script.Parent.Parent.Modules.TowerAbilities)

local MAX_ORIGIN_DISTANCE = 8

type Device = { part: BasePart, owner: Player, health: number, gone: (() -> ())?, sees: boolean, mine: boolean }
type Pilot = { part: BasePart, move: Vector3, speed: number, ends: number, finished: () -> () }

local rng = Random.new()
local folder: Folder
local round = 0 -- anything still running from an earlier one stops
local devices: { [BasePart]: Device } = {}
local pilots: { [Player]: Pilot } = {}
local charges: { [Tool]: BasePart } = {} -- C4 that has been thrown, waiting to be set off
local walls: { BasePart } = {}
local owned: { [Player]: { [string]: boolean } } = {} -- tower abilities paid for this round, by key
local revealed: { [Player]: number } = {} -- os.clock() until when the other team sees them

local AbilityService = {}

local function living(player: Player): (Model?, Humanoid?, BasePart?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root or not head then
		return nil
	end
	return character, humanoid, root, head
end

-- Everyone alive who is not on `owner`'s side.
local function enemies(owner: Player): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= owner and not TeamService:areTeammates(owner, other) and living(other) then
			table.insert(list, other)
		end
	end
	return list
end

local function part(props: { [string]: any }): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	for key, value in props do
		(new :: any)[key] = value
	end
	new.Parent = folder
	return new
end

local function sound(at: BasePart, name: string, volume: number?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local source = sounds and sounds:FindFirstChild(name, true)
	if source and source:IsA("Sound") then
		local copy = source:Clone()
		copy.Volume *= volume or 1
		copy.RollOffMaxDistance = 140
		copy.Parent = at
		copy:Play()
	end
end

local function burst(position: Vector3, color: Color3, radius: number)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * radius * 2, Position = position, Color = color, Transparency = 0.6 })
	task.delay(0.15, ball.Destroy, ball)
end

local function hurt(victim: Player, amount: number, from: Vector3, killer: Player, weapon: string)
	local character, humanoid, root = living(victim)
	if not character or not humanoid or not root then
		return
	end
	DamageService:damage(humanoid, amount)
	DamageService:hurt(humanoid, from)
	if humanoid.Health <= 0 then
		DeathService:die(character, root, Vector3.yAxis * 10, nil, { killer = killer, weapon = weapon })
	end
end

local function slow(victim: Player, scale: number, seconds: number)
	local _, _, root = living(victim)
	if root then
		root:SetAttribute("SlowScale", scale)
		root:SetAttribute("SlowUntil", workspace:GetServerTimeNow() + seconds)
	end
end

local function sees(from: Vector3, to: Vector3): boolean
	return CoverBreak.raycast(from, to - from, GrenadeFlight.params()) == nil
end

-- Throws a ball. `done(ball, position)` when it comes to rest, or after `fuse`; a `sticky` one stays
-- where it first hits.
local function lob(origin: Vector3, direction: Vector3, carried: Vector3, color: Color3, sticky: boolean, fuse: number?, done: (BasePart, Vector3) -> ())
	local params = GrenadeFlight.params()
	local state = GrenadeFlight.launch(origin, direction, carried, params)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, Position = state.position, Color = color })
	local this = round
	task.spawn(function()
		local ends = os.clock() + (fuse or 5)
		local waiting = 0
		while os.clock() < ends and round == this do
			waiting = math.min(waiting + RunService.Heartbeat:Wait(), 0.25)
			while waiting >= GrenadeFlight.STEP do
				waiting -= GrenadeFlight.STEP
				if not state.resting and GrenadeFlight.step(state, params) and sticky then
					state.resting, state.velocity = true, Vector3.zero
				end
			end
			ball.Position = state.position
			if state.resting and not fuse then
				break
			end
		end
		if round == this then
			done(ball, state.position)
		end
	end)
end

-- Runs `step` every `every` seconds, `times` times, unless the round ends.
local function pulse(times: number, every: number, step: () -> ())
	local this = round
	for _ = 1, times do
		if round ~= this then
			return
		end
		step()
		task.wait(every)
	end
end

---------------------------------------------------------------------
-- Things that can be shot, and flown
---------------------------------------------------------------------
local function device(owner: Player, at: CFrame, size: Vector3, color: Color3, health: number, gone: (() -> ())?): BasePart
	local new = part({ Size = size, CFrame = at, Color = color, Material = Enum.Material.Metal, CanQuery = true })
	CollectionService:AddTag(new, "Device")
	devices[new] = { part = new, owner = owner, health = health, gone = gone, sees = true, mine = false }
	new.Destroying:Once(function()
		devices[new] = nil
	end)
	return new
end

-- Called by GunService for everything a bullet hits.
function AbilityService.shot(_self, hit: Instance, damage: number, shooter: Player)
	local found = devices[hit :: BasePart]
	if not found then
		return
	end
	-- an armor orb is for its owner to shoot; anything else is for the other side
	local allowed
	if found.mine then
		allowed = shooter == found.owner
	else
		allowed = shooter ~= found.owner and not TeamService:areTeammates(shooter, found.owner)
	end
	if not allowed then
		return
	end
	found.health -= damage
	if found.health <= 0 then
		devices[found.part] = nil
		if found.gone then
			found.gone()
		end
		found.part:Destroy()
	end
end

local function stopPilot(self: any, player: Player)
	local pilot = pilots[player]
	if not pilot then
		return
	end
	pilots[player] = nil
	player.ReplicationFocus = nil
	self.networker:fire(player, "pilot", nil, 0)
	pilot.finished()
end

local function fly(self: any, player: Player, craft: BasePart, speed: number, seconds: number, finished: () -> ())
	pilots[player] = { part = craft, move = Vector3.zero, speed = speed, ends = os.clock() + seconds, finished = finished }
	player.ReplicationFocus = craft
	self.networker:fire(player, "pilot", craft, seconds, speed)
end

-- Called by AbilityController while flying: which way, and which way the view faces.
function AbilityService.steer(_self, player: Player, move: any, look: any)
	local pilot = pilots[player]
	if not pilot or typeof(move) ~= "Vector3" or typeof(look) ~= "Vector3" or not (move.Magnitude < 1.01) then
		return
	end
	pilot.move = move
	if look.Magnitude > 0.9 and look.Magnitude < 1.1 then
		pilot.part.CFrame = CFrame.lookAlong(pilot.part.Position, look)
	end
end

local function update(self: any, dt: number)
	local params = GrenadeFlight.params()
	for player, pilot in pilots do
		if os.clock() >= pilot.ends or not pilot.part.Parent or not living(player) then
			stopPilot(self, player)
			continue
		end
		local step = pilot.move * pilot.speed * dt
		if step.Magnitude > 1e-4 then
			local hit = workspace:Spherecast(pilot.part.Position, 0.8, step, params)
			pilot.part.Position += if hit then step.Unit * math.max(hit.Distance - 0.05, 0) else step
		end
	end
end

---------------------------------------------------------------------
-- Walls
---------------------------------------------------------------------
-- A wall along the ground, away from the caster. `inside(enemy)` every `every` seconds for who is in it.
local function wall(owner: Player, root: BasePart, direction: Vector3, info: any, color: Color3, transparency: number, inside: ((Player) -> ())?)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else root.CFrame.LookVector
	local params = GrenadeFlight.params()
	local height = info.Height
	local segments = {}
	for i = 0, math.ceil(info.Length / 4) - 1 do
		local at = root.Position + flat * (6 + i * 4)
		local ground = workspace:Raycast(at + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), params)
		local y = if ground then ground.Position.Y else root.Position.Y - 3
		local segment = part({
			Size = Vector3.new(0.8, height, 4.05),
			-- thin across the wall: the part's Z runs along it
			CFrame = CFrame.lookAlong(Vector3.new(at.X, y + height / 2, at.Z), flat),
			Color = color,
			Transparency = transparency,
		})
		table.insert(segments, segment)
		table.insert(walls, segment)
	end
	local this = round
	task.spawn(function()
		local ends = os.clock() + info.Time
		while os.clock() < ends and round == this do
			if inside then
				for _, enemy in enemies(owner) do
					local _, _, body = living(enemy)
					for _, segment in segments do
						local at = segment.CFrame:PointToObjectSpace((body :: BasePart).Position)
						if math.abs(at.X) < 2 and math.abs(at.Y) < height / 2 + 2 and math.abs(at.Z) < 2.2 then
							inside(enemy)
							break
						end
					end
				end
			end
			task.wait(info.Every or 0.25)
		end
		for _, segment in segments do
			local index = table.find(walls, segment)
			if index then
				table.remove(walls, index)
			end
			segment:Destroy()
		end
	end)
end

-- Whether a wall of flame or water is between two points.
function AbilityService.blocksSight(_self, from: Vector3, to: Vector3): boolean
	for _, segment in walls do
		local a, b = segment.CFrame:PointToObjectSpace(from), segment.CFrame:PointToObjectSpace(to)
		-- where the line crosses the wall's middle, and whether that is within it
		if (a.X > 0) ~= (b.X > 0) then
			local at = a:Lerp(b, a.X / (a.X - b.X))
			if math.abs(at.Y) < segment.Size.Y / 2 and math.abs(at.Z) < segment.Size.Z / 2 then
				return true
			end
		end
	end
	return false
end

-- Every death: a kill can leave a Flame Armor orb (TowerAbilities).
local function onKilled(victim: Player?, killer: Player?, character: Model?)
	Tower.killed(victim, killer, character)
end

---------------------------------------------------------------------
-- The abilities. Each returns whether it was used up.
---------------------------------------------------------------------
type Cast = { player: Player, root: BasePart, head: BasePart, origin: Vector3, direction: Vector3, self: any }
local abilities: { [string]: (Cast) -> boolean } = {}

local function throw(cast: Cast, color: Color3, sticky: boolean, fuse: number?, done: (BasePart, Vector3) -> ())
	lob(cast.origin, cast.direction, cast.root.AssemblyLinearVelocity, color, sticky, fuse, done)
end

function abilities.Breach(cast: Cast)
	local info = Config.Breach
	local hit = CoverBreak.raycast(cast.origin, cast.direction * info.Reach, GrenadeFlight.params())
	if not hit then
		return false
	end
	local mark = part({ Size = Vector3.new(1.4, 1.4, 0.4), CFrame = CFrame.lookAlong(hit.Position, hit.Normal), Color = Color3.fromRGB(110, 200, 255) })
	sound(mark, "BombPlanted", 0.5)
	local this = round
	task.delay(info.Delay, function()
		if round == this then
			GrenadeService:explodeAt(hit.Position - hit.Normal * 0.5, cast.player, info.Damage, "BREACH")
			mark:Destroy()
		end
	end)
	return true
end

function abilities.FlameWall(cast: Cast)
	local info = Config.FlameWall
	wall(cast.player, cast.root, cast.direction, info, Color3.fromRGB(255, 120, 30), 0.3, function(enemy)
		hurt(enemy, info.Damage, cast.root.Position, cast.player, "FLAME WALL")
	end)
	return true
end

---------------------------------------------------------------------
-- Gadgets
---------------------------------------------------------------------
-- Which gadgets are tools of this service's (the grenade and smoke are GrenadeService's).
local GADGETS = { Flash = "Flashbang", Drone = "Drone", C4 = "C4" }
local GADGET_LOOKS = {
	Flash = { Vector3.new(0.6, 1, 0.6), Color3.fromRGB(230, 230, 235) },
	Drone = { Vector3.new(1.4, 0.5, 1.4), Color3.fromRGB(60, 175, 120) },
	C4 = { Vector3.new(1.2, 0.5, 0.9), Color3.fromRGB(200, 170, 90) },
}

function AbilityService.giveGadget(_self, player: Player, item: string)
	if item == "Grenade" or item == "Smoke" or item == "Flash" then
		GrenadeService:giveOne(player, item == "Smoke", item == "Flash")
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local name = GADGETS[item]
	if not backpack or not name then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = GADGET_LOOKS[item][1]
	handle.Color = GADGET_LOOKS[item][2]
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	tool:SetAttribute("Kind", item)
	CollectionService:AddTag(tool, "Gadget")
	tool.Parent = backpack
end

local function flash(self: any, thrower: Player, position: Vector3)
	local info = Config.Flash
	burst(position, Color3.new(1, 1, 1), 4)
	for _, player in Players:GetPlayers() do
		local _, _, root, head = living(player)
		if not root or not head or TeamService:areTeammates(thrower, player) then
			continue
		end
		local to = position - head.Position
		if to.Magnitude > info.Reach or not sees(head.Position, position) then
			continue
		end
		local facing = root.CFrame.LookVector:Dot(to.Unit) > 0.3
		self.networker:fire(player, "flashed", if facing then info.Facing else info.Away)
	end
end

local function aim(self: any, player: Player, origin: any, direction: any): Cast?
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or not (math.abs(direction.Magnitude - 1) < 0.01) then
		return nil
	end
	local _, _, root, head = living(player)
	if not root or not head or not ((origin - head.Position).Magnitude < MAX_ORIGIN_DISTANCE) then
		return nil
	end
	return { player = player, root = root, head = head, origin = origin, direction = direction, self = self }
end

-- Called by AbilityController: the left button with a gadget in hand.
function AbilityService.gadget(self, player: Player, origin: any, direction: any)
	local from = aim(self, player, origin, direction)
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not from or not tool or not CollectionService:HasTag(tool, "Gadget") or GrenadeService:isLocked() then
		return
	end
	local kind = tool:GetAttribute("Kind")
	if kind == "Drone" then
		if pilots[player] then
			return
		end
		local info = Config.Drone
		local drone = device(player, CFrame.lookAlong(from.head.Position + from.direction * 2, from.direction), Vector3.new(2, 0.6, 2), Color3.fromRGB(60, 175, 120), info.Health)
		tool:Destroy()
		fly(self, player, drone, info.Speed, info.Time, function()
			drone:Destroy()
		end)
	elseif kind == "C4" then
		local placed = charges[tool :: Tool]
		if placed and placed.Parent then
			charges[tool :: Tool] = nil
			GrenadeService:explodeAt(placed.Position, player, Config.C4.Damage, "C4")
			placed:Destroy()
			tool:Destroy()
		elseif not tool:GetAttribute("Thrown") then
			tool:SetAttribute("Thrown", true)
			throw(from, Color3.fromRGB(200, 170, 90), true, nil, function(ball)
				ball.Shape = Enum.PartType.Block
				ball.Material = Enum.Material.Metal
				charges[tool :: Tool] = ball
			end)
		end
	end
end

-- Called by AbilityController: Q or E.
function AbilityService.use(self, player: Player, key: any, origin: any, direction: any)
	if key ~= "Q" and key ~= "E" then
		return
	end
	local name = player:GetAttribute("Ability" .. key) :: string?
	if name and Tower.handlers[name] then
		return -- those come through cast()
	end
	local from = aim(self, player, origin, direction)
	local ability = if name then abilities[name] else nil
	local left = (player:GetAttribute("Charges" .. key) or 0) :: number
	if not from or not ability or left <= 0 or pilots[player] or GrenadeService:isLocked() then
		return
	end
	if ability(from) then
		player:SetAttribute("Charges" .. key, left - 1)
	end
end

-- A tower ability may be used when it was bought (a charge left, or paid for already this round), its
-- cooldown is over and the round isn't in its buy phase.
local function ready(player: Player, key: string): boolean
	if GrenadeService:isLocked() or pilots[player] then
		return false
	end
	local paid = ((player:GetAttribute("Charges" .. key) or 0) :: number) > 0 or (owned[player] and owned[player][key]) == true
	return paid and workspace:GetServerTimeNow() >= ((player:GetAttribute("Cooldown" .. key) or 0) :: number)
end

-- The first use in a round takes the charge; after that it only waits out its cooldown.
local function spend(player: Player, key: string, cooldown: number?)
	owned[player] = owned[player] or {}
	if not owned[player][key] then
		owned[player][key] = true
		player:SetAttribute("Owned" .. key, true)
		player:SetAttribute("Charges" .. key, math.max(((player:GetAttribute("Charges" .. key) or 0) :: number) - 1, 0))
	end
	if cooldown then
		player:SetAttribute("Cooldown" .. key, workspace:GetServerTimeNow() + cooldown)
	end
end

local PHASES = { equip = true, cancel = true, use = true, toggle = true, drop = true, blow = true }

-- Called by AbilityController for every ability: Q or E taking it out ("equip", an orb in hand), the left
-- button using it ("use", with what they aimed at), putting it away ("cancel"), and for one already out
-- "toggle" (Water Wall), "drop" and "blow" (Dropcam). See TowerAbilities.
function AbilityService.cast(self, player: Player, key: any, phase: any, a: any, b: any, c: any)
	if (key ~= "Q" and key ~= "E") or type(phase) ~= "string" or not PHASES[phase] then
		return
	end
	local name = player:GetAttribute("Ability" .. key) :: string?
	local _, _, root, head = living(player)
	if not name or not root or not head then
		return
	end
	if phase == "equip" then
		if not ready(player, key) then
			return
		end
		Tower.hold(player, name)
	end
	local handler = Tower.handlers[name]
	if handler then
		handler(phase, {
			player = player,
			key = key,
			root = root,
			head = head,
			a = a,
			b = b,
			c = c,
			ready = function()
				return ready(player, key)
			end,
			spend = function(cooldown: number?)
				spend(player, key, cooldown)
			end,
		})
	elseif phase == "use" then
		AbilityService.use(self, player, key, a, b) -- the older ones, one use a charge
	end
	if phase == "use" or phase == "cancel" then
		Tower.hold(player, nil)
	end
end

-- Called by AbilityController while driving a Dropcam: the yaw they are looking along.
function AbilityService.drive(_self, player: Player, yaw: any)
	if type(yaw) == "number" and yaw == yaw then
		Tower.drive(player, yaw)
	end
end

-- For MinimapService: what each side's drones and cameras can see from.
function AbilityService.observers(_self, team: Team?): { CFrame }
	local list = {}
	for _, found in devices do
		if found.sees and found.owner.Team == team then
			table.insert(list, found.part.CFrame)
		end
	end
	return list
end

-- Whether a scan has them showing to the other side right now.
function AbilityService.isRevealed(_self, player: Player): boolean
	return (revealed[player] or 0) > os.clock()
end

-- A new round: everything they made goes.
function AbilityService.reset(self)
	round += 1
	for player in table.clone(pilots) do
		pilots[player] = nil
		player.ReplicationFocus = nil
		self.networker:fire(player, "pilot", nil, 0)
	end
	table.clear(charges)
	table.clear(walls)
	for player in owned do
		for _, key in { "Q", "E" } do
			player:SetAttribute("Owned" .. key, nil)
		end
	end
	table.clear(owned)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("CooldownQ", nil)
		player:SetAttribute("CooldownE", nil)
	end
	Tower.reset()
	table.clear(revealed)
	folder:ClearAllChildren()
	table.clear(devices)
end

function AbilityService.init(self)
	folder = Instance.new("Folder")
	folder.Name = "Abilities"
	folder.Parent = workspace
	self.networker = Networker.server.new("AbilityService", self, { self.use, self.gadget, self.steer, self.cast, self.drive })
	Tower.init({
		folder = function()
			return folder
		end,
		device = device,
		devices = devices,
		walls = walls,
		networker = self.networker,
		cooldown = function(player: Player, key: string, seconds: number)
			player:SetAttribute("Cooldown" .. key, workspace:GetServerTimeNow() + seconds)
		end,
		reveal = function(player: Player, seconds: number)
			revealed[player] = os.clock() + seconds
		end,
	})
	GrenadeService.flashed = function(position, thrower)
		flash(self, thrower, position)
	end
	KillFeedService:onKilled(onKilled)
	RunService.Heartbeat:Connect(function(dt)
		update(self, dt)
		Tower.update(dt)
	end)
	Players.PlayerRemoving:Connect(function(player)
		pilots[player] = nil
		owned[player] = nil
		Tower.forget(player)
		revealed[player] = nil
	end)
end

return AbilityService
