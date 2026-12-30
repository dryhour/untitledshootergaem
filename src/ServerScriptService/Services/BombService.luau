-- With FLAGS.TEAMS_ENABLED, the one bomb in the game: it starts each round floating at the front of the attackers'
-- spawn for one of them to pick up (F; bots walk over it), is dropped when its carrier dies or throws it (it flies like
-- a dropped gun, and hovers where it lands), and is planted on a site, where it explodes unless a defender defuses it.
-- How the round ends doesn't take it away: a planted one ticks on (and can still go off) with nobody left to defuse
-- it, one whose carrier was the last to die still falls, and a defused one stays standing, until RoundService clears
-- it all away and puts out a new one for the next round.
-- BombController shows it and asks to plant and defuse; everything is decided here.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bomb = require(Shared.Bomb)
local CharacterCollider = require(Shared.CharacterCollider)
local CharacterPose = require(Shared.CharacterPose)
local Config = require(Shared.BombConfig)
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)
local CoverBreak = require(Shared.CoverBreak)
local GadgetLooks = require(Shared.GadgetLooks)
local GrenadeFlight = require(Shared.GrenadeFlight)
local Networker = require(ReplicatedStorage.Packages.Networker)

local DamageService = require(script.Parent.DamageService)
local DeathService = require(script.Parent.DeathService)
local GrenadeService = require(script.Parent.GrenadeService)
local TeamService = require(script.Parent.TeamService)
local BotSpots = require(script.Parent.Parent.Modules.BotSpots)
local Roster = require(script.Parent.Parent.Modules.Roster)

local TICK = 0.05
local TUMBLE = 7 -- radians a second a thrown one turns end over end, as guns do (InventoryService)
local FLIGHT_TIME = 8 -- seconds; one still in the air after this has left the map
local BODY = 0.5 -- studs, about how far it keeps off what it hits (GrenadeFlight's radius)
local LYING = CFrame.Angles(math.rad(-90), 0, 0) -- on its back
local AHEAD = 1.7 -- studs in front of whoever plants it that it goes down, where there is room
local WORK_HEIGHT = 0.9 -- studs up it that a defuser's hands are
local BESIDE = 5 -- studs from where it landed to look for floor, when nobody can walk to it there (on a tall crate)
local LOOK_TIME = 1.5 -- seconds that may take

-- How a round ended. "restart" is for nobody winning.
type Result = "exploded" | "defused" | "attackersDead" | "defendersDead" | "timeUp" | "restart"
-- "none" until someone gets one this round; whether the round is over is `ended`, whatever the bomb is up to
type Phase = "none" | "carried" | "dropped" | "planted" | "defused" | "exploded"
-- Someone holding the button, to plant or to defuse.
-- `spot`: where the bomb is, or will stand.
type Use = { player: Player, root: BasePart, from: Vector3, done: number, kind: "plant" | "defuse", spot: Vector3 }

local rng = Random.new()
local phase: Phase = "none"
local position = Vector3.zero -- where it is, or its carrier last was
local facing = CFrame.identity -- a planted one's: its panel is to whoever planted it
local ended = false -- the round is over
local result = "" -- and how (see Result)
local at = math.huge -- os.clock() when it explodes, or when the next one is given out
local carrier: Player? = nil
local planter: Player? = nil
local tool: Tool? = nil -- the carrier's
local part: Part? = nil -- on the ground
local waiting = false -- dropped where it starts the round, nobody having had it yet
local use: Use? = nil

-- A dropped one on its way down, in GrenadeFlight's steps. `safe`: where whoever dropped it stood, in case it lands
-- somewhere nobody can get to.
-- `spot`: where it will hover, once that has been worked out.
type Flight = { state: GrenadeFlight.State, spin: number, yaw: CFrame, since: number, landed: number?, safe: Vector3, spot: Vector3? }
local flight: Flight? = nil
local botWait = 0 -- seconds bots leave this one alone once it has landed
local botsAt = 0 -- os.clock() from when they may take it: not while it is still falling
local moving = Vector3.zero -- how the carrier was going, and their body's push, for when they die

local BombService = {
	fuse = nil :: number?, -- seconds from planted to the explosion, in place of Config.Fuse (TutorialService)
}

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
		over = ended,
		result = result,
		ends = workspace:GetServerTimeNow() + at - os.clock(), -- a clock clients share
		carrierId = if carrier and not Roster.isBot(carrier) then carrier.UserId else nil,
		waiting = waiting,
		carrier = carrier and carrier.DisplayName,
	}
