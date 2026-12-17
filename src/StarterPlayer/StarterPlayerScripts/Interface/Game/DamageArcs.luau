-- When you are hurt, an arc on a circle around the crosshair points toward where it came from.
-- It stays pointing there as you turn, and fades away.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local GunSounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GunSounds"))

local camera = workspace.CurrentCamera

local RADIUS = 110 -- pixels from the middle of the screen
local ARC = 56 -- degrees of the circle each arc covers
local SEGMENTS = 15
local THICKNESS = 9 -- in the middle; the ends taper
local LIFETIME, FADE = 2, 0.7 -- seconds shown, the last FADE of them fading out
local COLOR = Color3.fromRGB(235, 40, 40)

local gui: ScreenGui
local arcs: { { from: Vector3, frame: Frame, bars: { Frame }, age: number } } = {}

local lastFrom: Vector3? = nil -- where we were last hurt from
local lastAt = -math.huge -- and when (os.clock)

local PAIN_EVERY = 0.35 -- a burst of hits is one grunt
local lastPain = 0

local DamageArcs = {}

local function build(): (Frame, { Frame })
	local holder = Instance.new("Frame") -- turning this swings the arc round the middle of the screen
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(0, 0)
	local bars = {}
	local step = ARC / (SEGMENTS - 1)
	for i = 0, SEGMENTS - 1 do
		local angle = -ARC / 2 + step * i
		local taper = 1 - 0.75 * math.abs(angle / (ARC / 2))
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromOffset(math.sin(math.rad(angle)) * RADIUS, -math.cos(math.rad(angle)) * RADIUS)
		bar.Size = UDim2.fromOffset(math.ceil(math.rad(step) * RADIUS) + 1, math.max(math.round(THICKNESS * taper), 2))
		bar.Rotation = angle
		bar.BackgroundColor3 = COLOR
		bar.BorderSizePixel = 0
		bar.Parent = holder
		table.insert(bars, bar)
	end
	holder.Parent = gui
	return holder, bars
end

-- Degrees clockwise from straight ahead to `position`, going by which way the camera faces.
local function bearing(position: Vector3): number
	local right = camera.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	local ahead = Vector3.yAxis:Cross(right)
	local to = position - camera.CFrame.Position
	return math.deg(math.atan2(to:Dot(right), to:Dot(ahead)))
end

-- Called by DamageService.
function DamageArcs.hurt(_self, from: Vector3, bullet: boolean?)
	lastFrom, lastAt = from, os.clock()
	if bullet and os.clock() - lastPain >= PAIN_EVERY then
		lastPain = os.clock()
		GunSounds.playPain()
	end
	local frame, bars = build()
	frame.Rotation = bearing(from)
	table.insert(arcs, { from = from, frame = frame, bars = bars, age = 0 })
end

-- Where the damage came from, if we were hurt just now.
function DamageArcs.lastHurtFrom(_self): Vector3?
	return if os.clock() - lastAt < 1 then lastFrom else nil
end

local function update(dt: number)
	for i = #arcs, 1, -1 do
		local arc = arcs[i]
		arc.age += dt
		if arc.age >= LIFETIME then
			arc.frame:Destroy()
			table.remove(arcs, i)
			continue
		end
		arc.frame.Rotation = bearing(arc.from)
		local faded = math.clamp((arc.age - (LIFETIME - FADE)) / FADE, 0, 1)
		for _, bar in arc.bars do
			bar.BackgroundTransparency = 0.15 + 0.85 * faded
		end
	end
end

function DamageArcs.init(self)
	gui = Instance.new("ScreenGui")
	gui.Name = "DamageHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.networker = Networker.client.new("DamageService", self)
end

function DamageArcs.start(_self)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		for _, arc in arcs do
			arc.frame:Destroy()
		end
		table.clear(arcs)
	end)
	RunService:BindToRenderStep("DamageArcs", Enum.RenderPriority.Camera.Value + 4, update)
end

return DamageArcs
