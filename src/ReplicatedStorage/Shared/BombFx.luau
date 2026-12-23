-- What the bomb looks like as it is planted, ticks and is defused, on each player's own screen (BombController). The
-- explosion is GrenadeController's.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Shared = script.Parent
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))

local LAMP = Vector3.new(0, 1.55, 0) -- where its light is, from the floor it stands on
local RED = Color3.fromRGB(255, 60, 45)
local BLUE = Color3.fromRGB(90, 190, 255)
local DUST = Color3.fromRGB(176, 166, 150)
local GRIT = Color3.fromRGB(105, 98, 88)

local BombFx = {}

-- An unseen place to hang lights and particles on, gone after `seconds`.
local function holder(at: Vector3, seconds: number): Attachment
	local new = Instance.new("Attachment")
	new.Name = "BombFx"
	new.Position = at -- (the terrain is at the origin)
	new.Parent = workspace.Terrain
	Debris:AddItem(new, seconds)
	return new
end

local function fadingLight(at: Attachment, color: Color3, range: number, brightness: number, seconds: number)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, range, brightness
	light.Shadows = false
	light.Parent = at
	TweenService:Create(light, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

-- A soft ball of light that shrinks away.
local function glow(at: Attachment, color: Color3, size: number, seconds: number)
	local new = Instance.new("ParticleEmitter")
	new.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	new.Color = ColorSequence.new(color)
	new.LightEmission = 1
	new.Rate = 0
	new.Speed = NumberRange.new(0)
	new.LockedToPart = true
	new.Lifetime = NumberRange.new(seconds)
	new.Size = NumberSequence.new(size, 0)
	new.Transparency = NumberSequence.new(0.1, 1)
	new.ZOffset = 0.6
	new.Parent = at
	new:Emit(2)
end

-- Its stakes went into the floor at `at`: dust, grit and a red ring over the ground.
function BombFx.planted(at: Vector3)
	if ReplayLog.active then
		return
	end
	AbilityFx.dustPuff(at + Vector3.yAxis * 0.2, 26, 9, DUST, GRIT)
	AbilityFx.sparks(at + Vector3.yAxis * 0.2, Color3.fromRGB(255, 190, 110), 22, 9)
	AbilityFx.shockwave(at + Vector3.yAxis * 0.08, RED, 11, 0.7)
	task.delay(0.16, AbilityFx.shockwave, at + Vector3.yAxis * 0.1, RED, 6, 0.5)
	local lamp = holder(at + LAMP, 1.5)
	fadingLight(lamp, RED, 22, 5, 1.1)
	glow(lamp, RED, 3, 0.5)
end

-- One tick: its light blinks. `rush` goes from 0 to 1 over the last seconds: brighter, with a ring going out over the floor.
function BombFx.tick(at: Vector3, rush: number)
	if ReplayLog.active then
		return
	end
	local lamp = holder(at + LAMP, 0.5)
	fadingLight(lamp, RED, 9 + 9 * rush, 2 + 3 * rush, 0.22)
	glow(lamp, RED, 1.1 + 0.9 * rush, 0.2)
	if rush > 0 then
		AbilityFx.shockwave(at + Vector3.yAxis * 0.08, RED, 2.5 + 3.5 * rush, 0.3)
	end
end

-- Someone has begun to take it apart.
function BombFx.defusing(at: Vector3)
	if not ReplayLog.active then
		AbilityFx.sparks(at + Vector3.yAxis * 0.9, BLUE, 8, 4)
	end
end

-- It is dead: it shorts out in sparks, a blue ring goes out over the floor and it smokes for a while.
function BombFx.defused(at: Vector3)
	if ReplayLog.active then
		return
	end
	local middle = at + Vector3.yAxis * 0.9
	AbilityFx.sparks(middle, BLUE, 40, 10)
	AbilityFx.sparks(middle, Color3.new(1, 1, 1), 16, 14)
	AbilityFx.shockwave(at + Vector3.yAxis * 0.08, BLUE, 16, 0.8)
	task.delay(0.18, AbilityFx.shockwave, at + Vector3.yAxis * 0.1, BLUE, 9, 0.6)
	local lamp = holder(at + LAMP, 6)
	fadingLight(lamp, BLUE, 22, 2, 1.4)
	glow(lamp, BLUE, 2.4, 0.6)
	for index = 1, 3 do -- and a few last crackles
		task.delay(0.35 * index, AbilityFx.sparks, middle, BLUE, 14 - 3 * index, 6)
	end
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 72, 78), Color3.fromRGB(150, 152, 158))
	smoke.LightInfluence = 1
	smoke.Rate = 14
	smoke.Lifetime = NumberRange.new(1.1, 1.8)
	smoke.Speed = NumberRange.new(1.4, 2.4)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Size = NumberSequence.new(0.4, 1.6)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Parent = lamp
	task.delay(3.5, function()
		smoke.Enabled = false
	end)
end

return BombFx