end

-- Moves it on to the next phase, clearing away what the last one left.
-- `from`: where a dropped one starts to fall from (see launch); without it, it hovers there at once.
function BombService.enter(self, next: Phase, from: CFrame?)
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
	flight = nil
	botWait, botsAt = 0, 0
	if next == "dropped" or next == "planted" or next == "defused" then
		local new = Bomb.part()
		new.Anchored = true
		-- a dropped one floats (and clients bob it and show it to attackers through walls: BombController)
		local lift = if next == "dropped" then Config.Float else -Bomb.SINK -- (its stakes in the floor)
		local turned = if next == "dropped" then CFrame.identity else facing
		new.CFrame = CFrame.new(position + Vector3.new(0, new.Size.Y / 2 + lift, 0)) * turned
		if next == "dropped" then
			if from then
				new.CFrame = from
			else
				new:SetAttribute("Hover", new.CFrame) -- clients bob it round here; one that is falling has none yet
			end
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
	local root = living(player)
	position, moving = if root then root.Position else position, Vector3.zero -- (`update` keeps them up to date)
	local new = Instance.new("Tool")
	new.Name = "Bomb"
	new.CanBeDropped = false
	local handle = Bomb.part()
	handle.Name = "Handle"
	handle.Parent = new
	new.Grip = if handle:IsA("MeshPart") then GadgetLooks.Grips.Spike else CFrame.identity -- (a plain block without the model)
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

-- The ground under a place, or where attackers start if there is none (it fell out of the map).
local function groundUnder(place: Vector3): Vector3
	local ground = Bomb.ground(place, 500)
	if ground then
		return ground
	end
	local map = CurrentMap.get()
	local spawn = map and map:FindFirstChild("AttackerSpawn", true) :: BasePart?
	return if spawn then spawn.Position else place
end

-- What it bounces off: what grenades do, and the unseen barriers over the roofs, so nobody can throw it up there.
local function solid(): RaycastParams
	local params = GrenadeFlight.params()
	local map = CurrentMap.get()
	local roofs = map and map:FindFirstChild("RoofBarriers")
	if roofs then
		params:AddToFilter(roofs)
		params.CollisionGroup = CharacterCollider.Group -- they are only there for people, and for this
	end
	return params
end

