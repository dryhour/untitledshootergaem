-- Lights what is in our hands like the world around us. It is drawn in a ViewportFrame (ViewmodelController), and the
-- world's light and shadows never reach into one: it has only an ambient colour, one light and a sky of its own. So each
-- frame those are set to what the place we stand in gets: the sun when nothing is between us and it, the lamps near us,
-- and Lighting's own ambient, brightness, exposure, sky and tint, whatever sets them (the map's look, a storm, an ability).
-- The gun is lit as one: a shadow's edge fades over it as we walk in, it isn't drawn across it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local camera = workspace.CurrentCamera

-- How bright the world's lights are in a ViewportFrame's terms, measured on a grey cube beside the same one in the world
local SUN = 0.63 -- times Lighting.Brightness
local LAMP = 2.7 -- times a lamp's, right at it
local MOON = 0.15 -- of what the sun gives

local SKY = 0.3 -- what a ViewportFrame's sky gives by itself, under a roof too: there it is taken off again
local DARKEST = 0.12 -- the least of the picture that leaves, so what we hold can always be seen

local SUN_FAR = 1500 -- studs: what is further away casts no shadow on us
local LOOK_EVERY = 1 / 30 -- seconds between looks for what is in the sun's way
local FADE = 12 -- how quickly a shadow comes and goes
local LAMPS = 6 -- the most lamps at once: the brightest here
local LAMPS_EVERY = 0.25 -- seconds between looks for the lamps near us
local WALK = 12 -- studs we may have moved before the next one
local SEE_THROUGH = 0.5 -- parts clearer than this cast no shadow
local LAYERS = 8 -- how many of those a ray goes through before it gives up

-- Where on what we hold the sun is looked for, in camera space: near us, so a wall in front isn't in the way
local POINTS = {
	Vector3.new(0.5, -0.5, -1.2),
	Vector3.new(-0.3, -0.6, -0.8),
	Vector3.new(0.9, -0.2, -0.5),
	Vector3.new(0, 0.3, -0.3),
}

-- and the ways the open sky is looked for: straight up, and halfway down to each side
local UPWARD = {
	Vector3.new(0, 1, 0),
	Vector3.new(0.7, 0.7, 0),
	Vector3.new(-0.7, 0.7, 0),
	Vector3.new(0, 0.7, 0.7),
	Vector3.new(0, 0.7, -0.7),
}
local SKY_FAR = 150 -- studs: how near something has to be to count as a roof

local ViewmodelLightController = {}

local frame: ViewportFrame? = nil
local lamps: { [Light]: true } = {} -- all there are
local near: { Light } = {} -- those that could reach us
local lampSeen: { [Light]: number } = setmetatable({}, { __mode = "k" }) :: any -- how much of each that casts shadows reaches us, 0 to 1
local nextLamps = 0
local sunSeen, sunWanted = 1, 1 -- how much of the sun reaches us, 0 to 1
local outside, outsideWanted = 1, 1 -- how much of the sky is open above us, 0 to 1
local nextLook = 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

-- Light adds up in linear colours, and a ViewportFrame does it that way too.
local function linear(color: Color3): Vector3
	return Vector3.new(color.R ^ 2.2, color.G ^ 2.2, color.B ^ 2.2)
end
local function toColor(light: Vector3): Color3
	local function channel(value: number): number
		return math.clamp(value, 0, 1) ^ (1 / 2.2)
	end
	return Color3.new(channel(light.X), channel(light.Y), channel(light.Z))
end
local function strength(light: Vector3): number
	return light.X * 0.3 + light.Y * 0.59 + light.Z * 0.11
end

