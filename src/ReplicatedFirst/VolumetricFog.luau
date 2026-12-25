-- Volumetric fog, in three parts, all of it standing in the world rather than stuck to the screen:
--   mist: big, thin puffs that drift by, each as bright as the light where it is, so shade stays darker than sun
--   shafts: sunlight seen in the air where it comes past the edge of a building or through a gap
--   glows: the air around the lamps nearest to us
-- It takes its colour from the sky of the map (its Atmosphere).
-- It is only there while it is on: Controllers/VolumetricFogController requires this the first time the setting is turned on.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

local SOFT = "rbxassetid://6673021984" -- a soft round glow

-- Mist
local MIST = 90 -- puffs around us at a time
local MIST_LIFE = NumberRange.new(7, 12) -- seconds
local MIST_AREA = Vector3.new(150, 22, 150) -- studs around the camera
local MIST_SIZE = 48 -- studs across
local MIST_SEEN = 0.14 -- how solid one is
local MIST_SHADE = 0.7 -- of white, before the map's colour: a bright one washes everything out in the sun
local DRIFT = Vector3.new(2.2, 0, 1.2) -- studs/second

-- Shafts
local SHAFTS = 36 -- at most, the strongest ones
local STEP_OVER = 5 -- studs from one to the next
local AROUND = 13 -- of those steps, each way from us
local RAYS = 24 -- a frame, to find where the sun gets through
local LOOKS = 60 -- places a frame, to see whether they need one
local FORGET = 6 -- seconds after which a place is looked at again (cover breaks)
local SHAFT_LONG = 60 -- studs
local SHAFT_WIDE = 9
local SHAFT_SEEN = 0.28 -- how solid the strongest is
local AGAINST = 1.7 -- times that when we look towards the sun, as light in fog really is
local SORT_EVERY = 0.25 -- seconds
local FADE = 1.5 -- a second: how fast one comes and goes

-- Glows
local GLOWS = 12 -- lamps
local GLOW_NEAR = 130 -- studs
local GLOW_SIZE = 0.6 -- of the lamp's range
local GLOW_SEEN = 0.5

local STEP = "VolumetricFog"

local VolumetricFog = {}

type Shaft = { beam: Beam, top: Attachment, foot: Attachment, key: number?, strength: number, shown: number, seen: number }
type Place = { at: number, lit: boolean }
type Fog = {
	part: Part, -- the mist is in it, and moves with us
	still: Part, -- what stands still is in it
	mist: ParticleEmitter,
	shafts: { Shaft },
	places: { [number]: Place },
	glows: { [Light]: BillboardGui },
	lamps: { [Light]: true },
	map: Instance?,
	links: { RBXScriptConnection },
	sorted: number,
	cursor: number,
}
local current: Fog? = nil

local function hidden(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow, part.AudioCanCollide = false, false
	return part
end

-- The colour of the air: the map's, half way to white, or it would be all orange.
local function airColor(): Color3
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	return if air then air.Color:Lerp(Color3.new(1, 1, 1), 0.5) else Color3.new(1, 1, 1)
end

-- Whether the sun is out: a storm (StormController) hides it.
local function sunny(map: Instance): boolean
	return Lighting:GetSunDirection().Y > 0.15 and Lighting.Brightness > 0.5 and map:GetAttribute("Weather") ~= "Storm"
end

-- What lets the light by: what can't be seen, and glass.
local seeing = RaycastParams.new()
seeing.FilterType = Enum.RaycastFilterType.Include
local function blocked(from: Vector3, way: Vector3): RaycastResult?
	for _ = 1, 6 do
		local hit = workspace:Raycast(from, way, seeing)
		if not hit then
			return nil
		end
		local part = hit.Instance :: BasePart
		if part.Transparency < 0.5 then
			return hit
		end
		from = hit.Position + way.Unit * 0.1
	end
	return nil
end

local function build(): Fog
	local part = hidden("VolumetricFog", MIST_AREA)
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "Mist"
	mist.Texture = SOFT
	mist.Shape = Enum.ParticleEmitterShape.Box
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.Lifetime = MIST_LIFE
	mist.Rate = MIST / ((MIST_LIFE.Min + MIST_LIFE.Max) / 2)
	mist.Speed = NumberRange.new(0)
	mist.Acceleration = DRIFT / 4
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-3, 3)
	mist.Size = NumberSequence.new(MIST_SIZE * 0.8, MIST_SIZE * 1.2)
	mist.LightEmission, mist.LightInfluence = 0, 1
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 1 - MIST_SEEN),
		NumberSequenceKeypoint.new(0.7, 1 - MIST_SEEN),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Parent = part

	local still = hidden("VolumetricFogStill", Vector3.one)
	still.CFrame = CFrame.identity -- so that an attachment's place in it is its place in the world
	local shafts = {}
	for i = 1, SHAFTS do
		local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = top, foot
		beam.Texture = SOFT
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength, beam.TextureSpeed = 1, 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission, beam.LightInfluence = 1, 0
		beam.Enabled = false
		top.Parent, foot.Parent, beam.Parent = still, still, still
		shafts[i] = { beam = beam, top = top, foot = foot, key = nil, strength = 0, shown = 0, seen = 0 }
	end
	return {
		part = part,
		still = still,
		mist = mist,
		shafts = shafts,
		places = {},
		glows = {},
		lamps = {},
		map = nil,
		links = {},
		sorted = 0,
		cursor = 0,
	}
