-- Player side of the guns: first-person gun model, firing, recoil, aiming down sights and the HUD.
-- The server (GunServer) decides what actually got hit; this script makes it feel instant.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Shooter = ReplicatedStorage:WaitForChild("Shooter")
local Config = require(Shooter:WaitForChild("GunConfig"))
local Ballistics = require(Shooter:WaitForChild("Ballistics"))
local Remotes = Shooter:WaitForChild("Remotes")
local context = Shooter:WaitForChild("Inputs"):WaitForChild("GunContext")
local fireAction = context:WaitForChild("Fire")
local aimAction = context:WaitForChild("Aim")
local reloadAction = context:WaitForChild("Reload")

local BASE_FOV = 70
local BASE_WALK_SPEED = 16
local rng = Random.new()

-- The gun in hand: { tool, cfg, model, muzzle, flash, light, fireSound, reloadSound, conns, ammo, reloading, reloadStart }
local gun = nil
local character, humanoid, rootPart = nil, nil, nil

local firing, aiming = false, false
local nextShot, lastShotTime, shotIndex = 0, 0, 0
local aimAlpha, equipAlpha, reloadAlpha = 0, 0, 0
local recoilPending, recoilApplied = Vector2.zero, Vector2.zero -- degrees: X right, Y up
local kick = 0 -- gun model punch back
local bobTime = 0
local sway = Vector2.zero

---------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ShooterHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function bar(parent, width, height, color)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, height)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.5
	stroke.Parent = f
	return f
end

local function centered(name)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(0, 0)
	f.Parent = gui
	return f
end

-- Crosshair: four lines that open up with the current spread.
local crosshair = centered("Crosshair")
local WHITE = Color3.new(1, 1, 1)
local crossLines = {
	{ bar(crosshair, 2, 8, WHITE), Vector2.new(0, -1) },
	{ bar(crosshair, 2, 8, WHITE), Vector2.new(0, 1) },
	{ bar(crosshair, 8, 2, WHITE), Vector2.new(-1, 0) },
	{ bar(crosshair, 8, 2, WHITE), Vector2.new(1, 0) },
}

-- Hit marker: an X that flashes when the server confirms a hit.
local hitmarker = centered("Hitmarker")
hitmarker.Rotation = 45
hitmarker.Visible = false
local hitLines = {}
for _, dir in { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } do
	local line = bar(hitmarker, dir.X == 0 and 2 or 9, dir.X == 0 and 9 or 2, WHITE)
	line.Position = UDim2.fromOffset(dir.X * 10, dir.Y * 10)
	table.insert(hitLines, line)
end
local hitmarkerUntil = 0

local function label(name, textSize, offsetY)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(1, 1)
	l.Position = UDim2.new(1, -48, 1, offsetY)
	l.Size = UDim2.fromOffset(320, textSize + 8)
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize
	l.TextColor3 = WHITE
	l.TextStrokeTransparency = 0.5
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.Text = ""
	l.Parent = gui
	return l
end
local ammoLabel = label("Ammo", 44, -40)
local statusLabel = label("Status", 18, -96)

local function showDamage(position, damage, isHead)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Adornee = anchor
	board.AlwaysOnTop = true
	board.Size = UDim2.fromOffset(90, 30)
	board.StudsOffset = Vector3.new(rng:NextNumber(-0.6, 0.6), 0.5, 0)
	board.Parent = gui
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextSize = isHead and 24 or 18
	text.TextColor3 = isHead and Color3.fromRGB(255, 80, 70) or WHITE
	text.TextStrokeTransparency = 0.4
	text.Text = tostring(damage)
	text.Parent = board
	task.spawn(function()
		local start = os.clock()
		while os.clock() - start < 0.6 do
			local dt = RunService.RenderStepped:Wait()
			board.StudsOffset += Vector3.new(0, dt * 2.5, 0)
			text.TextTransparency = math.clamp((os.clock() - start - 0.3) / 0.3, 0, 1)
		end
		board:Destroy()
		anchor:Destroy()
	end)
end

---------------------------------------------------------------------
-- Effects
---------------------------------------------------------------------
local function fxPart(size, color, transparency)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	return p
end

local function tracer(from, to)
	local length = (to - from).Magnitude
	if length < 3 then
		return
	end
	local p = fxPart(Vector3.new(0.04, 0.04, length), Color3.fromRGB(255, 225, 160), 0.45)
	p.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	p.Parent = camera
	Debris:AddItem(p, 0.05)
end