-- Whether something that casts a shadow is on the way. People don't count: our own body, or whoever we watch, is always near.
local function blocked(from: Vector3, way: Vector3, source: Instance?): boolean
	for _ = 1, LAYERS do
		local hit = workspace:Raycast(from, way, params)
		if not hit then
			return false
		end
		local part = hit.Instance :: BasePart
		if part:IsA("Terrain") then
			return true
		end
		if part.CastShadow and part.Transparency < SEE_THROUGH and part ~= source then
			local model = part:FindFirstAncestorOfClass("Model")
			if not (model and model:FindFirstChildOfClass("Humanoid")) then
				return true
			end
		end
		local on = hit.Distance + 0.02
		if on >= way.Magnitude then
			return false
		end
		from += way.Unit * on
		way -= way.Unit * on
	end
	return false
end

local function skyLight(): (Vector3, number)
	local sun = Lighting:GetSunDirection()
	if sun.Y > 0 then
		return sun, math.clamp(sun.Y * 10, 0, 1) -- weaker as it sets
	end
	return Lighting:GetMoonDirection(), MOON
end

local function lookForShade(view: CFrame, sun: Vector3)
	params.FilterDescendantsInstances = { camera, Players.LocalPlayer.Character :: any }
	local seen = 0
	for _, point in POINTS do
		seen += if blocked(view:PointToWorldSpace(point), sun * SUN_FAR) then 0 else 1 / #POINTS
	end
	sunWanted = seen
	local open = 0
	for _, way in UPWARD do
		open += if blocked(view.Position, way * SKY_FAR) then 0 else 1 / #UPWARD
	end
	outsideWanted = open
end

-- Where a lamp is, and which way it faces if it only shines one way.
local function place(lamp: any): (Vector3?, Vector3?)
	local holder = lamp.Parent
	local at: CFrame
	if holder and holder:IsA("Attachment") then
		at = holder.WorldCFrame
	elseif holder and holder:IsA("BasePart") then
		at = holder.CFrame
	else
		return nil, nil
	end
	return at.Position, if lamp:IsA("PointLight") then nil else at:VectorToWorldSpace(Vector3.FromNormalId(lamp.Face))
end

local function findLamps(at: Vector3)
	table.clear(near)
	for lamp in lamps do
		local from = place(lamp)
		if from and (from - at).Magnitude < (lamp :: any).Range + WALK then
			table.insert(near, lamp)
		end
	end
end

-- The lamps' light here: { way (to it), light }, the brightest first.
local function lampLight(at: Vector3, dt: number): { { way: Vector3, light: Vector3 } }
	local found = {}
	for _, item in near do
		local lamp = item :: any
		local from, facing = place(lamp)
		if not (from and lamp.Enabled) or lamp.Brightness <= 0 or lamp.Range <= 0 then
			continue
		end
		local way = from - at
		local away = way.Magnitude
		if away >= lamp.Range then
			continue
		end
		local unit = if away > 0.05 then way / away else Vector3.yAxis
		local much = (1 - away / lamp.Range) ^ 2 * lamp.Brightness * LAMP
		if facing then
			local edge = math.cos(math.rad(math.min(lamp.Angle, 179) / 2))
			much *= math.clamp((-unit:Dot(facing) - edge) / math.max(0.15 * (1 - edge), 0.01), 0, 1)
		end
		if much > 0.005 then
			table.insert(found, { lamp = lamp, way = unit, away = way, much = much, light = linear(lamp.Color) * much })
		end
	end
	table.sort(found, function(a, b)
		return a.much > b.much
	end)
	for i = #found, LAMPS + 1, -1 do
		found[i] = nil
	end
	for _, one in found do
		if one.lamp.Shadows then -- (one without shines through walls in the world too)
			local holder = one.lamp.Parent
			local source = if holder:IsA("Attachment") then holder.Parent else holder
			local wanted = if blocked(at, one.way * one.away, source) then 0 else 1
			local seen = lampSeen[one.lamp] or wanted
			seen += (wanted - seen) * (1 - math.exp(-FADE * dt))
			lampSeen[one.lamp] = seen
			one.light *= seen
		end
	end
	return found :: any
end

