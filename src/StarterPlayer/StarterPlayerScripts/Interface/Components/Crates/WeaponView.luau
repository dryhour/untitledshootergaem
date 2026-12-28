-- A picture of a weapon with a wrap on it, from the side, on a see-through background.
--   WeaponView.new(aspect, props, flat) -> { frame, set, turn, shape(aspect) }: `aspect` is the picture's width over its height. `flat`: the
--   wrap without its shine and scratches, for what is only seen for a moment
--   or isn't on the screen yet (a material isn't made ready until it is).
--   set(shown): the weapon and wrap of a reward (what CrateConfig.describe gives), or nil for nothing. Without a Wrap, the
--   weapon as it is.
--   turn(rotation, zoom, shift): turns the weapon that way instead of the usual one, `zoom` times as big and `shift`
--   (right and down, in shares of the picture's height) off the middle.
--   WeaponView.load(models): makes those weapons ready (yields), so that pictures of them come at once.
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.Parent.New)
local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))
local WeaponModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponModels"))

local WeaponView = {}

local FIELD = 15 -- degrees the camera sees: little, so that the weapon looks flat to the side
local ROOM = 1.12 -- how much more than the weapon fits in the picture
local TURN = CFrame.Angles(math.rad(-8), math.rad(14), 0) -- how far the camera is off straight to the side

local TILE = 2.19 -- studs the wrap's picture covers, as its material does in the game place

local READY = 2 -- seconds until a material that is new on the screen can be counted on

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

-- Puts a wrap on a part: its picture on every side and, unless `flat`, its material (scratched if it is in a condition
-- that is), which is white until Roblox has made it ready: the picture is on top until then. The picture stays if this
-- place doesn't have the material.
local function cover(part: BasePart, wrap: any, condition: any, flat: boolean?)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(60, 60, 64)
	local pictures = {}
	for _, face in Enum.NormalId:GetEnumItems() do
		table.insert(pictures, New "Texture" { Texture = wrap.Image, Face = face, StudsPerTileU = TILE, StudsPerTileV = TILE, Parent = part })
	end
	if flat then
		return
	end
	for _, name in { wrap.Material .. (if condition then condition.Material else ""), wrap.Material } do
		if MaterialService:GetMaterialVariant(Enum.Material.Metal, name) then
			part.Material = Enum.Material.Metal
			part.MaterialVariant = name
			part.Color = Color3.new(1, 1, 1)
			task.delay(READY, function()
				for _, picture in pictures do
					picture:Destroy()
				end
			end)
			return
		end
	end
end

function WeaponView.load(models: { string })
	for _, name in models do
		build(name)
	end
end

function WeaponView.new(aspect: number, props: { [string]: any }, flat: boolean?)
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
	local turned: { rotation: CFrame, zoom: number, shift: Vector2 }? = nil

	-- Where the camera is, and with turn() how the weapon is: it turns rather than the camera, so the light stays put.
	local function aim()
		local weapon = current and built[current.Model]
		if not weapon or not model then
			return
		end
		local half = math.max(weapon.size.Y, weapon.size.X / aspect) / 2 * ROOM
		local away = half / math.tan(math.rad(FIELD / 2)) + weapon.size.Z / 2
		if not turned then
			camera.CFrame = TURN * CFrame.new(0, 0, away)
			return
		end
		local high = 2 * half / turned.zoom -- studs the picture shows, top to bottom
		camera.CFrame = CFrame.new(-turned.shift.X * high, turned.shift.Y * high, away / turned.zoom)
		model:PivotTo(turned.rotation)
	end

	local function draw()
		local weapon = current and built[current.Model]
		if not weapon or model then
			return
		end
		local copy = weapon.model:Clone()
		for _, part in copy:GetChildren() do
			if not part:IsA("BasePart") or not current.Wrap then
				continue
			elseif Skins.covers(current.Wrap, part.Name) then
				cover(part, current.Wrap, current.Condition, flat)
			elseif current.Wrap.Rest and part.Material ~= Enum.Material.SmoothPlastic then -- that is a scope and its glass
				part.Color = current.Wrap.Rest
			end
		end
		copy.WorldPivot = CFrame.identity -- its middle
		copy.Parent = frame
		model = copy
		aim()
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

	local function turn(rotation: CFrame, zoom: number, shift: Vector2)
		turned = { rotation = rotation, zoom = zoom, shift = shift }
		aim()
	end

	local function shape(new: number) -- another aspect: the frame changed
		aspect = new
		aim()
	end

	return { frame = frame, set = set, turn = turn, shape = shape }
end

return WeaponView
