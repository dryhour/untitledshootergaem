-- With FLAGS.TEAMS_ENABLED, the one bomb in the game: it starts each round floating at the front of the attackers'
-- spawn for one of them to pick up (F; bots walk over it), is dropped when its carrier dies, and is planted on a
-- site, where it explodes unless a defender defuses it. RoundService puts out a new one each round.
-- BombController shows it and asks to plant and defuse; everything is decided here.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bomb = require(Shared.Bomb)
local CharacterPose = require(Shared.CharacterPose)
local Config = require(Shared.BombConfig)
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local Networker = require(ReplicatedStorage.Packages.Networker)

local DeathService = require(script.Parent.DeathService)
local GrenadeService = require(script.Parent.GrenadeService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local TICK = 0.05

-- How a round ended. "restart" is for nobody winning.
type Result = "exploded" | "defused" | "attackersDead" | "defendersDead" | "timeUp" | "restart"
-- "none" until someone gets one this round; "over" once the round is
type Phase = "none" | "carried" | "dropped" | "planted" | "over"
-- Someone holding the button, to plant or to defuse.
type Use = { player: Player, root: BasePart, from: Vector3, done: number, kind: "plant" | "defuse" }

local rng = Random.new()
local phase: Phase = "none"
local position = Vector3.zero -- where it is, or its carrier last was
local result = "" -- once over: how (see Result)
local at = math.huge -- os.clock() when it explodes, or when the next one is given out
local carrier: Player? = nil
local planter: Player? = nil
local tool: Tool? = nil -- the carrier's
local part: Part? = nil -- on the ground
local waiting = false -- dropped where it starts the round, nobody having had it yet
local use: Use? = nil

local BombService = {}

local function living(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- What clients need to draw it.
local function snapshot(): { [string]: any }
	return {
		phase = phase,
		position = position,
		result = result,
		ends = workspace:GetServerTimeNow() + at - os.clock(), -- a clock clients share
		carrierId = if carrier and not Roster.isBot(carrier) then carrier.UserId else nil,
		waiting = waiting,
		carrier = carrier and carrier.DisplayName,
	}
end

-- Moves it on to the next phase, clearing away what the last one left.
function BombService.enter(self, next: Phase)
	phase = next
	if tool then
		tool:Destroy()
		tool = nil
	end
	if part then
		part:Destroy()
		part = nil
	end
	carrier = nil
	use = nil
	waiting = false
	if next == "dropped" or next == "planted" then
		local new = Bomb.part()
		new.Anchored = true
		-- a dropped one floats (and clients bob it and show it to attackers through walls: BombController)
		local lift = if next == "dropped" then Config.Float else 0
		new.Position = position + Vector3.new(0, new.Size.Y / 2 + lift, 0)
		if next == "dropped" then
			CollectionService:AddTag(new, "DroppedBomb")
		end
		new.Parent = workspace
		part = new
	end
end

function BombService.tellAll(self)
	self.networker:fireAll("changed", snapshot())
end

function BombService.give(self, player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	self:enter("carried")
	local new = Instance.new("Tool")
	new.Name = "Bomb"
	new.CanBeDropped = false
	local handle = Bomb.part()
	handle.Name = "Handle"
	handle.Parent = new
	CollectionService:AddTag(new, "Bomb")
	new.Parent = backpack
	tool = new
	carrier = player
	self:tellAll()
end

function BombService.giveToSomeone(self)
	local choices = {}
	for _, player in Roster.all() do
		local backpack = player:FindFirstChildOfClass("Backpack")
		-- once they have their guns, so it comes last on the hotbar (tools stay in the backpack, in hand too)
		local armed = backpack ~= nil and #backpack:GetChildren() > 0
		if TeamService:isOn(player, "Attackers") and living(player) and backpack and armed then
			table.insert(choices, player)
		end
	end
	if #choices > 0 then
		self:give(choices[rng:NextInteger(1, #choices)])
	end
end

-- At the start of a round: on the ground at the front of the attackers' spawn (toward the defenders'), in front
-- of all of them, for one of them to pick up. Nil when the map has no spawns.
local function startSpot(): Vector3?
	local map = CurrentMap.get()
	local spawns = map and map:FindFirstChild("Spawns")
	local own = spawns and spawns:FindFirstChild("AttackerSpawn") :: BasePart?
	local other = spawns and spawns:FindFirstChild("DefenderSpawn") :: BasePart?
	if not own or not other then
		return nil
	end
	local toward = own.CFrame:VectorToObjectSpace((other.Position - own.Position) * Vector3.new(1, 0, 1))
	toward = Vector3.new(toward.X, 0, toward.Z)
	if toward.Magnitude < 1e-3 then
		return nil
	end
	toward = toward.Unit
	-- how far the pad reaches that way, from its middle
	local reach = math.min(
		if math.abs(toward.X) > 1e-3 then own.Size.X / 2 / math.abs(toward.X) else math.huge,
		if math.abs(toward.Z) > 1e-3 then own.Size.Z / 2 / math.abs(toward.Z) else math.huge
	)
	local along = math.max(reach - Config.StartInset, 0)
	local spot = own.CFrame:PointToWorldSpace(toward * along + Vector3.new(0, own.Size.Y / 2 + 3, 0))
	return Bomb.ground(spot, 20) or spot - Vector3.new(0, 3, 0)
end

function BombService.putOut(self)
	local spot = startSpot()
	if not spot then
		self:giveToSomeone() -- nowhere to put it: as before, a random attacker has it (tried again until one can)
		return
	end
	at = math.huge
	position = spot
	self:enter("dropped")
	waiting = true
	self:tellAll()
end

function BombService.drop(self)
	local ground = Bomb.ground(position, 500)
	if not ground then -- fell out of the map: back to where attackers start
		local map = CurrentMap.get()
		local spawn = map and map:FindFirstChild("AttackerSpawn", true) :: BasePart?
		ground = if spawn then spawn.Position else position
	end
	position = ground :: Vector3
	self:enter("dropped")
	self:tellAll()
end

local dropped: { [Player]: number } = {} -- os.clock() until when they won't pick it straight back up

-- Called by BombController: an attacker pressed F beside it.
function BombService.pickUp(self, player: Player)
	local root = living(player)
	if
		phase == "dropped"
		and root
		and TeamService:isOn(player, "Attackers")
		and (root.Position - position).Magnitude < Config.PressRange + 2 -- they may see themselves a little closer
	then
		self:give(player)
	end
end

-- Its carrier throws it down in front of them (InventoryService).
function BombService.dropBy(self, player: Player)
	local root = living(player)
	if phase ~= "carried" or carrier ~= player or not root then
		return
	end
	local ahead = root.Position + root.CFrame.LookVector * 5
	local ground = Bomb.ground(ahead, 40) or Bomb.ground(root.Position, 40)
	position = ground or root.Position
	dropped[player] = os.clock() + 2
	self:stopUse(player)
	self:enter("dropped")
	self:tellAll()
end

-- Where it is and whose hands it is in, for the minimap; nothing while there isn't one.
function BombService.where(_self): (Vector3?, Player?)
	if phase == "carried" or phase == "dropped" or phase == "planted" then
		return position, carrier
	end
	return nil
end

-- For BotService: the phase, where it is (or its carrier), who carries it, the os.clock() it goes off at once
-- planted, and who is holding the button and what for.
function BombService.status(_self): (string, Vector3, any, number, any, string?)
	return phase, position, carrier, at, use and use.player, use and use.kind
end

-- Ends the round. RoundService calls it too, when it ends without the bomb.
function BombService.finish(self, how: Result)
	self:enter("over")
	result = how
	at = math.huge
	self:tellAll()
end

-- Called by RoundService: takes away whatever is left of this round's.
function BombService.clear(self)
	self:enter("none")
	at = math.huge
	self:tellAll()
end

-- Called by RoundService: puts a new one out at the attackers' spawn after `delay` seconds.
function BombService.handOut(_self, delay: number)
	at = os.clock() + delay
end

-- Whether the round has ended.
function BombService.isOver(_self): boolean
	return phase == "over"
end

function BombService.isPlanted(_self): boolean
	return phase == "planted"
end

-- How the last round ended (see Result), once it has.
function BombService.outcome(_self): string
	return result
end

-- Kills everyone within Config.KillRadius.
function BombService.explode(self)
	self:finish("exploded")
	local characters = CollectionService:GetTagged("Dummy")
	for _, player in Roster.all() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	for _, character in characters do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 or (root.Position - position).Magnitude > Config.KillRadius then
			continue
		end
		humanoid.Health = 0
		local away = (root.Position - position) * Vector3.new(1, 0, 1)
		local flat = if away.Magnitude > 1e-3 then away.Unit else Vector3.zero
		DeathService:die(
			character :: Model,
			root,
			(flat + Vector3.yAxis).Unit * Config.Knock,
			-- torn apart near it, just thrown further off
			if away.Magnitude < Config.GoreRadius
				then { limbs = GrenadeService:blownLimbs(), from = position, speed = Config.LimbSpeed }
				else nil,
			if planter then { killer = planter, weapon = "BOMB" } else nil
		)
	end
end

---------------------------------------------------------------------
-- Holding the button
---------------------------------------------------------------------
-- Called by BombController: they are holding the button. What for depends on who and where they are.
function BombService.startUse(self, player: Player)
	local root = living(player)
	if use and use.player ~= player then -- a teammate is already at it
		self.networker:fire(player, "stopped")
		return
	end
	if root and phase == "carried" and carrier == player and Bomb.plantSpot(root.Position) then
		use = { player = player, root = root, from = root.Position, done = os.clock() + Config.PlantTime, kind = "plant" }
		self.networker:fireAll("planting", root.Position)
	elseif
		root
		and phase == "planted"
		and TeamService:isOn(player, "Defenders")
		and (root.Position - position).Magnitude < Config.DefuseRange + 1 -- they may see themselves a little closer
	then
		use = { player = player, root = root, from = root.Position, done = os.clock() + Config.DefuseTime, kind = "defuse" }
		self.networker:fireAll("defusing", position)
	else
		self.networker:fire(player, "stopped")
	end
end

-- Called by BombController when they let go, and by GunService when they shoot.
function BombService.stopUse(self, player: Player)
	if use and use.player == player then
		use = nil
		self.networker:fire(player, "stopped")
	end
end

function BombService.updateUse(self, now: number)
	local current = use
	if not current then
		return
	end
	local player = current.player
	local drifted = (current.root.Position - current.from).Magnitude > Config.Drift
	local side = if current.kind == "plant" then "Attackers" else "Defenders"
	if living(player) ~= current.root or drifted or not TeamService:isOn(player, side) then
		self:stopUse(player)
		return
	end
	if now < current.done then
		return
	end
	if current.kind == "defuse" then
		self:finish("defused")
		return
	end
	local spot = Bomb.plantSpot(current.root.Position)
	if not spot then
		self:stopUse(player)
		return
	end
	position = spot
	at = now + Config.Fuse
	planter = player
	self:enter("planted")
	self:tellAll()
end

---------------------------------------------------------------------

-- Whoever is planting or defusing crouches over it (the pose reads this attribute, see CharacterPose).
local crouchedOver: Player? = nil
local function syncCrouch()
	local who = if use then use.player else nil
	local character = if who then who.Character else nil
	if who == crouchedOver and (not who or (character and character:GetAttribute(CharacterPose.BombCrouchAttribute))) then
		return
	end
	local old = crouchedOver
	if old and old.Character then
		old.Character:SetAttribute(CharacterPose.BombCrouchAttribute, nil)
	end
	crouchedOver = who
	if character then
		character:SetAttribute(CharacterPose.BombCrouchAttribute, true)
	end
end

function BombService.update(self)
	local now = os.clock()
	self:updateUse(now) -- before the explosion, so a defuse just in time counts
	syncCrouch()
	if phase == "none" then
		if now >= at then
			self:putOut()
		end
	elseif phase == "carried" then
		local holder = carrier :: Player
		local root = holder.Parent and living(holder)
		if root and tool and tool:IsDescendantOf(game) and TeamService:isOn(holder, "Attackers") then
			position = root.Position
		else
			self:drop()
		end
	elseif phase == "dropped" then
		for _, player in Roster.all() do -- bots walk over it; players press F (pickUp)
			local root = Roster.isBot(player) and TeamService:isOn(player, "Attackers") and living(player)
			if root and (root.Position - position).Magnitude < Config.PickupRange and os.clock() >= (dropped[player] or 0) then
				self:give(player)
				break
			end
		end
	elseif phase == "planted" and now >= at then
		self:explode()
	end
end

-- Called by BombController once it is listening.
function BombService.ready(self, player: Player)
	self.networker:fire(player, "changed", snapshot())
end

function BombService.init(self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	self.networker = Networker.server.new("BombService", self, {
		self.startUse,
		self.stopUse,
		self.ready,
		self.pickUp,
	})
	local waiting = 0
	RunService.Heartbeat:Connect(function(dt)
		waiting += dt
		if waiting >= TICK then
			waiting = 0
			self:update()
		end
	end)
end

return BombService