local function impact(result)
	if Ballistics.humanoidFromPart(result.Instance) then
		return -- no bullet holes in people
	end
	local hole = fxPart(Vector3.new(0.18, 0.18, 0.04), Color3.fromRGB(25, 25, 25), 0)
	hole.Material = Enum.Material.SmoothPlastic
	hole.CFrame = CFrame.lookAt(result.Position + result.Normal * 0.02, result.Position + result.Normal)
	hole.Parent = camera
	Debris:AddItem(hole, 6)
	local spark = fxPart(Vector3.new(0.3, 0.3, 0.3), Color3.fromRGB(255, 210, 120), 0.2)
	spark.Shape = Enum.PartType.Ball
	spark.Position = result.Position
	spark.Parent = camera
	Debris:AddItem(spark, 0.04)
end

---------------------------------------------------------------------
-- Equip / unequip
---------------------------------------------------------------------
local function syncAmmo()
	if gun then
		gun.ammo = gun.tool:GetAttribute("Ammo") or gun.cfg.MagSize
	end
end

local function unequip()
	if not gun then
		return
	end
	for _, conn in gun.conns do
		conn:Disconnect()
	end
	gun.model:Destroy()
	gun = nil
	firing, aiming = false, false
	aimAlpha, equipAlpha, reloadAlpha, kick = 0, 0, 0, 0
	recoilPending, recoilApplied = Vector2.zero, Vector2.zero
	context.Enabled = false
	gui.Enabled = false
	camera.FieldOfView = BASE_FOV
	UserInputService.MouseIconEnabled = true
	UserInputService.MouseDeltaSensitivity = 1
	if humanoid then
		humanoid.WalkSpeed = BASE_WALK_SPEED
	end
end

-- A copy of the gun's parts that follows the camera. The real tool stays in the
-- character's hand for other players; first person hides it for us.
local function buildViewmodel(tool)
	local model = Instance.new("Model")
	model.Name = "Viewmodel"
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			for _, d in copy:GetDescendants() do
				if d:IsA("WeldConstraint") or d:IsA("Sound") or d:IsA("TouchTransmitter") then
					d:Destroy()
				end
			end
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false
			copy.CanTouch = false
			copy.CastShadow = false
			copy.Parent = model
		end
	end
	local body = model:FindFirstChild("gun")
	body.PivotOffset = body.Sight.CFrame -- the model is positioned by its rear sight
	model.PrimaryPart = body
	return model, body
end

local function equip(tool)
	unequip()
	local cfg = Config[tool:GetAttribute("GunType")]
	if not cfg or not tool:FindFirstChild("gun") then
		return
	end
	local model, body = buildViewmodel(tool)

	local flash = fxPart(Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(255, 200, 90), 1)
	flash.Shape = Enum.PartType.Ball
	flash.Parent = model
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 190, 110)
	light.Range = 14
	light.Brightness = 3
	light.Enabled = false
	light.Parent = body.Muzzle

	local handle = tool:FindFirstChild("Handle")
	local function sound(name)
		local source = handle and handle:FindFirstChild(name)
		if not source then
			return nil
		end
		local s = source:Clone()
		s.Parent = model
		return s
	end

	gun = {
		tool = tool,
		cfg = cfg,
		model = model,
		muzzle = body.Muzzle,
		flash = flash,
		light = light,
		flashUntil = 0,
		fireSound = sound("FireSound"),
		reloadSound = sound("load"),
		conns = {},
		ammo = 0,
		reloading = false,
		reloadStart = 0,
	}
	syncAmmo()
	table.insert(gun.conns, tool:GetAttributeChangedSignal("Reloading"):Connect(function()
		if gun and not tool:GetAttribute("Reloading") then
			gun.reloading = false
			syncAmmo()
		end
	end))
	table.insert(gun.conns, tool:GetAttributeChangedSignal("Ammo"):Connect(function()
		-- trust our own count mid-spray; take the server's once things are quiet
		if gun and os.clock() - lastShotTime > 0.5 then
			syncAmmo()
		end
	end))

	model.Parent = camera
	context.Enabled = true
	gui.Enabled = true
	UserInputService.MouseIconEnabled = false
	statusLabel.Text = cfg.DisplayName
end

---------------------------------------------------------------------
-- Shooting
---------------------------------------------------------------------
local function currentSpread()
	local cfg = gun.cfg
	local spread = cfg.HipSpread + (cfg.AimSpread - cfg.HipSpread) * aimAlpha
	if rootPart then
		local v = rootPart.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		spread += cfg.MoveSpread * math.clamp(speed / BASE_WALK_SPEED, 0, 1) * (1 - 0.5 * aimAlpha)
	end
	if humanoid and humanoid.FloorMaterial == Enum.Material.Air then
		spread += cfg.JumpSpread
	end
	spread += math.min(shotIndex * cfg.HipBloomPerShot, cfg.HipBloomMax) * (1 - aimAlpha)
	return spread
