-- Server side of the guns: owns ammo, checks every shot and deals the damage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shooter = ReplicatedStorage:WaitForChild("Shooter")
local Config = require(Shooter.GunConfig)
local Ballistics = require(Shooter.Ballistics)
local Remotes = Shooter.Remotes

local MAX_ORIGIN_DISTANCE = 8 -- how far from the head a shot may claim to start
local state = {} -- [tool] = { nextShot, reloadId }

local function setup(tool)
	local cfg = Config[tool:GetAttribute("GunType")]
	if not cfg or state[tool] then
		return
	end
	state[tool] = { nextShot = 0, reloadId = 0 }
	tool:SetAttribute("Ammo", cfg.MagSize)
	tool:SetAttribute("Reserve", cfg.Reserve)
	tool:SetAttribute("Reloading", false)
	tool.Unequipped:Connect(function()
		-- putting the gun away cancels a reload
		state[tool].reloadId += 1
		tool:SetAttribute("Reloading", false)
	end)
	tool.Destroying:Connect(function()
		state[tool] = nil
	end)
end

CollectionService:GetInstanceAddedSignal("Gun"):Connect(setup)
for _, tool in CollectionService:GetTagged("Gun") do
	setup(tool)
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
	return tool, Config[tool:GetAttribute("GunType")], character
end

local function isVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6
end

Remotes.Fire.OnServerEvent:Connect(function(player, origin, direction)
	if not isVector(origin) or not isVector(direction) or math.abs(direction.Magnitude - 1) > 0.01 then
		return
	end
	local tool, cfg, character = equippedGun(player)
	if not tool then
		return
	end
	local st = state[tool]
	if tool:GetAttribute("Reloading") or tool:GetAttribute("Ammo") <= 0 then
		return
	end

	-- Fire rate: a small burst allowance absorbs network jitter, nothing more.
	local now = os.clock()
	st.nextShot = math.max(st.nextShot, now - 0.25)
	if st.nextShot > now + 0.05 then
		return
	end
	st.nextShot += cfg.FireInterval

	local head = character:FindFirstChild("Head")
	if not head or (origin - head.Position).Magnitude > MAX_ORIGIN_DISTANCE then
		return
	end

	tool:SetAttribute("Ammo", tool:GetAttribute("Ammo") - 1)

	local result = Ballistics.cast(origin, direction, cfg.Range, { character })
	local hitPosition = result and result.Position or origin + direction * cfg.Range

	if result then
		local humanoid = Ballistics.humanoidFromPart(result.Instance)
		if humanoid and humanoid.Health > 0 then
			local zone = Ballistics.zone(result.Instance)
			local damage = cfg.Damage
			if zone == "Head" then
				damage *= cfg.HeadMultiplier
			elseif zone == "Limb" then
				damage *= cfg.LimbMultiplier
			end
			damage = math.floor(damage + 0.5)
			humanoid:TakeDamage(damage)
			Remotes.HitConfirm:FireClient(player, damage, zone == "Head", humanoid.Health <= 0, hitPosition)
		end
	end

	-- Everyone else sees the tracer and hears the shot.
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.ShotFx:FireClient(other, tool, hitPosition)
		end
	end
end)

Remotes.Reload.OnServerEvent:Connect(function(player)
	local tool, cfg = equippedGun(player)
	if not tool or tool:GetAttribute("Reloading") then
		return
	end
	if tool:GetAttribute("Ammo") >= cfg.MagSize or tool:GetAttribute("Reserve") <= 0 then
		return
	end
	local st = state[tool]
	st.reloadId += 1
	local id = st.reloadId
	tool:SetAttribute("Reloading", true)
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
end)
