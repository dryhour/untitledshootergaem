-- A picture of a weapon with a wrap on it, from the side, on a see-through background.
--   WeaponView.new(aspect, props) -> { frame, set }: `aspect` is the picture's width over its height.
--   set(shown): the weapon and wrap of a reward (what CrateConfig.describe gives), or nil for nothing.
--   WeaponView.load(models): makes those weapons ready (yields), so that pictures of them come at once.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)
local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))
local WeaponModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponModels"))

local WeaponView = {}

local FIELD = 15 -- degrees the camera sees: little, so that the weapon looks flat to the side
local ROOM = 1.12 -- how much more than the weapon fits in the picture
local TURN = CFrame.Angles(math.rad(-8), math.rad(14), 0) -- how far the camera is off straight to the side

local TILE = 2.19 -- studs the wrap's picture covers, as its material does in the game place

type Built = { model: Model, size: Vector3 }
local built: { [string]: Built } = {}
local making: { [string]: boolean } = {}
local waiting: { [string]: { () -> () } } = {}

-- Makes a weapon out of its meshes, once. Yields.
local function build(name: string)
	if built[name] or making[name] then
		return
	end
	making[name] = true
	local model = New "Model" { Name = name }
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, data in WeaponModels[name] do
		local id, size, at, color, material, what = table.unpack(data)
		local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromUri(`rbxassetid://{id}`))
		if ok then
			part.Size, part.CFrame, part.Color, part.Material, part.Anchored = size, at, color, material, true
			part.Name = what or "Plain"
			part.Parent = model
			local corner = at:VectorToWorldSpace(size)
			corner = Vector3.new(math.abs(corner.X), math.abs(corner.Y), math.abs(corner.Z)) / 2
			low, high = low:Min(at.Position - corner), high:Max(at.Position + corner)
		else
			warn(`Crates: a part of {name} didn't load: {part}`)
		end
	end
	making[name] = nil
	if #model:GetChildren() == 0 then
		return -- tried again the next time it is wanted
	end
	for _, part in model:GetChildren() do
		(part :: BasePart).Position -= (low + high) / 2
	end
	built[name] = { model = model, size = high - low }
	local list = waiting[name]
	waiting[name] = nil
	if list then
		for _, callback in list do
			callback()
		end
	end
end

-- Puts a wrap's picture on a part. The menu place doesn't have the wraps' materials, so it is laid on every side.
local function cover(part: BasePart, image: string)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(60, 60, 64)
	for _, face in Enum.NormalId:GetEnumItems() do
		New "Texture" { Texture = image, Face = face, StudsPerTileU = TILE, StudsPerTileV = TILE, Parent = part }
	end
end

function WeaponView.load(models: { string })
	for _, name in models do
		build(name)
	end
end

function WeaponView.new(aspect: number, props: { [string]: any })
	local camera = New "Camera" { FieldOfView = FIELD }
	local frame = New "ViewportFrame" {
		Name = "Weapon",
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(165, 165, 170),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -1, -0.8),
		CurrentCamera = camera,
		camera,
	}
	for key, value in props do
		frame[key] = value
	end
	local current: any = nil
	local model: Model? = nil

	local function draw()
		local weapon = current and built[current.Model]
		if not weapon or model then
			return
		end
		local copy = weapon.model:Clone()
		for _, part in copy:GetChildren() do
			if not part:IsA("BasePart") then
				continue
			elseif Skins.covers(current.Wrap, part.Name) then
				cover(part, current.Wrap.Image)
			elseif current.Wrap.Rest and part.Material ~= Enum.Material.SmoothPlastic then -- that is a scope and its glass
				part.Color = current.Wrap.Rest
			end
		end
		copy.Parent = frame
		model = copy
		local half = math.max(weapon.size.Y, weapon.size.X / aspect) / 2 * ROOM
		camera.CFrame = TURN * CFrame.new(0, 0, half / math.tan(math.rad(FIELD / 2)) + weapon.size.Z / 2)
	end

	local function set(shown: any)
		if shown == current then
			return
		end
		current = shown
		if model then
			model:Destroy()
			model = nil
		end
		if shown and not built[shown.Model] then
			local list = waiting[shown.Model] or {}
			waiting[shown.Model] = list
			table.insert(list, draw)
			task.spawn(build, shown.Model)
		end
		draw()
	end

	return { frame = frame, set = set }
end

return WeaponView