end

-- Another map: its lamps, and what stands in the way of the sun.
local function follow(fog: Fog, map: Instance?)
	fog.map = map
	for _, link in fog.links do
		link:Disconnect()
	end
	table.clear(fog.links)
	table.clear(fog.lamps)
	table.clear(fog.places)
	seeing.FilterDescendantsInstances = if map then { map } else {}
	if not map then
		return
	end
	local function added(item: Instance)
		if item:IsA("Light") then
			fog.lamps[item] = true
		end
	end
	table.insert(fog.links, map.DescendantAdded:Connect(added))
	table.insert(fog.links, map.DescendantRemoving:Connect(function(item)
		fog.lamps[item :: any] = nil
	end))
	for _, item in map:GetDescendants() do
		added(item)
	end
end

-- Where the sunlight of a place goes by us: as high as our eyes.
local function placeAt(sun: CFrame, x: number, y: number, height: number): Vector3
	local at = sun:PointToWorldSpace(Vector3.new(x * STEP_OVER, y * STEP_OVER, 0))
	return at + sun.LookVector * ((height - at.Y) / sun.LookVector.Y)
end

local function keyOf(x: number, y: number): number
	return x * 65536 + y
end

-- The sun comes down in rows, side by side: a place is one of them, counted from the middle of the world across its way.
-- A few are looked at each frame, and a shaft goes where the sun gets through with shade beside it.
local function findSun(fog: Fog, sun: CFrame, eye: Vector3)
	local flat = sun:PointToObjectSpace(eye)
	local midX, midY = math.round(flat.X / STEP_OVER), math.round(flat.Y / STEP_OVER)
	local side = 2 * AROUND + 1
	local now = os.clock()
	local rays = 0
	for _ = 1, LOOKS do
		local i = fog.cursor
		fog.cursor = (i + 1) % (side * side)
		local x, y = midX + i % side - AROUND, midY + i // side - AROUND
		local key = keyOf(x, y)
		local place = fog.places[key]
		if not place or now - place.at > FORGET then
			local at = placeAt(sun, x, y, eye.Y)
			fog.places[key] = { at = now, lit = blocked(at, -sun.LookVector * 250) == nil }
			rays += 1
			if rays >= RAYS then
				break
			end
		end
	end
end

