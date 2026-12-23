-- Fetches what the game shows ahead of time with ContentProvider, while the loading screen is up, so that nothing shows
-- white, pops in or stutters the first time it is used. In order:
--   1. the abilities and gadgets: every picture, mesh and sound of theirs, asked for again if it failed;
--   2. everything else at the same time: the other effects, sounds, animations, models, icons, the characters, agent
--      select's scene, gun surfaces and the map;
--   3. the abilities are drawn once meanwhile, unseen, in front of the camera: fetched is not enough, the first one drawn
--      would still wait for it.
-- MatchController waits for all of it (wait) before it tells the server that we are ready, and the match waits for
-- everyone. What can't be loaded at all is given up on after TRIES, so a broken picture doesn't keep anyone out.
-- The wraps of the crates are left out: there are over a hundred, and they are fetched for the guns that wear them.
local ContentProvider = game:GetService("ContentProvider")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))

local FIRST = { "Sounds", "Anims", "Models" } -- folders of Assets a round can't do without, after the effects
local ICONS = { "Agents", "ItemIcons", "EnemyFlames" } -- modules in Shared with pictures in them
local SURFACES = { "GunSurfaces", "Towers" } -- folders of MaterialService
local SCENE = "CharacterSelect" -- in Workspace: where agent select is seen
local FLOSS = "rbxassetid://5917459365" -- what its Character does (AgentSelect's)
local SCENE_WAIT = 5 -- seconds at most for it to be sent
local BATCH = 30 -- things asked for at once (things, never addresses: an address alone fails for all but some pictures)
local LANES = 8 -- batches on their way at the same time
local TRIES = 3 -- times something that fails is asked for
local DRAWN = 1.5 -- seconds everything is in front of the camera
local AHEAD = 5 -- studs

-- what holds a picture, mesh or sound, and in which properties
local ADDRESSES: { [string]: { string } } = {
	ParticleEmitter = { "Texture" },
	Beam = { "Texture" },
	Trail = { "Texture" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	Sound = { "SoundId" },
	ImageLabel = { "Image" },
}
local ALWAYS = { SurfaceAppearance = true, MaterialVariant = true, Animation = true } -- asked for without looking

local ContentController = {}

local done = false

-- Asks for these, a batch at a time; a batch with something in it that failed is asked for again.
local function fetch(list: { Instance })
	local failed: { [string]: true } = {}
	for try = 1, TRIES do
		failed = {}
		local again: { Instance } = {}
		for i = 1, #list, BATCH do
			local batch = table.move(list, i, math.min(i + BATCH - 1, #list), 1, {})
			local missed = false
			pcall(ContentProvider.PreloadAsync, ContentProvider, batch, function(address: string, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
					failed[address] = true
					missed = true
				end
			end)
			if missed then
				table.move(batch, 1, #batch, #again + 1, again)
			end
		end
		list = again
		if #list == 0 then
			return
		end
		if try < TRIES then
			task.wait(try)
		end
	end
	local missing = {}
	for address in failed do
		table.insert(missing, address)
	end
	warn(`ContentController: {#missing} could not be loaded: {table.concat(missing, ", ")}`)
end

-- All of these lists, dealt out over LANES; comes back once everything in them is in.
local function fetchAll(lists: { { Instance } })
	local lanes: { { Instance } } = {}
	local count = 0
	for _, list in lists do
		for _, item in list do
			local lane = count // BATCH % LANES + 1
			lanes[lane] = lanes[lane] or {}
			table.insert(lanes[lane], item)
			count += 1
		end
	end
	local left = #lanes
	for _, list in lanes do
		task.spawn(function()
			fetch(list)
			left -= 1
		end)
	end
	while left > 0 do
		task.wait()
	end
end

-- Everything in `root` that has something to load, once for each address.
local function gather(root: Instance?, into: { Instance }, seen: { [any]: boolean })
	if not root then
		return
	end
	for _, item in root:GetDescendants() do
		local new = ALWAYS[item.ClassName] == true
		for _, property in ADDRESSES[item.ClassName] or {} do
			local address = (item :: any)[property]
			if type(address) == "string" and address ~= "" and not seen[address] then
				seen[address] = true
				new = true
			end
		end
		if new then
			table.insert(into, item)
		end
	end
end

-- Every picture in a table of settings, each in a label of its own.
local function pictures(from: any, into: { Instance }, seen: { [any]: boolean })
	if type(from) == "string" then
		if string.find(from, "^rbxassetid://%d") and not seen[from] then
			seen[from] = true
			local label = Instance.new("ImageLabel")
			label.Image = from
			table.insert(into, label)
		end
	elseif type(from) == "table" and not seen[from] then
		seen[from] = true
		for _, value in from do
			pictures(value, into, seen)
		end
	end
end

local function bare(item: BasePart)
	item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = true, false, false, false, false
end

-- One of each particle, beam and mesh in `roots`, tiny, in front of the camera for a moment: the particles and beams all
-- but clear, the meshes no bigger than a speck.
local function draw(roots: { Instance })
	local holder = Instance.new("Part")
	holder.Name = "Preload"
	holder.Size = Vector3.one * 0.05
	holder.Transparency = 1
	bare(holder)
	local seen: { [string]: boolean } = {}
	local emitters: { ParticleEmitter } = {}
	local meshes: { MeshPart } = {}
	for _, root in roots do
		for _, item in root:GetDescendants() do
			if item:IsA("MeshPart") then
				local key = item.MeshId .. item.TextureID
				if not seen[key] then
					seen[key] = true
					local copy = item:Clone()
					for _, child in copy:GetChildren() do
						if not child:IsA("SurfaceAppearance") then
							child:Destroy()
						end
					end
					copy.Size *= 0.01 / math.max(copy.Size.X, copy.Size.Y, copy.Size.Z)
					copy.Transparency = 0
					bare(copy)
					copy.Parent = holder
					table.insert(meshes, copy)
				end
				continue
			end
			if not (item:IsA("ParticleEmitter") or item:IsA("Beam")) then
				continue
			end
			local picture = item.ClassName .. item.Texture
			if item.Texture == "" or seen[picture] then
				continue
			end
			seen[picture] = true
			local copy = item:Clone()
			copy:ClearAllChildren()
			copy.Transparency = NumberSequence.new(0.97)
			if copy:IsA("ParticleEmitter") then
				copy.Enabled, copy.LockedToPart, copy.TimeScale = false, true, 1
				copy.Size, copy.Squash = NumberSequence.new(0.08), NumberSequence.new(0)
				copy.Speed, copy.Lifetime, copy.Acceleration = NumberRange.new(0.01), NumberRange.new(DRAWN), Vector3.zero
				table.insert(emitters, copy)
			else
				local from, to = Instance.new("Attachment"), Instance.new("Attachment")
				from.Position, to.Position = Vector3.new(-0.05, 0, 0), Vector3.new(0.05, 0, 0)
				from.Parent, to.Parent = holder, holder
				local beam = copy :: Beam
				beam.Attachment0, beam.Attachment1, beam.Enabled = from, to, true
				beam.Width0, beam.Width1, beam.CurveSize0, beam.CurveSize1, beam.FaceCamera = 0.08, 0.08, 0, 0, true
			end
			copy.Parent = holder
		end
	end
	local function follow()
		local at = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -AHEAD)
		holder.CFrame = at
		for i, mesh in meshes do
			mesh.CFrame = at * CFrame.new((i % 12 - 6) * 0.02, (i // 12 - 4) * 0.02, 0)
		end
	end
	follow()
	holder.Parent = workspace.CurrentCamera
	local following = RunService.RenderStepped:Connect(follow)
	for _, emitter in emitters do
		emitter:Emit(1)
	end
	task.wait(DRAWN)
	following:Disconnect()
	holder:Destroy()
end

-- Until everything is here.
function ContentController.wait(_self)
	while not done do
		task.wait(0.1)
	end
end

local function fetchEverything()
	if not game:IsLoaded() then
		game.Loaded:Wait() -- everything in Assets is there from here on
	end
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local models = assets:FindFirstChild("Models")
	local sounds = assets:FindFirstChild("Sounds")
	local drawn: { Instance } = {}
	for _, folder in { assets:FindFirstChild("AbilityVFX") or false, assets:FindFirstChild("Effects") or false, models and models:FindFirstChild("Gadgets") or false } do
		if folder then
			table.insert(drawn, folder)
		end
	end

	-- the abilities and gadgets, before anything else
	local seen: { [any]: boolean } = {}
	local abilities: { Instance } = {}
	for _, folder in drawn do
		gather(folder, abilities, seen)
	end
	gather(sounds and sounds:FindFirstChild("Abilities"), abilities, seen)
	fetchAll({ abilities })

	local lists: { { Instance } } = {}
	local function add(root: Instance?)
		local list: { Instance } = {}
		gather(root, list, seen)
		table.insert(lists, list)
	end
	for _, name in FIRST do
		add(assets:FindFirstChild(name))
	end
	local icons: { Instance } = {}
	for _, name in ICONS do
		local module = Shared:FindFirstChild(name)
		if module and module:IsA("ModuleScript") then
			pictures(require(module) :: any, icons, seen)
		end
	end
	table.insert(lists, icons)
	add(assets:FindFirstChild("Characters"))
	for _, name in SURFACES do
		add(MaterialService:FindFirstChild(name, true))
	end
	local map = CurrentMap.wait()
	local maps = assets:FindFirstChild("Maps")
	add(maps and maps:FindFirstChild(map.Name) or map)
	local floss = Instance.new("Animation")
	floss.AnimationId = FLOSS
	table.insert(lists, { floss })
	local scene = workspace:WaitForChild(SCENE, SCENE_WAIT)
	if scene then
		scene:WaitForChild("Character", SCENE_WAIT)
		add(scene)
	end
	local drawing = true
	task.spawn(function()
		draw(drawn)
		drawing = false
	end)
	fetchAll(lists)
	while drawing do
		task.wait()
	end
end

function ContentController.start(_self)
	local ok, problem = pcall(fetchEverything)
	if not ok then
		warn(`ContentController: {problem}`)
	end
	done = true -- even so: a mistake in here must not keep everyone on the loading screen
end

return ContentController
