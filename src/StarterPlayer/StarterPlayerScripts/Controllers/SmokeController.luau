-- Draws smoke clouds with the effect made in Studio, Assets.Effects.SmokeVFX: its puffs, made as big as the cloud the game
-- counts with (GrenadeConfig.SmokeRadius), and its hiss. From inside, the view fills with smoke.
-- Bullets and people go straight through. GrenadeController passes on where they are.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("GrenadeConfig"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local Passives = require(Shared:WaitForChild("Passives"))
local AbilityConfig = require(Shared:WaitForChild("AbilityConfig"))

local SmokeFog = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("SmokeFog"))

local COLOR = Color3.fromRGB(147, 147, 147) -- the view inside: the color of the puffs
local MADE_RADIUS = 9 -- studs out to which SmokeVFX hides things as it was made
local MORE = 1.5 -- times as many puffs as it was made with, as they are spread over a bigger cloud
local DEEP = 0.55 -- the view is all smoke from this far out from the middle, and clear at the edge of the cloud

-- left: how much of it is still there, 1 to 0. fading: seconds it takes to go, once it does
type Cloud = {
	position: Vector3,
	began: number,
	left: number,
	fading: number?,
	holder: Attachment?,
	puffs: { [ParticleEmitter]: { NumberSequenceKeypoint } },
}

local camera = workspace.CurrentCamera
local clouds: { [number]: Cloud } = {}
local going: { [Cloud]: true } = {} -- those thinning out, blown away ones too
local hazes: { { position: Vector3, radius: number, ends: number } } = {} -- the smoke explosions leave (GrenadeController draws it)

local SmokeController = {
	eyes = function(): Instance -- whose eyes the view is through (SpectateController sets it)
		return Players.LocalPlayer
	end,
}

local sheer = 1 -- how much of the puffs shows: less to a Reaper (AbilityConfig.SmokeSight)

-- How far the cloud reaches: it billows out as it goes off.
local function reach(cloud: Cloud): number
	return Config.SmokeRadius * math.clamp((os.clock() - cloud.began) / Config.SmokeGrowTime, 0, 1)
end