local function update(dt: number)
	local shown = frame
	local screen = shown and shown.Parent
	if not shown or not (screen and screen:IsA("ScreenGui") and screen.Enabled) then
		return
	end
	local view = camera.CFrame
	local at = view:PointToWorldSpace(POINTS[1])
	local now = os.clock()
	local sun, sunShare = skyLight()
	if now >= nextLook then
		nextLook = now + LOOK_EVERY
		lookForShade(view, sun)
	end
	if now >= nextLamps then
		nextLamps = now + LAMPS_EVERY
		findLamps(at)
	end
	local fade = 1 - math.exp(-FADE * dt)
	sunSeen += (sunWanted - sunSeen) * fade
	outside += (outsideWanted - outside) * fade

	-- under a roof it is Lighting.Ambient that counts, else OutdoorAmbient
	local ambient = linear(Lighting.Ambient):Lerp(linear(Lighting.OutdoorAmbient), outside)
	local lights = lampLight(at, dt)
	table.insert(lights, { way = sun, light = Vector3.one * (Lighting.Brightness * SUN * sunShare * sunSeen) } :: any)

	-- there is only one light to give: from between them all, and what comes from other sides goes into the ambient
	local all, pull, total = Vector3.zero, Vector3.zero, 0
	for _, one in lights do
		local much = strength(one.light)
		all += one.light
		pull += one.way * much
		total += much
	end
	local together = if total > 0.0001 then pull.Magnitude / total else 1
	local direct = all * together
	ambient += all * ((1 - together) * 0.5)

	-- a dark exposure darkens the picture, its sky's light too; a bright one can only make the lights brighter
	local exposure = 2 ^ Lighting.ExposureCompensation
	local brighter = math.max(exposure, 1)
	local image = toColor(Vector3.one * math.min(exposure, 1))
	-- and under a roof, by as much as the sky adds to the rest
	local rest = (ambient + direct * 0.5) * brighter
	local extra = SKY * (1 - outside)
	local function without(value: number): number
		value = math.min(value, 1.5)
		return math.max(value / (value + extra + 0.001), DARKEST) ^ (1 / 2.2)
	end
	image = Color3.new(image.R * without(rest.X), image.G * without(rest.Y), image.B * without(rest.Z))
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("ColorCorrectionEffect") and effect.Enabled then
			local tint = effect.TintColor
			image = Color3.new(image.R * tint.R, image.G * tint.G, image.B * tint.B)
		end
	end
	shown.Ambient = toColor(ambient * brighter)
	shown.LightColor = toColor(direct * brighter)
	if pull.Magnitude > 0.0001 then
		shown.LightDirection = -pull.Unit
	end
	shown.ImageColor3 = image
end

-- The world's sky, which metal reflects. It is changed for the map's own once that is there (SkyboxController).
local function copySky()
	local shown = frame
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not shown or not sky then
		return
	end
	local old = shown:FindFirstChildOfClass("Sky")
	if old then
		old:Destroy()
	end
	local copy = sky:Clone()
	copy:ClearAllChildren()
	copy.Parent = shown
end

-- Lights `viewport` from now on: ViewmodelController's, looking through a copy of the main camera.
function ViewmodelLightController.attach(_self, viewport: ViewportFrame)
	frame = viewport
	copySky()
end

function ViewmodelLightController.start(_self)
	Lighting.ChildAdded:Connect(function(child)
		if child:IsA("Sky") then
			copySky()
		end
	end)
	workspace.DescendantAdded:Connect(function(item)
		if item:IsA("Light") then
			lamps[item] = true
			nextLamps = 0
		end
	end)
	workspace.DescendantRemoving:Connect(function(item)
		if item:IsA("Light") then
			lamps[item] = nil
			local index = table.find(near, item)
			if index then
				table.remove(near, index)
			end
		end
	end)
	for _, item in workspace:GetDescendants() do
		if item:IsA("Light") then
			lamps[item] = true
		end
	end
	RunService.PreRender:Connect(update)
end

return ViewmodelLightController
