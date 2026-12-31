-- Server side of the guns: owns ammo, checks every shot and deals the damage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared.FLAGS)
local GunStats = require(Shared.GunStats)
local GrenadeConfig = require(Shared.GrenadeConfig)
local LauncherRound = require(Shared.LauncherRound)
local Bodies = require(Shared.Bodies)
local Held = require(Shared.Held)
local Ballistics = require(Shared.Ballistics)
local StimBoost = require(Shared.StimBoost)
local Passives = require(Shared.Passives)
local RackPose = require(Shared.RackPose)
local Networker = require(ReplicatedStorage.Packages.Networker)

local BombService = require(script.Parent.BombService)
local DeathService = require(script.Parent.DeathService)
local DamageService = require(script.Parent.DamageService)
local AbilityService = require(script.Parent.AbilityService)
local VisibilityService = require(script.Parent.VisibilityService)
local GrenadeService = require(script.Parent.GrenadeService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)
local CheatFlags = require(script.Parent.Parent.Modules.CheatFlags)
local SpreadCheck = require(script.Parent.Parent.Modules.SpreadCheck)
local TriggerCheck = require(script.Parent.Parent.Modules.TriggerCheck)

local MAX_ORIGIN_DISTANCE = 8 -- how far from the head a shot may claim to start
-- How hard the killing shot knocks the body over, studs/second: this much, plus some for its damage
local KNOCK, KNOCK_PER_DAMAGE = 10, 0.15
local DRAW_SLACK = 0.12 -- seconds a shot may come before the gun is drawn: the network's doing
local state = {} -- [tool] = { nextShot, reloadId, readyAt }

local GunService = {
	networker = nil :: any, -- KnifeService sends its hitmarkers and blood through it too
	onHit = nil :: ((any, boolean, boolean) -> ())?, -- set by ReplayService: a shot hit someone, with a hitmarker
	onShot = nil :: ((any, Vector3) -> ())?, -- set by BotService: someone fired from there, for bots to hear
	onFire = nil :: ((any, Instance, boolean?) -> ())?, -- set by ReplayService: someone fired this gun, for the kill cam
	onAimed = nil :: ((Player, Vector3, Vector3, number, number) -> ())?, -- set by CheatWatchService: a player's shot: where from, where
	-- they aimed, which shot of the pull it was and when that was pulled
}

function GunService.cancelReload(_self, tool: Tool)
	if state[tool] then
		state[tool].reloadId += 1
		tool:SetAttribute("Reloading", false)
	end
end

-- Whether a gun has only just been taken out and can't fire yet.
function GunService.isDrawing(_self, tool: Tool): boolean
	return RackPose.progress(tool) ~= nil
end

local function setup(tool)
	local cfg = GunStats.of(tool)
	if not cfg or state[tool] then
		return
	end
	state[tool] = { nextShot = 0, reloadId = 0, readyAt = 0 }
	-- one picked up off the ground still has what was in it
	tool:SetAttribute("Ammo", tool:GetAttribute("Ammo") or cfg.MagSize)
	tool:SetAttribute("Reserve", tool:GetAttribute("Reserve") or cfg.MagSize * cfg.Magazines) -- in rounds
	tool:SetAttribute("Reloading", false)
	tool.Destroying:Connect(function()
		state[tool] = nil
	end)
end

-- Taken out: its bolt or slide is pulled back first (RackPose).
local function drawn(tool: Tool)
	local takes = tool:GetAttribute("RackTime")
	if takes and state[tool] then
		state[tool].readyAt = os.clock() + takes - DRAW_SLACK
		tool:SetAttribute("DrawnAt", workspace:GetServerTimeNow())
	end
end

