-- The throwaway looks and sounds of abilities (sparks, dust, rings, bolts, sounds), made on each player's own
-- screen: the server only says what and where (AbilityService "fx"), so none of it costs the server a thing or
-- has to be replicated. What the abilities leave standing (walls, water, portals, flames) stays on the server.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Bodies = require(script.Parent:WaitForChild("Bodies"))
local Lightning = require(script.Parent.Lightning)

local ReplayLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReplayLog"))

local AbilityFx = {}

local rng = Random.new()
local folder: Folder? = nil

local function home(): Folder
	local current = folder
	if not current or not current.Parent then
		current = Instance.new("Folder")
		current.Name = "AbilityFx"
		current.Parent = workspace
		folder = current
	end
	return current :: Folder
end

local function part(props: { [string]: any }): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	for key, value in props do
		(new :: any)[key] = value
	end
	new.Parent = home()
	return new
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function emitter(parent: Instance, color: Color3, props: { [string]: any }?): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Color = ColorSequence.new(color)
	new.LightEmission = 1
	new.Rate = 0
	new.Lifetime = NumberRange.new(0.2, 0.45)
	new.Speed = NumberRange.new(4, 9)
	new.SpreadAngle = Vector2.new(180, 180)
	new.Size = NumberSequence.new(0.3, 0)
	new.Transparency = NumberSequence.new(0, 1)
	for key, value in props or {} do
		(new :: any)[key] = value
	end
	new.Parent = parent
	return new
end

-- Sparks flying out from a point once.
function AbilityFx.sparks(at: Vector3, color: Color3, count: number, speed: number?)
	local holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	emitter(holder, color, { Speed = NumberRange.new(speed or 8, (speed or 8) * 2), Drag = 3 }):Emit(count)
	Debris:AddItem(holder, 1.2)
end

local LONGEST = 4 -- seconds a sound is heard; longer ones fade out by then

-- One of the sounds in Assets.Sounds, from a point or a part.
function AbilityFx.sound(at: Vector3 | BasePart, name: string, volume: number?, pitch: number?, range: number?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local source = sounds and sounds:FindFirstChild(name, true)
	if not source or not source:IsA("Sound") then
		return
	end
	-- a part sent with it may be gone (or not here yet) by the time this arrives: nothing to play it from
	if typeof(at) ~= "Vector3" and not (typeof(at) == "Instance" and at:IsA("BasePart") and at.Parent) then
		return
	end
	local holder: BasePart
	if typeof(at) == "Vector3" then
		holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
		Debris:AddItem(holder, LONGEST)
	else
		holder = at
	end
	local copy = source:Clone()
	copy.Looped = false
	copy.Volume *= volume or 1
	copy.PlaybackSpeed = pitch or 1
	copy.RollOffMaxDistance = range or 140
	copy.Parent = holder
	copy:Play()
	ReplayLog.sound(copy, holder.Position)
	local length = if copy.PlaybackRegionsEnabled then copy.PlaybackRegion.Max - copy.PlaybackRegion.Min else copy.TimeLength
	if length / copy.PlaybackSpeed > LONGEST then
		task.delay(LONGEST - 1.2, tween, copy, 1.1, { Volume = 0 }, Enum.EasingStyle.Linear)
	end
	Debris:AddItem(copy, LONGEST)
end

-- A ring of light that spreads over the ground and fades.
function AbilityFx.shockwave(at: Vector3, color: Color3, radius: number, seconds: number)
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 1, 1),
		CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Transparency = 0.15,
	})
	tween(ring, seconds, { Size = Vector3.new(0.12, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(ring, seconds + 0.05)
end

-- A bolt out of the sky onto a point.
function AbilityFx.strike(at: Vector3, color: Color3, core: Color3)
	local top = at + Vector3.new(rng:NextNumber(-4, 4), 34, rng:NextNumber(-4, 4))
	Lightning.bolt(home(), top, at, { color = color, core = core, width = 0.22, life = 0.12, branches = 3 })
	local flash = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at + Vector3.yAxis * 2), Transparency = 1 })
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = color, 24, 6
	lamp.Parent = flash
	Debris:AddItem(flash, 0.15)
