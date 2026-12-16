-- Draws smoke clouds: a solid ball, so nobody sees through it whatever their graphics settings, with
-- puffs of smoke over it to hide its edge. From inside, the whole view is smoke.
-- Bullets and people go straight through. GrenadeController passes on where they are.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GrenadeConfig"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))

local COLOR = Color3.fromRGB(190, 194, 200)
local EDGE = 1 -- studs outside the cloud where the view starts to fill with smoke; full at its edge

local camera = workspace.CurrentCamera
local clouds: { [number]: Part } = {}
local fog: Frame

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
-- does nothing.
function SmokeController.spawn(_self, id: number, position: Vector3, seconds: number)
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
	WorldSound.play("SmokePop", position, Config.BouncePitch, 15, 120)

	task.delay(math.max(seconds - Config.SmokeFadeTime, 0), function()
		emitter.Enabled = false
		TweenService:Create(ball, TweenInfo.new(Config.SmokeFadeTime), { Transparency = 1 }):Play()
		task.wait(Config.SmokeFadeTime)
		clouds[id] = nil
		task.wait(3) -- the last puffs
		ball:Destroy()
	end)
end

local function update()
	local thickest = 0
	for _, ball in clouds do
		local out = (camera.CFrame.Position - ball.Position).Magnitude - ball.Size.X / 2
		thickest = math.max(thickest, math.clamp(1 - out / EDGE, 0, 1) * (1 - ball.Transparency))
	end
	fog.Visible = thickest > 0
	fog.BackgroundTransparency = 1 - thickest
end

function SmokeController.init(_self)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SmokeHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -2 -- behind the gun in hand
	fog = Instance.new("Frame")
	fog.Name = "Fog"
	fog.Size = UDim2.fromScale(1, 1)
	fog.BackgroundColor3 = COLOR
	fog.BorderSizePixel = 0
	fog.Visible = false
	fog.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	RunService.PreRender:Connect(update)
end

return SmokeController
