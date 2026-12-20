-- Draws smoke clouds: a solid ball, so nobody sees through it whatever their graphics settings, with
-- puffs of smoke over it to hide its edge. From inside, the whole view is smoke.
-- Bullets and people go straight through. GrenadeController passes on where they are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local Config = require(Shared:WaitForChild("GrenadeConfig"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))

local SmokeFog = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("SmokeFog"))

local COLOR = Color3.fromRGB(190, 194, 200)
local EDGE = 1 -- studs outside the cloud where the view starts to fill with smoke; full at its edge

local camera = workspace.CurrentCamera
local clouds: { [number]: Part } = {}
local hazes: { { position: Vector3, radius: number, ends: number } } = {} -- the smoke explosions leave (GrenadeController draws it)

local SmokeController = {}

local function puffs(): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Shape = Enum.ParticleEmitterShape.Sphere
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.Color = ColorSequence.new(COLOR)
	emitter.LightInfluence = 1
	emitter.Rate = 70
	emitter.Lifetime = NumberRange.new(2, 3)
	emitter.Speed = NumberRange.new(0.3, 1)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-15, 15)
	emitter.Size = NumberSequence.new(5, 8)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	return emitter
end

-- A grenade has gone off at `position`; its smoke has `seconds` left. Told twice of the same one, it
-- does nothing. `quiet`: without the pop, for one that went off a while ago.
function SmokeController.spawn(_self, id: number, position: Vector3, seconds: number, quiet: boolean?)
	if clouds[id] then
		return
	end
	local ball = Instance.new("Part")
	ball.Name = "Smoke"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.SmoothPlastic
	ball.Color = COLOR
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Size = Vector3.one
	ball.Position = position + Vector3.new(0, Config.SmokeRise, 0)
	local emitter = puffs()
	emitter.Parent = ball
	ball.Parent = workspace
	clouds[id] = ball

	local grow = TweenInfo.new(Config.SmokeGrowTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ball, grow, { Size = Vector3.one * Config.SmokeRadius * 2 }):Play()
	if not quiet then
		WorldSound.play("SmokePop", position, Config.BouncePitch, SoundConfig.SmokePop.Near, SoundConfig.SmokePop.Far)
	end

	task.delay(math.max(seconds - Config.SmokeFadeTime, 0), function()
		if clouds[id] ~= ball then
			return -- already blown away
		end
		emitter.Enabled = false
		TweenService:Create(ball, TweenInfo.new(Config.SmokeFadeTime), { Transparency = 1 }):Play()
		task.wait(Config.SmokeFadeTime)
		if clouds[id] == ball then
			clouds[id] = nil
		end
		task.wait(3) -- the last puffs
		ball:Destroy()
	end)
end

-- A blast blew this cloud away: it stops blocking sight at once and thins out fast.
function SmokeController.blow(_self, id: number)
	local ball = clouds[id]
	if not ball then
		return
	end
	clouds[id] = nil
	local emitter = ball:FindFirstChildOfClass("ParticleEmitter")
	if emitter then
		emitter.Enabled = false
		emitter.Speed = NumberRange.new(14, 22) -- the puffs fly apart
		emitter:Emit(30)
	end
	TweenService:Create(ball, TweenInfo.new(Config.SmokeBlowAway), { Transparency = 1 }):Play()
	task.delay(3, ball.Destroy, ball)
end

local function update()
	local thickest = 0
	for _, ball in clouds do
		local out = (camera.CFrame.Position - ball.Position).Magnitude - ball.Size.X / 2
		thickest = math.max(thickest, math.clamp(1 - out / EDGE, 0, 1) * (1 - ball.Transparency))
	end
	SmokeFog.set(thickest, COLOR)
end

-- Something blew up at `position`: until it thins out nothing is outlined through its smoke.
function SmokeController.haze(_self, position: Vector3, scale: number)
	table.insert(hazes, { position = position, radius = Config.BlastSmokeRadius * scale, ends = os.clock() + Config.BlastSmokeTime })
end

-- Whether smoke stands between `from` and `to` (the line passes through a ball of it).
function SmokeController.blocks(_self, from: Vector3, to: Vector3): boolean
	local line = to - from
	local length2 = line:Dot(line)
	local function through(middle: Vector3, radius: number): boolean
		local t = if length2 > 0 then math.clamp((middle - from):Dot(line) / length2, 0, 1) else 0
		return (from + line * t - middle).Magnitude < radius
	end
	for _, ball in clouds do
		if through(ball.Position, ball.Size.X / 2) then
			return true
		end
	end
	for i = #hazes, 1, -1 do
		local haze = hazes[i]
		if os.clock() > haze.ends then
			table.remove(hazes, i)
		elseif through(haze.position, haze.radius) then
			return true
		end
	end
	return false
end

-- A new round: the air is clear.
function SmokeController.clear(_self)
	table.clear(hazes)
	for _, ball in clouds do
		ball:Destroy()
	end
	table.clear(clouds)
end

function SmokeController.init(_self)
	RunService.PreRender:Connect(update)
end

return SmokeController