-- Where one that landed at `landing` should hover: there, if an attacker (a bot too: see BotSpots.find) can get to it
-- from their spawn, or else on the floor beside it, or else at `safe`. Yields.
local function reachable(landing: Vector3?, safe: Vector3): Vector3
	local map = CurrentMap.get()
	local spawn = map and map:FindFirstChild("AttackerSpawn", true) :: BasePart?
	if not landing then
		return safe
	elseif not spawn then
		return landing
	end
	local paths = BotSpots.newPaths()
	local function walkable(place: Vector3): boolean
		local way = BotSpots.find(paths, spawn.Position, place)
		return way ~= nil and math.abs(way[#way].Position.Y - place.Y) < 3 -- (not just to the foot of what it is on)
	end
	if walkable(landing) then
		return landing
	end
	local above = landing + Vector3.yAxis
	local params = GrenadeFlight.params()
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * BESIDE
		local ground = if CoverBreak.raycast(above, out, params) then nil else Bomb.ground(above + out, 20)
		if ground and walkable(ground) then
			return ground
		end
	end
	return safe
end

-- Lets go of it at `from` (its carrier's body is at `body`), going at `velocity`. It lands, then hovers there.
local function launch(self, body: Vector3, from: CFrame, velocity: Vector3)
	-- a hand can be through a wall they stand against: it starts on their side of it
	local reach = from.Position - body
	local wall = if reach.Magnitude > 0.01 then CoverBreak.spherecast(body, BODY, reach, solid()) else nil
	local start = if wall then body + reach.Unit * wall.Distance else from.Position
	position = groundUnder(body)
	local safe = position
	self:enter("dropped", CFrame.new(start) * from.Rotation)
	botsAt = math.huge
	flight = {
		state = { position = start, velocity = velocity, resting = false },
		spin = if velocity.Magnitude > 12 then TUMBLE else 0,
		yaw = CFrame.Angles(0, math.atan2(-velocity.X, -velocity.Z), 0), -- the way it is thrown
		since = os.clock(),
		safe = safe,
	}
	self:tellAll()
end

-- One frame of its way down.
function BombService.fly(self, dt: number)
	local now, item, body = os.clock(), flight, part
	if not item or not body then
		return
	end
	local state = item.state
	if not item.landed then
		local params = solid()
		for _ = 1, math.clamp(math.round(dt / GrenadeFlight.STEP), 1, 4) do
			if GrenadeFlight.step(state, params) then
				body:SetAttribute("Hit", true) -- clients play it hitting the floor, once
			end
		end
		local orientation = if state.resting then item.yaw * LYING else item.yaw * CFrame.Angles(-(now * item.spin) % (2 * math.pi), 0, 0) * LYING
		body.CFrame = CFrame.new(state.position) * body.CFrame.Rotation:Lerp(orientation, math.min(dt * 14, 1))
		position = Bomb.ground(state.position, 60) or item.safe
		if state.resting or now - item.since > FLIGHT_TIME or state.position.Y < item.safe.Y - 100 then
			item.landed = now
			task.spawn(function()
				item.spot = reachable(if state.resting then Bomb.ground(state.position, 3) else nil, item.safe)
			end)
		end
		return
	end
	body.CFrame = body.CFrame.Rotation:Lerp(item.yaw * LYING, math.min(dt * 14, 1)) + state.position
	local lain = now - item.landed
	if lain < Config.Settle or (not item.spot and lain < LOOK_TIME) then
		return
	end
	position = item.spot or item.safe
	flight = nil
	botsAt = now + botWait
	local hover = CFrame.new(position + Vector3.new(0, body.Size.Y / 2 + Config.Float, 0))
	body:SetAttribute("Hover", hover) -- clients raise it from where it lies (BombController)
	body.CFrame = hover
	self:tellAll()
end

-- Its carrier died or left: it falls from where they were, with the push a dead player's gun gets. The bots who were
-- walking beside them leave it there a while, for everyone to see it and a player to take it.
function BombService.drop(self)
	launch(self, position, CFrame.new(position), moving)
	botWait = Config.BotWait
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

-- Its carrier throws it (InventoryService): from `hand`, at `velocity`.
function BombService.dropBy(self, player: Player, hand: CFrame, velocity: Vector3)
	local root = living(player)
	if phase ~= "carried" or carrier ~= player or not root then
		return
	end
	dropped[player] = os.clock() + 2
	self:stopUse(player)
	launch(self, root.Position, hand, velocity)
end

-- Where it is and whose hands it is in, for the minimap; nothing while there isn't one.
function BombService.where(_self): (Vector3?, Player?)
	if phase == "carried" or phase == "dropped" or phase == "planted" then
		return position, carrier
	end
	return nil
end

-- For BotService: the phase, where it is (or its carrier), who carries it, the os.clock() it goes off at once
-- planted, and who is holding the button and what for. "over" once the round is, unless it is still ticking.
function BombService.status(_self): (string, Vector3, any, number, any, string?)
	if ended and phase ~= "planted" then
		return "over", position, nil, math.huge, nil, nil
	end
	return phase, position, carrier, at, use and use.player, use and use.kind
end

-- Ends the round. RoundService calls it too, when it ends without the bomb: then the bomb stays as it is, and a planted
-- one keeps ticking.
function BombService.finish(self, how: Result)
	ended = true
	result = how
	use = nil
	if how == "exploded" or how == "defused" then
		self:enter(how)
	end
	if phase ~= "planted" then
		at = math.huge
	end
	self:tellAll()
end

-- Called by RoundService: takes away whatever is left of this round's.
function BombService.clear(self)
	ended = false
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
	return ended
end

function BombService.isPlanted(_self): boolean
	return phase == "planted"
end

-- How the last round ended (see Result), once it has.
function BombService.outcome(_self): string
	return result
end

-- Kills everyone within Config.KillRadius. After the round is over, that is all: who won it stays as it is.
function BombService.explode(self)
	if ended then
		self:enter("exploded")
		at = math.huge
		self:tellAll()
	else
		self:finish("exploded")
	end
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
		if character:FindFirstChildOfClass("ForceField") then -- (in the tutorial)
			continue
		end
		DamageService:note(character :: Model, humanoid.Health, planter, { weapon = "BOMB", source = "EXPLOSION" })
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
-- Where someone at `root` would plant it: just in front of them, unless that is off the site, up or down a step or
-- through a wall; then right where they stand. Nil if not there either.
local function plantAt(root: BasePart): Vector3?
	local under = Bomb.plantSpot(root.Position)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if not under or look.Magnitude < 1e-3 then
		return under
	end
	look = look.Unit
	local ahead = Bomb.plantSpot(root.Position + look * AHEAD)
	if not ahead or math.abs(ahead.Y - under.Y) > 0.6 then
		return under
	end
	local params = GrenadeFlight.params()
	for _, height in { 0.5, 1.5 } do -- the height of the bomb, clear to its far side
		if CoverBreak.raycast(under + Vector3.yAxis * height, look * (AHEAD + 0.8), params) then
			return under
		end
	end
	return ahead
end

-- Called by BombController: they are holding the button. What for depends on who and where they are.
function BombService.startUse(self, player: Player)
	local root = living(player)
	if ended or (use and use.player ~= player) then -- too late, or a teammate is already at it
		self.networker:fire(player, "stopped")
		return
	end
	local spot = if root and phase == "carried" and carrier == player then plantAt(root) else nil
	if root and spot then
		use = { player = player, root = root, from = root.Position, done = os.clock() + Config.PlantTime, kind = "plant", spot = spot }
		self.networker:fireAll("planting", root.Position)
	elseif
		root
		and phase == "planted"
		and TeamService:isOn(player, "Defenders")
		and (root.Position - position).Magnitude < Config.DefuseRange + 1 -- they may see themselves a little closer
	then
		use = { player = player, root = root, from = root.Position, done = os.clock() + Config.DefuseTime, kind = "defuse", spot = position }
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
	local look = current.root.CFrame.LookVector
	facing = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
	position = current.spot
	at = now + (self.fuse or (if FLAGS.MODE == "quickplay" then Config.QuickFuse else Config.Fuse))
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
		old.Character:SetAttribute(CharacterPose.DefuseAttribute, nil)
		old.Character:SetAttribute(CharacterPose.PlantAttribute, nil)
	end
	crouchedOver = who
	if character then
		local over = use :: Use
		-- (before the other, which starts the pose)
		character:SetAttribute(if over.kind == "defuse" then CharacterPose.DefuseAttribute else CharacterPose.PlantAttribute, workspace:GetServerTimeNow())
		character:SetAttribute(CharacterPose.BombCrouchAttribute, over.spot + Vector3.yAxis * (if over.kind == "defuse" then WORK_HEIGHT else 0.5))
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
			moving = root.CFrame.LookVector * 4 + Vector3.new(0, 1.6, 0) + root.AssemblyLinearVelocity
		else
			self:drop()
		end
	elseif phase == "dropped" then
		for _, player in if now >= botsAt then Roster.bots() else {} do -- bots walk over it; players press F (pickUp)
			local root = TeamService:isOn(player, "Attackers") and living(player)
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
	if not FLAGS.TEAMS_ENABLED and FLAGS.MODE ~= "tutorial" then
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
		self:fly(dt)
		waiting += dt
		if waiting >= TICK then
			waiting = 0
			self:update()
		end
	end)
end

return BombService