-- The puffs of SmokeVFX at `position`, for a cloud that lasts `seconds`.
local function billow(cloud: Cloud, seconds: number, quiet: boolean?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local effects = assets and assets:FindFirstChild("Effects")
	local made = effects and effects:FindFirstChild("SmokeVFX")
	if not made or not made:IsA("Attachment") then
		warn("SmokeController: no SmokeVFX in Assets.Effects, so smoke can't be seen")
		return
	end
	local holder = made:Clone()
	holder.Name = "SmokeCloud"
	holder.Position = cloud.position
	holder.Parent = workspace.Terrain
	cloud.holder = holder

	local scale = Config.SmokeRadius / MADE_RADIUS
	for _, item in holder:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			local sizes = {}
			for i, point in item.Size.Keypoints do
				sizes[i] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
			end
			item.Size = NumberSequence.new(sizes)
			item.Speed = NumberRange.new(item.Speed.Min * scale, item.Speed.Max * scale)
			item.Lifetime = NumberRange.new(seconds + 0.5, seconds + 1) -- they outlast it: the cloud goes as one (thin)
			local see = item.Transparency.Keypoints
			local last = see[#see]
			see[#see] = NumberSequenceKeypoint.new(last.Time, see[math.max(#see - 1, 1)].Value) -- not gone at the end of its life
			cloud.puffs[item] = see
			item.Transparency = NumberSequence.new(see)
			item:Emit(math.round(((item:GetAttribute("EmitCount") or item.Rate) :: number) * MORE))
		elseif item:IsA("Sound") then
			if quiet then
				continue
			end
			local sound = Audio.play("SmokeHiss", holder, { Sound = item })
			if sound then
				ReplayLog.sound(sound, cloud.position)
			end
		end
	end
end

-- Shows as much of the cloud as is left.
local function thin(cloud: Cloud)
	for emitter, see in cloud.puffs do
		local points = {}
		for i, point in see do
			points[i] = NumberSequenceKeypoint.new(point.Time, 1 - (1 - point.Value) * cloud.left * sheer, point.Envelope * cloud.left * sheer)
		end
		emitter.Transparency = NumberSequence.new(points)
	end
end

local function remove(cloud: Cloud)
	going[cloud] = nil
	if cloud.holder then
		cloud.holder:Destroy()
	end
end

-- A grenade has gone off at `position`; its smoke has `seconds` left. Told twice of the same one, it
-- does nothing. `quiet`: without the sounds, for one that went off a while ago.
function SmokeController.spawn(_self, id: number, position: Vector3, seconds: number, quiet: boolean?)
	if clouds[id] then
		return
	end
	local cloud: Cloud = {
		position = position + Vector3.new(0, Config.SmokeRise, 0),
		began = os.clock(),
		left = 1,
		puffs = {},
	}
	clouds[id] = cloud
	billow(cloud, seconds, quiet)
	thin(cloud)
	if not quiet then
		Audio.play("SmokePop", position)
	end

	task.delay(math.max(seconds - Config.SmokeFadeTime, 0), function()
		if clouds[id] ~= cloud then
			return -- already blown away
		end
		cloud.fading = Config.SmokeFadeTime
		going[cloud] = true
		task.wait(Config.SmokeFadeTime)
		if clouds[id] == cloud then
			clouds[id] = nil
		end
	end)
end

-- A blast blew this cloud away: it stops blocking sight at once and thins out fast.
function SmokeController.blow(_self, id: number)
	local cloud = clouds[id]
	if not cloud then
		return
	end
	clouds[id] = nil
	cloud.fading = Config.SmokeBlowAway
	going[cloud] = true
end

local function update(dt: number)
	local seer = Passives.has(SmokeController.eyes(), "SmokeSight")
	local puffs = if seer then AbilityConfig.SmokeSight.Puffs else 1
	if puffs ~= sheer then
		sheer = puffs
		for _, cloud in clouds do
			thin(cloud)
		end
	end
	for cloud in going do
		cloud.left -= dt / (cloud.fading or 1)
		if cloud.left <= 0 then
			remove(cloud)
		else
			thin(cloud)
		end
	end
	local thickest = 0
	for _, cloud in clouds do
		local radius = reach(cloud)
		local out = (camera.CFrame.Position - cloud.position).Magnitude
		if out < radius then
			thickest = math.max(thickest, math.clamp((radius - out) / (radius * (1 - DEEP)), 0, 1) * math.max(cloud.left, 0))
		end
	end
	SmokeFog.set(if seer then thickest * AbilityConfig.SmokeSight.Fog else thickest, COLOR)
end

-- Something blew up at `position`: until it thins out nothing is outlined through its smoke.
function SmokeController.haze(_self, position: Vector3, scale: number)
	table.insert(hazes, { position = position, radius = Config.BlastSmokeRadius * scale, ends = os.clock() + Config.BlastSmokeTime })
end

-- Whether smoke stands between `from` and `to` (the line passes through a cloud of it).
function SmokeController.blocks(_self, from: Vector3, to: Vector3): boolean
	local line = to - from
	local length2 = line:Dot(line)
	local function through(middle: Vector3, radius: number): boolean
		local t = if length2 > 0 then math.clamp((middle - from):Dot(line) / length2, 0, 1) else 0
		return (from + line * t - middle).Magnitude < radius
	end
	for _, cloud in clouds do
		if through(cloud.position, reach(cloud)) then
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
	for _, cloud in clouds do
		remove(cloud)
	end
	for cloud in going do
		remove(cloud)
	end
	table.clear(clouds)
end

function SmokeController.init(_self)
	RunService.PreRender:Connect(update)
end

return SmokeController