local function sortShafts(fog: Fog, sun: CFrame, eye: Vector3)
	local now = os.clock()
	for key, place in fog.places do
		if now - place.at > FORGET * 3 then
			fog.places[key] = nil -- we have gone away from it
		end
	end
	local flat = sun:PointToObjectSpace(eye)
	local midX, midY = math.round(flat.X / STEP_OVER), math.round(flat.Y / STEP_OVER)
	local found: { { key: number, x: number, y: number, strength: number } } = {}
	for x = midX - AROUND + 1, midX + AROUND - 1 do
		for y = midY - AROUND + 1, midY + AROUND - 1 do
			local key = keyOf(x, y)
			local place = fog.places[key]
			if place and place.lit then
				local shade = 0
				for dx = -1, 1 do
					for dy = -1, 1 do
						local beside = fog.places[keyOf(x + dx, y + dy)]
						if beside and not beside.lit then
							shade += 1
						end
					end
				end
				if shade >= 2 then
					local away = math.sqrt((x - midX) ^ 2 + (y - midY) ^ 2) / AROUND
					local strength = math.min(shade / 5, 1) * math.clamp(1.4 - 1.4 * away, 0, 1)
					if strength > 0.05 then
						table.insert(found, { key = key, x = x, y = y, strength = strength })
					end
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.strength > b.strength
	end)
	local wanted = {}
	for i = 1, math.min(SHAFTS, #found) do
		wanted[found[i].key] = found[i]
	end
	local free = {}
	for _, shaft in fog.shafts do
		local spot = if shaft.key then wanted[shaft.key] else nil
		if spot then
			shaft.strength = spot.strength
			wanted[spot.key] = nil
		else
			shaft.strength = 0
			if shaft.shown <= 0 then
				table.insert(free, shaft)
			end
		end
	end
	for key, spot in wanted do
		local shaft = table.remove(free)
		if not shaft then
			break
		end
		local at = placeAt(sun, spot.x, spot.y, eye.Y)
		local ground = blocked(at, sun.LookVector * 120)
		local foot = if ground then ground.Position else at + sun.LookVector * SHAFT_LONG / 2
		shaft.key, shaft.strength = key, spot.strength
		shaft.foot.Position = foot + sun.LookVector * 16 -- (into the ground, as it is faint at its end)
		shaft.top.Position = foot - sun.LookVector * SHAFT_LONG
		-- not all as wide, so that they don't look like a fence
		local wide = SHAFT_WIDE * (0.7 + 0.6 * math.abs(math.noise(spot.x * 0.37, spot.y * 0.73) * 2))
		shaft.beam.Width0, shaft.beam.Width1 = wide, wide
	end
end

local function sortGlows(fog: Fog, eye: Vector3)
	local near = {}
	for lamp in fog.lamps do
		local holder = lamp.Parent :: any
		local at = if holder and holder:IsA("Attachment")
			then holder.WorldPosition
			elseif holder and holder:IsA("BasePart") then holder.Position
			else nil
		if at and lamp.Enabled then
			local away = (at - eye).Magnitude
			if away < GLOW_NEAR then
				table.insert(near, { lamp = lamp, away = away })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.away < b.away
	end)
	local wanted = {}
	for i = 1, math.min(GLOWS, #near) do
		wanted[near[i].lamp] = near[i].away
	end
	for lamp, glow in fog.glows do
		if not wanted[lamp] then
			glow:Destroy()
			fog.glows[lamp] = nil
		end
	end
	for lamp, away in wanted do
		local glow = fog.glows[lamp]
		if not glow then
			glow = Instance.new("BillboardGui")
			glow.Name = "Glow"
			glow.LightInfluence = 0
			glow.Brightness = 2
			local size = (lamp :: any).Range * GLOW_SIZE
			glow.Size = UDim2.fromScale(size, size)
			glow.Adornee = lamp.Parent :: any
			local picture = Instance.new("ImageLabel")
			picture.Name = "Picture"
			picture.BackgroundTransparency = 1
			picture.Size = UDim2.fromScale(1, 1)
			picture.Image = SOFT
			picture.Parent = glow
			glow.Parent = fog.still
			fog.glows[lamp] = glow
		end
		local picture = (glow :: any).Picture :: ImageLabel
		picture.ImageColor3 = lamp.Color
		picture.ImageTransparency = 1 - GLOW_SEEN * math.clamp(2 - 2 * away / GLOW_NEAR, 0, 1)
	end
end

local function update(fog: Fog, dt: number)
	local camera = workspace.CurrentCamera
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	for _, part in { fog.part, fog.still } do
		if part.Parent ~= camera then
			part.Parent = camera
		end
	end
	-- more of it ahead of us than behind
	fog.part.CFrame = CFrame.new(eye + Vector3.new(look.X, 0, look.Z) * MIST_AREA.X * 0.3)
	local map = CurrentMap.get()
	if map ~= fog.map then
		follow(fog, map)
	end
	local toSun = Lighting:GetSunDirection()
	local sun = CFrame.lookAt(Vector3.zero, -toSun, if math.abs(toSun.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
	local out = map ~= nil and sunny(map)
	if out then
		findSun(fog, sun, eye)
	end
	fog.sorted -= dt
	if fog.sorted <= 0 then
		fog.sorted = SORT_EVERY
		local air = airColor()
		fog.mist.Color = ColorSequence.new(Color3.new(air.R * MIST_SHADE, air.G * MIST_SHADE, air.B * MIST_SHADE))
		for _, shaft in fog.shafts do
			shaft.beam.Color = ColorSequence.new(air)
			if not out then
				shaft.strength = 0
			end
		end
		if out then
			sortShafts(fog, sun, eye)
		end
		sortGlows(fog, eye)
	end
	local facing = 1 + (AGAINST - 1) * math.max(look:Dot(toSun), 0)
	for _, shaft in fog.shafts do
		local goal = shaft.strength
		if shaft.shown ~= goal then
			shaft.shown = if goal > shaft.shown then math.min(shaft.shown + dt * FADE, goal) else math.max(shaft.shown - dt * FADE, goal)
		end
		local on = shaft.shown > 0
		if shaft.beam.Enabled ~= on then
			shaft.beam.Enabled = on
		end
		if on then
			local seen = math.min(SHAFT_SEEN * shaft.shown * facing, 1)
			if math.abs(seen - shaft.seen) > 0.004 then
				shaft.seen = seen
				shaft.beam.Transparency = NumberSequence.new(1 - seen)
			end
		end
	end
end

-- Turns it on or off. Off, nothing of it is left and nothing runs.
function VolumetricFog.set(on: boolean)
	local old = current
	if on == (old ~= nil) then
		return
	end
	if old then
		current = nil
		RunService:UnbindFromRenderStep(STEP)
		follow(old, nil)
		old.part:Destroy()
		old.still:Destroy()
		return
	end
	local fog = build()
	current = fog
	update(fog, 0)
	fog.mist:Emit(MIST // 2) -- some of it is there at once
	-- after everything that places the camera, or it would trail behind
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 10, function(dt: number)
		update(fog, dt)
	end)
end

return VolumetricFog