end

local function requestReload()
	if not gun or gun.reloading then
		return
	end
	if gun.ammo >= gun.cfg.MagSize or (gun.tool:GetAttribute("Reserve") or 0) <= 0 then
		return
	end
	gun.reloading = true
	gun.reloadStart = os.clock()
	Remotes.Reload:FireServer()
	if gun.reloadSound then
		SoundService:PlayLocalSound(gun.reloadSound)
	end
end

local function fireShot(now)
	local cfg = gun.cfg
	if now - lastShotTime > cfg.Recoil.ResetTime then
		shotIndex = 0
	end

	local cf = camera.CFrame
	local radius = math.tan(math.rad(currentSpread())) * math.sqrt(rng:NextNumber())
	local angle = rng:NextNumber() * math.pi * 2
	local direction = (cf.LookVector + cf.RightVector * math.cos(angle) * radius + cf.UpVector * math.sin(angle) * radius).Unit
	local origin = cf.Position

	gun.ammo -= 1
	shotIndex += 1
	lastShotTime = now
	Remotes.Fire:FireServer(origin, direction)

	-- what we see right away
	local result = Ballistics.cast(origin, direction, cfg.Range, { character })
	tracer(gun.muzzle.WorldPosition, result and result.Position or origin + direction * cfg.Range)
	if result then
		impact(result)
	end
	gun.flashUntil = now + 0.035
	gun.flash.Size = Vector3.one * rng:NextNumber(0.35, 0.6)
	if gun.fireSound then
		SoundService:PlayLocalSound(gun.fireSound)
	end

	-- recoil: strong first shots that settle, with a side-to-side drift
	local r = cfg.Recoil
	local vertical = math.max(r.VerticalMin, r.Vertical - (shotIndex - 1) * r.VerticalDecay)
	local horizontal = math.sin(shotIndex * r.HorizontalFreq) * r.Horizontal + rng:NextNumber(-r.HorizontalRandom, r.HorizontalRandom)
	local multiplier = r.HipMultiplier + (r.AimMultiplier - r.HipMultiplier) * aimAlpha
	recoilPending += Vector2.new(horizontal, vertical) * multiplier
	kick += 1 - 0.5 * aimAlpha
end

fireAction.Pressed:Connect(function()
	if not gun then
		return
	end
	firing = true
	nextShot = math.max(nextShot, os.clock())
	if gun.ammo <= 0 then
		requestReload()
	end
end)
fireAction.Released:Connect(function()
	firing = false
end)
aimAction.Pressed:Connect(function()
	aiming = true
end)
aimAction.Released:Connect(function()
	aiming = false
end)
reloadAction.Pressed:Connect(requestReload)

Remotes.HitConfirm.OnClientEvent:Connect(function(damage, isHead, killed, position)
	hitmarkerUntil = os.clock() + (killed and 0.3 or 0.12)
	local color = (killed or isHead) and Color3.fromRGB(255, 80, 70) or WHITE
	for _, line in hitLines do
		line.BackgroundColor3 = color
	end
	showDamage(position, damage, isHead)
end)

-- Other players' shots.
Remotes.ShotFx.OnClientEvent:Connect(function(tool, hitPosition)
	local body = tool and tool:FindFirstChild("gun")
	local muzzle = body and body:FindFirstChild("Muzzle")
	if not muzzle then
		return
	end
	tracer(muzzle.WorldPosition, hitPosition)
	local source = tool:FindFirstChild("Handle") and tool.Handle:FindFirstChild("FireSound")
	if source then
		local s = source:Clone()
		s.Parent = tool.Handle
		s:Play()
		Debris:AddItem(s, 2)
	end
end)

---------------------------------------------------------------------
-- Every frame, right after the camera has moved
---------------------------------------------------------------------
local function approach(value, target, dt, time)
	return value + (target - value) * (1 - math.exp(-dt * 4 / time))
end