-- The gun the player is holding, if they are alive.
local function equippedGun(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local tool = Held.get(player)
	if not tool or not state[tool] then
		return nil
	end
	return tool, GunStats.of(tool), character
end

local function isVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6
end

-- Called by GunController: the trigger was pulled or let go.
function GunService.trigger(_self, player: Player, down: boolean, pull: number)
	TriggerCheck.trigger(player, down, pull)
end

local function refused(player: Player)
	if not Roster.isBot(player) then
		SpreadCheck.wasted(player)
	end
end

-- A gun with a Launcher (the Kastet) fires a small grenade, which goes off on the first thing it hits. Everyone else is shown
-- it flying; the shooter has it on their own screen already.
local function launch(self, player: Player, character: Model, origin: Vector3, direction: Vector3, cfg: any)
	local launcher = cfg.Launcher
	local round = LauncherRound.start(origin, direction, launcher)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			self.networker:fire(other, "roundFx", player.UserId, round.position, round.velocity, round.gravity)
		end
	end
	local over, hit, at = false, nil :: RaycastResult?, nil :: Vector3?
	repeat
		over, hit, at = LauncherRound.step(round, task.wait(), { character })
	until over
	if not hit or not at or not player.Parent or GrenadeService:isLocked(player) then
		return -- it flew off, they have left, or the next round's buy phase has begun
	end
	-- the hitmarker is for one that hits somebody itself, and not through smoke
	local humanoid = Ballistics.humanoidFromPart(hit.Instance)
	local victim = humanoid and Roster.fromCharacter(humanoid.Parent)
	local marked = humanoid ~= nil
		and humanoid.Health > 0
		and not TeamService:areTeammates(player, victim)
		and (Passives.has(player, "SmokeSight") or not GrenadeService:smokeBetween(origin, hit.Position))
	if AbilityService:shot(hit.Instance, cfg.Damage.Body, player, {}) then
		self.networker:fire(player, "hitConfirm", false, false, hit.Position)
	end
	GrenadeService:explodeAt(at, player, launcher.Damage / GrenadeConfig.Damage, cfg.DisplayName, launcher.Reach, launcher.BreakRadius)
	if humanoid and marked then
		local killed = humanoid.Health <= 0
		self.networker:fire(player, "hitConfirm", false, killed, hit.Position)
		if self.onHit then
			self.onHit(player, false, killed)
		end
	end
end

-- Called by GunController, with where the camera points and how much spread the shot had (GunSpread), which pull of
-- the trigger it is from and the number of the shot. BotService calls it too, with just the way the bullet goes.
function GunService.fire(self, player: Player, origin: Vector3, aim: Vector3, spread: number?, pull: number?, shotNumber: number?)
	local bot = Roster.isBot(player)
	local roll, skipped = 0, nil :: string?
	if not bot then
		roll, skipped = SpreadCheck.count(player, shotNumber) -- every one, or we lose count
	end
	if not isVector(origin) or not isVector(aim) or math.abs(aim.Magnitude - 1) > 0.01 then
		refused(player)
		return
	end
	local tool, cfg, character = equippedGun(player)
	if not tool then
		refused(player)
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:GetAttribute("Frozen") then -- before a deathmatch begins (DeathmatchService)
		refused(player)
		return
	end
	local nth: number?, pulledAt = nil, 0
	if not bot then
		nth, pulledAt = TriggerCheck.shot(player, cfg, pull)
		if not nth then
			CheatFlags.raise(player, "fake shot", `with the {cfg.DisplayName}`)
			if FLAGS.BLOCK_FAKE_SHOTS then
				return
			end
		elseif skipped then
			CheatFlags.raise(player, "skipped roll", skipped)
		end
	end
	local st = state[tool]
	if tool:GetAttribute("Ammo") <= 0 or os.clock() < st.readyAt or (cfg.Launcher and GrenadeService:isLocked(player)) then
		refused(player)
		return
	end
	if tool:GetAttribute("Reloading") then
		if not cfg.ShellTime then
			refused(player)
			return
		end
		-- loading shell by shell can be cut short to shoot
		st.reloadId += 1
		tool:SetAttribute("Reloading", false)
	end

	-- Fire rate: a small burst allowance absorbs network jitter, nothing more.
	local now = os.clock()
	st.nextShot = math.max(st.nextShot, now - 0.25)
	-- a burst gun's rounds come close together, then pause; on average they are `each` apart
	local burst = cfg.Burst or 1
	local each = (cfg.FireInterval + (burst - 1) * (cfg.BurstInterval or 0)) / burst
	each /= StimBoost.fire(character:FindFirstChild("HumanoidRootPart") :: BasePart?, 0.4)
	if st.nextShot > now + 0.05 + (burst - 1) * (each - (cfg.BurstInterval or 0)) then
		refused(player)
		return
	end
	st.nextShot += each

	local head = character:FindFirstChild("Head")
	if not head or (origin - head.Position).Magnitude > MAX_ORIGIN_DISTANCE then
		refused(player)
		return
	end

	local direction = if bot then aim else SpreadCheck.direction(player, cfg, aim, spread, roll)
	if nth and self.onAimed then
		self.onAimed(player, origin, aim, nth, pulledAt)
	end

	BombService:stopUse(player) -- no defusing while shooting
	DamageService.attack(character)
	tool:SetAttribute("Ammo", tool:GetAttribute("Ammo") - 1)

	local shots = {} -- what others need to draw each bullet: see EffectsController.otherShot
	local hits = {} -- [humanoid] = what all the pellets did to them together
	if cfg.Launcher then
		task.spawn(launch, self, player, character, origin, direction, cfg)
	end
	for _, pellet in if cfg.Launcher then {} else Ballistics.pellets(direction, cfg) do
		local path = Ballistics.trace(origin, pellet, cfg, { character })
		local shot = { path.finish }
		for _, hit in path.hits do
			table.insert(shot, hit.result.Position)
			table.insert(shot, hit.result.Normal)
		end
		for _, exit in path.exits do
			table.insert(shot, exit.Position)
			table.insert(shot, exit.Normal)
		end
		table.insert(shots, shot)

		for _, hit in path.hits do -- drones and cameras can be shot
			if AbilityService:shot(hit.result.Instance, cfg.Damage.Body, player, shots) then
				self.networker:fire(player, "hitConfirm", false, false, hit.result.Position) -- the Airstrike's jet
			end
			GrenadeService:shootCover(hit.result.Instance, hit.result.Position, cfg.Damage.Body, player)
		end

		for _, struck in path.hits do -- everyone it went through
			local result = struck.result
			local humanoid = Ballistics.humanoidFromPart(result.Instance)
			local victim = humanoid and Roster.fromCharacter(humanoid.Parent)
			if not humanoid or humanoid.Health <= 0 or TeamService:areTeammates(player, victim) then
				continue
			end
			local zone = Ballistics.zone(result.Instance)
			local hit = hits[humanoid] or { damage = 0, zones = { Head = 0, Body = 0, Legs = 0 }, seen = false, head = false, part = result.Instance, position = result.Position, normal = result.Normal, direction = pellet }
			hits[humanoid] = hit
			-- the marker is for shots that went straight to them: not through a wall, nor through smoke
			if not struck.walled and (Passives.has(player, "SmokeSight") or not GrenadeService:smokeBetween(origin, result.Position)) then
				hit.seen = true
			end
			hit.damage += cfg.Damage[zone] * Ballistics.falloff(struck.distance, cfg) * struck.kept
			hit.zones[zone] += 1
			if zone == "Head" then
				hit.head = true
				hit.position = result.Position
				hit.normal = result.Normal
			end
		end
	end
	local markers = {} -- hitmarkers for the shooter
	for humanoid, hit in hits do
		local damage = math.round(hit.damage)
		DamageService:damage(humanoid, damage, player, {
			weapon = cfg.DisplayName,
			gun = tool:GetAttribute("GunType"),
			source = "GUN",
			head = hit.zones.Head,
			body = hit.zones.Body,
			legs = hit.zones.Legs,
		})
		DamageService:hurt(humanoid, origin, true)
		if humanoid.Health <= 0 and humanoid.Parent then
			local knock = KNOCK + KNOCK_PER_DAMAGE * math.min(damage, 150)
			DeathService:die(humanoid.Parent, hit.part, hit.direction * knock, nil, {
				killer = player,
				weapon = cfg.DisplayName,
				head = hit.head,
			})
			if hit.head then
				self.networker:fire(player, "headshotKill")
			end
		end
		self.networker:fireAll("wound", Bodies.partRef(hit.part), hit.position, hit.normal) -- blood: only where it did damage
		if hit.seen then
			table.insert(markers, { head = hit.head, killed = humanoid.Health <= 0, position = hit.position })
		end
	end
	-- one shot can hit several people: each marker takes the last one's place, so the kills come last
	table.sort(markers, function(a, b)
		return not a.killed and b.killed
	end)
	for _, marker in markers do
		self.networker:fire(player, "hitConfirm", marker.head, marker.killed, marker.position)
		if self.onHit then
			self.onHit(player, marker.head, marker.killed) -- ReplayService: for the kill cam
		end
	end

	if self.onShot then
		self.onShot(player, origin)
	end
	if self.onFire then
		self.onFire(player, tool)
	end
	-- Everyone else shown them sees the tracers and hears the shot, from the copy of the gun in their puppet's hand
	-- (Shared/Held, Shared/Bodies); the rest only hear it, from where it was fired (the gun's attributes say how)
	local heard: { [string]: any }? = nil
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		elseif VisibilityService:sees(other, player.UserId) then
			self.networker:fire(other, "shotFx", player.UserId, shots)
		else
			heard = heard or tool:GetAttributes()
			self.networker:fire(other, "heardShot", origin, heard)
		end
	end
end

-- Puts shells in one at a time until the gun is full, the reserve is empty or something cancels it.
local function loadShells(tool, cfg, st, id)
	task.wait(cfg.ShellStart)
	while true do
		task.wait(cfg.ShellTime)
		if state[tool] ~= st or st.reloadId ~= id then
			return -- cancelled
		end
		local ammo, reserve = tool:GetAttribute("Ammo") + 1, tool:GetAttribute("Reserve") - 1
		tool:SetAttribute("Ammo", ammo)
		tool:SetAttribute("Reserve", reserve)
		if ammo >= cfg.MagSize or reserve <= 0 then
			tool:SetAttribute("Reloading", false)
			return
		end
	end
end

-- Called by GunController.
function GunService.reload(_self, player: Player)
	local tool, cfg = equippedGun(player)
	if not tool or tool:GetAttribute("Reloading") then
		return
	end
	if tool:GetAttribute("Ammo") >= cfg.MagSize or tool:GetAttribute("Reserve") <= 0 then
		return
	end
	local st = state[tool]
	if os.clock() < st.readyAt then
		return
	end
	st.reloadId += 1
	local id = st.reloadId
	tool:SetAttribute("Reloading", true)
	if cfg.ShellTime then
		task.spawn(loadShells, tool, cfg, st, id)
		return
	end
	task.delay(cfg.ReloadTime, function()
		if state[tool] ~= st or st.reloadId ~= id then
			return -- cancelled
		end
		local ammo, reserve = tool:GetAttribute("Ammo"), tool:GetAttribute("Reserve")
		local moved = math.min(cfg.MagSize - ammo, reserve)
		tool:SetAttribute("Ammo", ammo + moved)
		tool:SetAttribute("Reserve", reserve - moved)
		tool:SetAttribute("Reloading", false)
	end)
end

-- The client says when it starts and stops aiming down sights, so people watching it can see the same.
function GunService.aim(_self, player: Player, aiming: boolean)
	local character = player.Character
	if character and type(aiming) == "boolean" then
		character:SetAttribute("Aiming", aiming)
	end
end

function GunService.init(self)
	SpreadCheck.start()
	Players.PlayerRemoving:Connect(function(player)
		SpreadCheck.forget(player)
		TriggerCheck.forget(player)
	end)
	CollectionService:GetInstanceAddedSignal("Gun"):Connect(setup)
	for _, tool in CollectionService:GetTagged("Gun") do
		setup(tool)
	end
	Held.onChanged(function(_who, tool, was)
		if was and state[was] then
			GunService:cancelReload(was) -- put away
		end
		if tool and state[tool] then
			drawn(tool)
		end
	end)

	self.networker = Networker.server.new("GunService", self, {
		self.fire,
		self.trigger,
		self.reload,
		self.aim,
	})
end

return GunService