end

-- A puff of dust, with grit flying out of it.
function AbilityFx.dustPuff(at: Vector3, count: number, speed: number, dust: Color3, grit: Color3)
	local holder = part({ Size = Vector3.one * 0.2, CFrame = CFrame.new(at), Transparency = 1 })
	emitter(holder, dust, {
		LightEmission = 0,
		Speed = NumberRange.new(speed * 0.4, speed),
		SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.yAxis * -1,
		Drag = 2,
		Lifetime = NumberRange.new(0.6, 1.2),
		Size = NumberSequence.new(0.7, 2),
		Transparency = NumberSequence.new(0.35, 1),
	}):Emit(count)
	emitter(holder, grit, {
		LightEmission = 0,
		Speed = NumberRange.new(speed, speed * 1.8),
		SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.yAxis * -45,
		Size = NumberSequence.new(0.2, 0.1),
		Transparency = NumberSequence.new(0),
	}):Emit(math.ceil(count / 2))
	Debris:AddItem(holder, 1.6)
end

-- A streak of light shooting out along the ground from a point.
function AbilityFx.streak(from: Vector3, reach: number?, color: Color3)
	local angle = rng:NextNumber(0, math.pi * 2)
	local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local to = from + way * rng:NextNumber(0.6, 1) * (reach or 9)
	local spark = part({ Size = Vector3.new(0.12, 0.12, 1.2), CFrame = CFrame.lookAlong(from, way), Color = color })
	tween(spark, 0.22, { CFrame = CFrame.lookAlong(to, way), Transparency = 1 }, Enum.EasingStyle.Linear)
	Debris:AddItem(spark, 0.25)
end

-- Whether this body is ours or a teammate's.
local function isFriend(body: Instance?): boolean
	local me = Players.LocalPlayer
	local owner = Bodies.ownerOf(body)
	if not owner or not me then
		return false
	elseif owner == me then
		return true
	end
	local team: any = if owner:IsA("Player") then owner.Team and owner.Team.Name else owner:GetAttribute("Team")
	return me.Team ~= nil and team == me.Team.Name
end

-- A "+12" over a body. Through walls only for our own side: an enemy's would give away where they are. Heals close together add up in the one number, which swells a little with each; once
-- they stop it rises and fades.
type HealShown = { board: BillboardGui, label: TextLabel, scale: UIScale, total: number, last: number }
local healShown: { [BasePart]: HealShown } = {}
function AbilityFx.healNumber(root: BasePart?, amount: number, color: Color3)
	if not root then
		return
	end
	local shown = healShown[root]
	if not shown or not shown.board.Parent then
		local board = Instance.new("BillboardGui")
		board.Size = UDim2.fromOffset(80, 30)
		local friend = isFriend(root.Parent)
		board.StudsOffset = Vector3.new(0, if friend then 2.5 else 3.5, 0) -- clear of their head, which would hide it
		board.AlwaysOnTop = friend
		board.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.4
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = board
		local scale = Instance.new("UIScale")
		scale.Parent = label
		board.Parent = root
		shown = { board = board, label = label, scale = scale, total = 0, last = 0 }
		healShown[root] = shown
	end
	local this = shown :: HealShown
	this.total += amount
	this.last = os.clock()
	this.label.Text = "+" .. math.round(this.total)
	this.scale.Scale = 1.3
	tween(this.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	local stamp = this.last
	task.delay(0.7, function()
		if healShown[root] ~= this or this.last ~= stamp then
			return -- another heal came: it stays
		end
		healShown[root] = nil
		tween(this.board, 0.6, { StudsOffset = this.board.StudsOffset + Vector3.new(0, 1.5, 0) })
		tween(this.label, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		Debris:AddItem(this.board, 0.65)
	end)
end

return AbilityFx
