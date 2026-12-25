-- The weather of a map that says it has some (the attribute Weather = "Storm" on it, with Middle where its middle is): a
-- low grey sky, rain, lightning far off with its thunder after it, and the sea (its Sea folder) rolling by. Only on our
-- own screen, and only while the camera is near that map: the lighting is put back as it was everywhere else.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local Lightning = require(Shared:WaitForChild("Lightning"))

local NEAR = 900 -- studs from the middle of the map
local LOOK_EVERY = 0.25 -- seconds between looking whether we are, and whether something is over our heads
local LIGHT = {
	Brightness = 1.7,
	ClockTime = 14.5,
	Ambient = Color3.fromRGB(128, 129, 132),
	OutdoorAmbient = Color3.fromRGB(136, 137, 140),
	ColorShift_Top = Color3.new(),
	EnvironmentDiffuseScale = 0.7,
	EnvironmentSpecularScale = 0.55,
	ExposureCompensation = 0.12,
} :: { [string]: any }
local RAIN_UP = 34 -- studs over the camera it falls from
local DROPS, SHEETS = 330, 30 -- a second
local BOLT_EVERY = { 9, 22 } -- seconds
local BOLT_AWAY = { 620, 900 } -- studs
local SOUND_SPEED = 420 -- studs/second: the thunder comes after the flash, though sooner than it really would
local PERIOD = 512 -- studs after which the waves repeat
local SWELL = 1.6 -- studs the sea rises and falls
local COURSES = { Vector2.new(-15, 5), Vector2.new(9, 12) } -- studs/second, by a sea's attribute Course: the way its waves run
local CORNERS = { Vector3.new(1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(-1, 0, -1) }

local rng = Random.new()

local StormController = {}

type Storm = {
	map: Instance,
	middle: Vector3,
	put: { Instance }, -- ours, that go with it
	saved: { [Instance]: { [string]: any } },
	atmospheres: { Atmosphere },
	rain: Part,
	drops: ParticleEmitter,
	sheets: ParticleEmitter,
	sounds: { [string]: AudioPlayer },
	sea: { { part: BasePart, at: CFrame, from: Vector3, course: number } },
	covered: boolean,
	nextBolt: number,
}
local storm: Storm? = nil

local function set(s: Storm, item: Instance, values: { [string]: any })
	local before = {}
	for name, value in values do
		before[name] = (item :: any)[name];
		(item :: any)[name] = value
	end
	s.saved[item] = before
end

local function make(s: Storm, class: string, parent: Instance, values: { [string]: any }): any
	local new = Instance.new(class) :: any
	new.Name = "Storm"
	for name, value in values do
		new[name] = value
	end
	new.Parent = parent
	table.insert(s.put, new)
	return new
end

local function emitter(rain: Part, values: { [string]: any }): ParticleEmitter
	local new = Instance.new("ParticleEmitter") :: any
	new.EmissionDirection = Enum.NormalId.Bottom
	new.Orientation = Enum.ParticleOrientation.VelocityParallel
	new.Color = ColorSequence.new(Color3.fromRGB(198, 211, 224))
	new.LightInfluence = 1
	new.LightEmission = 0.05
	new.SpreadAngle = Vector2.new(2, 2)
	new.Rotation = NumberRange.new(90) -- (the pictures stand upright; along the way they go is across)
	for name, value in values do
		new[name] = value
	end
	new.Parent = rain
	return new
end

local function begin(map: Instance, middle: Vector3)
	local rain = Instance.new("Part")
	rain.Name = "StormRain"
	rain.Size = Vector3.new(110, 1, 110)
	rain.Transparency = 1
	rain.Anchored, rain.CanCollide, rain.CanQuery, rain.CanTouch, rain.CastShadow = true, false, false, false, false
	local s: Storm = {
		map = map,
		middle = middle,
		put = { rain },
		saved = {},
		atmospheres = {},
		rain = rain,
		drops = emitter(rain, {
			Texture = "rbxassetid://102439896124476",
			Rate = DROPS,
			Speed = NumberRange.new(105, 125),
			Lifetime = NumberRange.new(0.5, 0.6),
			Size = NumberSequence.new(1.1),
			Squash = NumberSequence.new(1.2),
			Transparency = NumberSequence.new(0.45),
		}),
		sheets = emitter(rain, {
			Texture = "rbxassetid://114467295556098",
			Rate = SHEETS,
			Speed = NumberRange.new(85, 100),
			Lifetime = NumberRange.new(0.6, 0.7),
			Size = NumberSequence.new(17),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.62),
				NumberSequenceKeypoint.new(0.8, 0.62),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
		sounds = {},
		sea = {},
		covered = false,
		nextBolt = os.clock() + rng:NextNumber(5, 12),
	}
	storm = s
	rain.CFrame = workspace.CurrentCamera.CFrame + Vector3.yAxis * RAIN_UP
	rain.Parent = workspace.CurrentCamera
	set(s, Lighting, LIGHT)
	for _, item in Lighting:GetChildren() do
		if item:IsA("Atmosphere") then -- (only one counts)
			table.insert(s.atmospheres, item)
			item.Parent = nil
		elseif item:IsA("SunRaysEffect") then
			set(s, item, { Enabled = false })
		elseif item:IsA("Sky") then
			set(s, item, { CelestialBodiesShown = false })
		end
	end
	make(s, "Atmosphere", Lighting, {
		Density = 0.4,
		Offset = 0,
		Color = Color3.fromRGB(192, 192, 190),
		Decay = Color3.fromRGB(136, 135, 132),
		Glare = 0,
		Haze = 2.7,
	})
	make(s, "ColorCorrectionEffect", Lighting, { Saturation = -0.2, Contrast = 0.06, TintColor = Color3.fromRGB(250, 250, 248) })
	if not workspace.Terrain:FindFirstChildOfClass("Clouds") then
		make(s, "Clouds", workspace.Terrain, { Cover = 0.94, Density = 0.9, Color = Color3.fromRGB(116, 118, 121) })
	end
	for _, name in { "StormRain", "StormSea", "StormWind" } do
		local sound = Audio.play(name, nil, { Loop = true })
		if sound then
			sound:SetAttribute("Full", sound.Volume)
			s.sounds[name] = sound
		end
	end
	local folder = map:FindFirstChild("Sea")
	for _, part in if folder then folder:GetChildren() else {} do
		if part:IsA("BasePart") and part:GetAttribute("Course") then
			-- four of it, side by side (the waves repeat, so they meet), or its edge would be seen to jump
			local course = part:GetAttribute("Course") :: number
			for i, corner in CORNERS do
				local tile = part
				if i > 1 then
					tile = part:Clone()
					tile.Parent = folder
					table.insert(s.put, tile)
				end
				table.insert(s.sea, { part = tile, at = part.CFrame, from = corner * part.Size.X / 2, course = if COURSES[course] then course else 1 })
			end
		end
	end
end

local function finish()
	local s = storm
	if not s then
		return
	end
	storm = nil
	for item, values in s.saved do
		for name, value in values do
			(item :: any)[name] = value
		end
	end
	for _, item in s.put do
		item:Destroy()
	end
	for _, atmosphere in s.atmospheres do
		atmosphere.Parent = Lighting
	end
	for _, sound in s.sounds do
		Audio.fade(sound, 0.8)
	end
	for _, sea in s.sea do
		sea.part.CFrame = sea.at
	end
end

-- A bolt out over the sea, a soft flicker of the sky, and the thunder.
local function strike(s: Storm)
	local way = CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0).LookVector
	local away = rng:NextNumber(BOLT_AWAY[1], BOLT_AWAY[2])
	local foot = s.middle + way * away
	local top = foot + Vector3.new(rng:NextNumber(-90, 90), 420, rng:NextNumber(-90, 90))
	local folder = Instance.new("Folder")
	folder.Name = "StormBolt"
	folder.Parent = workspace
	Lightning.bolt(folder, top, foot - Vector3.yAxis * 60, {
		color = Color3.fromRGB(176, 200, 232),
		core = Color3.fromRGB(232, 240, 252),
		width = 2.2,
		pieces = 14,
		jag = 42,
		branches = 4,
	} :: any)
	task.delay(0.2, folder.Destroy, folder)
	task.spawn(function()
		for _, bright in { 0.55, 0.1, 0.4, 0.15, 0 } do
			if storm ~= s then
				return
			end
			Lighting.Brightness = LIGHT.Brightness + bright
			Lighting.ExposureCompensation = LIGHT.ExposureCompensation + bright * 0.5
			task.wait(0.06)
		end
	end)
	task.delay(away / SOUND_SPEED, function()
		if storm == s then
			Audio.play(if rng:NextNumber() < 0.5 then "Thunder" else "ThunderFar")
		end
	end)
end

local overhead = RaycastParams.new()
overhead.FilterType = Enum.RaycastFilterType.Include

local function look()
	local map = CurrentMap.get()
	local middle = map and map:GetAttribute("Middle")
	local camera = workspace.CurrentCamera
	local on = map ~= nil
		and camera ~= nil
		and map:GetAttribute("Weather") == "Storm"
		and typeof(middle) == "Vector3"
		and (camera.CFrame.Position - middle).Magnitude < NEAR
	if storm and (not on or storm.map ~= map) then
		finish()
	end
	if on and not storm then
		begin(map :: Instance, middle :: any)
		local over = {}
		for _, name in { "Floor", "Ramps", "Walls", "Cover", "Shelter" } do
			table.insert(over, (map :: Instance):FindFirstChild(name))
		end
		overhead.FilterDescendantsInstances = over
	end
	local s = storm
	if not s then
		return
	end
	s.covered = workspace:Raycast(camera.CFrame.Position, Vector3.yAxis * 60, overhead) ~= nil
	s.drops.Enabled, s.sheets.Enabled = not s.covered, not s.covered
	if os.clock() > s.nextBolt then
		s.nextBolt = os.clock() + rng:NextNumber(BOLT_EVERY[1], BOLT_EVERY[2])
		strike(s)
	end
end

local function step(dt: number)
	local s = storm
	if not s then
		return
	end
	-- the rain stays round us, a little ahead of where we are going
	s.rain.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position + Vector3.yAxis * RAIN_UP) * CFrame.Angles(math.rad(9), 0, math.rad(6))
	-- under the deck the rain is duller and the sea closer
	local ease = 1 - math.exp(-dt * 4)
	for name, sound in s.sounds do
		local full = (sound:GetAttribute("Full") or 0) :: number
		local wanted = full * (if not s.covered then 1 elseif name == "StormSea" then 1.6 elseif name == "StormRain" then 0.5 else 0.7)
		sound.Volume += (wanted - sound.Volume) * ease
	end
	local t = workspace:GetServerTimeNow() % 86400
	for _, sea in s.sea do
		local course = COURSES[sea.course]
		local x, z = (course.X * t + PERIOD / 2) % PERIOD - PERIOD / 2, (course.Y * t + PERIOD / 2) % PERIOD - PERIOD / 2
		sea.part.CFrame = sea.at + sea.from + Vector3.new(x, SWELL * math.sin(t * 0.45 + sea.course * 2), z)
	end
end

function StormController.start(_self)
	Audio.keep({ "Thunder", "ThunderFar" })
	task.spawn(function()
		while true do
			look()
			task.wait(LOOK_EVERY)
		end
	end)
	RunService.PreRender:Connect(step)
end

return StormController