RunService:BindToRenderStep("GunClient", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not gun then
		return
	end
	local cfg = gun.cfg
	local now = os.clock()

	-- a reload the server never answered must not lock the gun
	if gun.reloading and now - gun.reloadStart > cfg.ReloadTime + 1.5 then
		gun.reloading = false
		syncAmmo()
	end

	-- automatic fire, independent of frame rate
	while firing and not gun.reloading and now >= nextShot do
		if gun.ammo <= 0 then
			requestReload()
			break
		end
		fireShot(now)
		nextShot = math.max(nextShot, now - dt) + cfg.FireInterval
	end

	-- aim down sights
	local wantAim = aiming and not gun.reloading
	aimAlpha = approach(aimAlpha, wantAim and 1 or 0, dt, cfg.AimTime)
	equipAlpha = approach(equipAlpha, 1, dt, 0.25)
	reloadAlpha = approach(reloadAlpha, gun.reloading and 1 or 0, dt, 0.25)
	camera.FieldOfView = BASE_FOV + (cfg.AimFov - BASE_FOV) * aimAlpha
	UserInputService.MouseDeltaSensitivity = 1 + (cfg.AimSensitivity - 1) * aimAlpha
	if humanoid then
		humanoid.WalkSpeed = wantAim and cfg.AimWalkSpeed or BASE_WALK_SPEED
	end

	-- recoil: feed the kick into the camera, then ease back once firing stops
	local r = cfg.Recoil
	local step = recoilPending * math.min(1, dt * r.KickSpeed)
	recoilPending -= step
	recoilApplied += step
	local delta = step
	if now - lastShotTime > r.RecoverDelay then
		local back = recoilApplied * math.min(1, dt * r.RecoverSpeed)
		recoilApplied -= back
		delta -= back
	end
	if delta.Magnitude > 1e-5 then
		camera.CFrame *= CFrame.Angles(math.rad(delta.Y), -math.rad(delta.X), 0)
	end

	-- gun model: hip <-> sights, plus sway, bob, kick, reload dip and equip raise
	local mouse = UserInputService:GetMouseDelta()
	sway = sway:Lerp(Vector2.new(math.clamp(mouse.X, -40, 40), math.clamp(mouse.Y, -40, 40)), math.min(1, dt * 10))
	local speed = 0
	if rootPart then
		local v = rootPart.AssemblyLinearVelocity
		speed = Vector3.new(v.X, 0, v.Z).Magnitude
	end
	bobTime += dt * speed * 0.55
	local loose = 1 - 0.8 * aimAlpha -- everything is steadier on the sights
	local bobAmount = math.clamp(speed / BASE_WALK_SPEED, 0, 1) * loose
	kick *= math.exp(-dt * 16)

	local offset = cfg.HipOffset:Lerp(cfg.AimOffset, aimAlpha)
	local motion = CFrame.new(math.sin(bobTime) * 0.035 * bobAmount, math.abs(math.cos(bobTime)) * -0.03 * bobAmount, 0)
		* CFrame.Angles(math.rad(-sway.Y * 0.05 * loose), math.rad(-sway.X * 0.05 * loose), 0)
		* CFrame.new(0, 0, kick * 0.09)
		* CFrame.Angles(math.rad(kick * 1.1), 0, 0)
	local lowered = (1 - equipAlpha) + reloadAlpha * 0.7
	local dip = CFrame.new(0, -0.55 * lowered, 0) * CFrame.Angles(math.rad(-28 * lowered), 0, math.rad(18 * reloadAlpha))
	gun.model:PivotTo(camera.CFrame * offset * dip * motion)

	local flashing = now < gun.flashUntil
	gun.flash.Position = gun.muzzle.WorldPosition
	gun.flash.Transparency = flashing and 0.25 or 1
	gun.light.Enabled = flashing

	-- HUD
	local gap = 4 + math.tan(math.rad(currentSpread())) / math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.Y / 2
	for _, entry in crossLines do
		entry[1].Position = UDim2.fromOffset(entry[2].X * (gap + 4), entry[2].Y * (gap + 4))
		entry[1].BackgroundTransparency = aimAlpha
		entry[1].UIStroke.Transparency = 0.5 + 0.5 * aimAlpha
	end
	hitmarker.Visible = now < hitmarkerUntil
	ammoLabel.Text = `{gun.ammo} / {gun.tool:GetAttribute("Reserve") or 0}`
	ammoLabel.TextColor3 = gun.ammo <= cfg.MagSize * 0.25 and Color3.fromRGB(255, 90, 80) or WHITE
	statusLabel.Text = gun.reloading and "RELOADING" or cfg.DisplayName
end)

---------------------------------------------------------------------
-- Character lifecycle
---------------------------------------------------------------------
local function isGun(instance)
	return instance:IsA("Tool") and CollectionService:HasTag(instance, "Gun")
end

local function onCharacter(newCharacter)
	unequip()
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid")
	rootPart = newCharacter:WaitForChild("HumanoidRootPart")
	newCharacter.ChildAdded:Connect(function(child)
		if isGun(child) then
			equip(child)
		end
	end)
	newCharacter.ChildRemoved:Connect(function(child)
		if gun and child == gun.tool then
			unequip()
		end
	end)
	humanoid.Died:Connect(unequip)
	for _, child in newCharacter:GetChildren() do
		if isGun(child) then
			equip(child)
		end
	end
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end
