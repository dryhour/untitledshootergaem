-- Server side of the guns: owns ammo, checks every shot and deals the damage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunStats = require(Shared.GunStats)
local Ballistics = require(Shared.Ballistics)
local RackPose = require(Shared.RackPose)
local Networker = require(ReplicatedStorage.Packages.Networker)

local BombService = require(script.Parent.BombService)
local DeathService = require(script.Parent.DeathService)
local DamageService = require(script.Parent.DamageService)
local AbilityService = require(script.Parent.AbilityService)
local GrenadeService = require(script.Parent.GrenadeService)
local TeamService = require(script.Parent.TeamService)
local Roster = require(script.Parent.Parent.Modules.Roster)

local MAX_ORIGIN_DISTANCE = 8 -- how far from the head a shot may claim to start
-- How hard the killing shot knocks the body over, studs/second: this much, plus some for its damage
local KNOCK, KNOCK_PER_DAMAGE = 10, 0.15
local DRAW_SLACK = 0.12 -- seconds a shot may come before the gun is drawn: the network's doing
local state = {} -- [tool] = { nextShot, reloadId, readyAt }

local GunService = {
	networker = nil :: any, -- KnifeService sends its hitmarkers and blood through it too
	onHit = nil :: ((any, boolean, boolean) -> ())?, -- set by ReplayService: a shot hit someone, with a hitmarker
	onShot = nil :: ((any, Vector3) -> ())?, -- set by BotService: someone fired from there, for bots to hear
	onFire = nil :: ((any, Instance) -> ())?, -- set by ReplayService: someone fired this gun, for the kill cam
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
	-- its bolt or slide is pulled back first (RackPose)
	local function drawn()
		local takes = tool:GetAttribute("RackTime")
		if takes and state[tool] then
			state[tool].readyAt = os.clock() + takes - DRAW_SLACK
			tool:SetAttribute("DrawnAt", workspace:GetServerTimeNow())
		end
	end
	tool.Equipped:Connect(drawn)
	if tool.Parent and tool.Parent:FindFirstChildOfClass("Humanoid") then
		drawn()
	end
	tool.Unequipped:Connect(function()
		GunService:cancelReload(tool) -- when it is put away
	end)
	tool.Destroying:Connect(function()
		state[tool] = nil
	end)
end

-- The gun the player is holding, if they are alive.
local function equippedGun(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or not state[tool] then
		return nil
	end
	return tool, GunStats.of(tool), character
end

local function isVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6
end

-- Called by GunController.
function GunService.fire(self, player: Player, origin: Vector3, direction: Vector3)
	if not isVector(origin) or not isVector(direction) or math.abs(direction.Magnitude - 1) > 0.01 then
		return
	end
	local tool, cfg, character = equippedGun(player)
	if not tool then
		return
	end
	local st = state[tool]
	if tool:GetAttribute("Ammo") <= 0 or os.clock() < st.readyAt then
		return
	end
	if tool:GetAttribute("Reloading") then
		if not cfg.ShellTime then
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
	if st.nextShot > now + 0.05 + (burst - 1) * (each - (cfg.BurstInterval or 0)) then
		return
	end
	st.nextShot += each

	local head = character:FindFirstChild("Head")
	if not head or (origin - head.Position).Magnitude > MAX_ORIGIN_DISTANCE then
		return
	end

	BombService:stopUse(player) -- no defusing while shooting
	tool:SetAttribute("Ammo", tool:GetAttribute("Ammo") - 1)

	local shots = {} -- what others need to draw each bullet: see EffectsController.otherShot
	local hits = {} -- [humanoid] = what all the pellets did to them together
	for _, pellet in Ballistics.pellets(direction, cfg) do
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
			AbilityService:shot(hit.result.Instance, cfg.Damage.Body, player)
			GrenadeService:shootCover(hit.result.Instance, hit.result.Position, cfg.Damage.Body, player)
		end

		local last = path.hits[#path.hits] -- people stop bullets, so only the last can be one
		local result = last and last.result
		local humanoid = result and Ballistics.humanoidFromPart(result.Instance)
		local victim = humanoid and Roster.fromCharacter(humanoid.Parent)
		if result and humanoid and humanoid.Health > 0 and not TeamService:areTeammates(player, victim) then
			local zone = Ballistics.zone(result.Instance)
			local hit = hits[humanoid] or { damage = 0, seen = false, head = false, part = result.Instance, position = result.Position, normal = result.Normal, direction = pellet }
			hits[humanoid] = hit
			-- the marker is for shots that went straight to them: not through a wall, nor through smoke
			if #path.hits == 1 and not GrenadeService:smokeBetween(origin, result.Position) then
				hit.seen = true
			end
			hit.damage += cfg.Damage[zone] * Ballistics.falloff(last.distance, cfg) * last.kept
			if zone == "Head" then
				hit.head = true
				hit.position = result.Position
				hit.normal = result.Normal
			end
		end
	end
	for humanoid, hit in hits do
		local damage = math.round(hit.damage)
		DamageService:damage(humanoid, damage, player)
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
		self.networker:fireAll("wound", hit.part, hit.position, hit.normal) -- blood: only where it did damage
		if hit.seen then
			self.networker:fire(player, "hitConfirm", hit.head, humanoid.Health <= 0, hit.position)
			if self.onHit then
				self.onHit(player, hit.head, humanoid.Health <= 0) -- ReplayService: for the kill cam
			end
		end
	end

	if self.onShot then
		self.onShot(player, origin)
	end
	if self.onFire then
		self.onFire(player, tool)
	end
	-- Everyone else sees the tracers and hears the shot.
	self.networker:fireAllExcept(player, "shotFx", tool, shots)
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
	CollectionService:GetInstanceAddedSignal("Gun"):Connect(setup)
	for _, tool in CollectionService:GetTagged("Gun") do
		setup(tool)
	end

	self.networker = Networker.server.new("GunService", self, {
		self.fire,
		self.reload,
		self.aim,
	})
end

return GunService
