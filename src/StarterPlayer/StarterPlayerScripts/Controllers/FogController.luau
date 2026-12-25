-- Reaper's fog (Modules/ReaperAbility), drawn: puffs of white smoke low over every patch of floor it has got to, running out
-- from the canister. Pink while it shows who is in it, and the outlines of those it shows us.
-- One slow emitter a patch, all of them together about as many puffs as one smoke grenade's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local Audio = require(Shared:WaitForChild("Audio"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Fog

local PICTURE = "rbxassetid://404342776" -- SmokeVFX's
local WHITE, PINK = Color3.fromRGB(226, 234, 242), Color3.fromRGB(255, 96, 178)
local OUTLINE = Color3.fromRGB(255, 70, 165)
local TURN = 0.45 -- seconds to change colour
local THIN = 1.6 -- seconds to thin out at the end
local SEE = 0.34 -- how see-through a puff is at its thickest
local PER_PATCH = 6 -- puffs over a patch at a time
local LIFE = 7
local SIZE = 6.2
local FLAT = -0.75 -- wider than they are high
local LOW = 0.9 -- studs over the floor their middles are

type Patch = { holder: Attachment, puffs: ParticleEmitter, comes: number }
type Cloud = { patches: { Patch }, pink: number, wants: number, left: number, ending: boolean, shown: number, hiss: Sound? }

local clouds: { [string]: Cloud } = {}
local ending: { [Cloud]: boolean } = {}

local FogController = {}

local function see(left: number): NumberSequence
	local thick = 1 - (1 - SEE) * left
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, thick),
		NumberSequenceKeypoint.new(0.75, thick),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function puffs(edge: number): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Texture = PICTURE
	new.Color = ColorSequence.new(WHITE)
	new.LightEmission = 0
	new.LightInfluence = 0.3 -- (white whatever the light: pink has to look different)
	new.Lifetime = NumberRange.new(LIFE * 0.8, LIFE * 1.2)
	new.Rate = PER_PATCH / LIFE
	new.Speed = NumberRange.new(0.02, 0.12)
	new.SpreadAngle = Vector2.new(180, 20)
	new.Rotation = NumberRange.new(-14, 14) -- (lying flat, so not turned any further)
	new.RotSpeed = NumberRange.new(-2, 2)
	new.Squash = NumberSequence.new(FLAT)
	local size = SIZE * (1 - 0.25 * edge) -- lower toward its edge
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(0.15, size, size * 0.15), NumberSequenceKeypoint.new(1, size * 1.1, size * 0.15) })
	new.Transparency = see(1)
	new.ZOffset = -0.5
	new.Enabled = false
	return new
end

local function fogOn(id: string, points: { Vector3 }, far: { number })
	if clouds[id] then
		return
	end
	local cloud: Cloud = { patches = {}, pink = 0, wants = 0, left = 1, ending = false, shown = 0, hiss = nil }
	local rng = Random.new()
	for index, at in points do
		local holder = Instance.new("Attachment")
		holder.Name = "Fog"
		holder.WorldPosition = at + Vector3.new(rng:NextNumber(-0.7, 0.7), LOW, rng:NextNumber(-0.7, 0.7))
		local smoke = puffs(far[index] / Config.Radius)
		smoke.Parent = holder
		holder.Parent = workspace.Terrain
		table.insert(cloud.patches, { holder = holder, puffs = smoke, comes = os.clock() + far[index] / Config.Speed })
	end
	clouds[id] = cloud
	if cloud.patches[1] then
		cloud.hiss = Audio.play("FogHiss", points[1])
	end
end

local function fogPink(id: string, on: boolean)
	local cloud = clouds[id]
	if cloud then
		cloud.wants = if on then 1 else 0
	end
end

local function fogOff(id: string)
	local cloud = clouds[id]
	if not cloud then
		return
	end
	clouds[id] = nil
	cloud.ending = true
	ending[cloud] = true
	for _, patch in cloud.patches do
		patch.puffs.Enabled = false
	end
end

local marked: { [any]: true } = {} -- whoever it shows us now, by id

-- Someone the pink fog shows us, or no longer: `who` is their id, or the body itself (a dummy's). A body we are only sent
-- after this (it was behind a wall) is outlined as it comes.
local function fogMark(who: any, on: boolean)
	if who == nil then
		return
	end
	marked[who] = if on then true else nil
	local body = if typeof(who) == "Instance" then who else Bodies.of(who)
	if not body then
		return
	end
	local old = body:FindFirstChild("FogOutline")
	if old and not on then
		old:Destroy()
	elseif on and not old then
		local outline = Instance.new("Highlight")
		outline.Name = "FogOutline"
		outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- through walls
		outline.FillColor = OUTLINE
		outline.FillTransparency = 0.7
		outline.OutlineColor = OUTLINE
		outline.Parent = body
		Audio.play("Aiming", nil, { Sound = "BombTick", Volume = 0.6, Speed = 2.4 })
	end
end

local function step(cloud: Cloud, dt: number)
	local now = os.clock()
	while cloud.shown < #cloud.patches and not cloud.ending do
		local patch = cloud.patches[cloud.shown + 1]
		if now < patch.comes then
			break -- (they come in order: the nearest first)
		end
		cloud.shown += 1
		patch.puffs.Enabled = true
		patch.puffs:Emit(PER_PATCH - 1)
	end
	if cloud.pink ~= cloud.wants then
		local way = if cloud.wants > cloud.pink then 1 else -1
		cloud.pink = math.clamp(cloud.pink + way * dt / TURN, 0, 1)
		local color = ColorSequence.new(WHITE:Lerp(PINK, cloud.pink))
		for _, patch in cloud.patches do
			patch.puffs.Color = color
			patch.puffs.LightEmission = 0.25 * cloud.pink
		end
	end
	if cloud.ending then
		cloud.left -= dt / THIN
		if cloud.left <= 0 then
			ending[cloud] = nil
			for _, patch in cloud.patches do
				patch.holder:Destroy()
			end
			return
		end
		local thin = see(cloud.left)
		for _, patch in cloud.patches do
			patch.puffs.Transparency = thin
		end
	end
end

function FogController.init(_self)
	local fx = AbilityFx :: any
	fx.fogOn, fx.fogPink, fx.fogOff, fx.fogMark = fogOn, fogPink, fogOff, fogMark
end

function FogController.start(_self)
	Bodies.onAdded(function(id)
		if marked[id] then
			fogMark(id, true)
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		for _, cloud in clouds do
			step(cloud, dt)
		end
		for cloud in ending do
			step(cloud, dt)
		end
	end)
end

return FogController
