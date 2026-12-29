-- The small maps of Quickplay. Run in Studio (Edit) in the game place: makes ReplicatedStorage.Assets.SmallMaps, one folder for
-- each map, with what Shared/SmallMaps does to a copy of the map in Assets.Maps. Nothing in Assets.Maps is changed, and
-- running it again starts from nothing. Then save their PVS (art/quickplay/pvs.luau).
--   Walls, Look, RoofBarriers: added to the map's own. TeamWalls, Spawns: instead of the map's own.
--   Cut: boxes; signs, covers, sites, callouts and ziplines in one are taken out. The same boxes, undrawn, are in Walls, so
--   that nobody and nothing gets there, and the minimap doesn't show it.
local DEST = ... or game:GetService("ReplicatedStorage").Assets
local Maps = game:GetService("ReplicatedStorage").Assets.Maps
local MaterialService = game:GetService("MaterialService")

-- the maps' own wall textures, for plain parts
local folder = MaterialService:FindFirstChild("Quickplay") or Instance.new("Folder")
folder.Name = "Quickplay"
folder.Parent = MaterialService
local function variant(name: string, base: Enum.Material, studs: number, map: string, mesh: string)
	local look = Maps[map].Look:FindFirstChild(mesh, true):FindFirstChildOfClass("SurfaceAppearance")
	local made = folder:FindFirstChild(name) or Instance.new("MaterialVariant")
	made.Name, made.BaseMaterial, made.StudsPerTile = name, base, studs
	made.ColorMap, made.NormalMap, made.RoughnessMap, made.MetalnessMap = look.ColorMap, look.NormalMap, look.RoughnessMap, look.MetalnessMap
	made.Parent = folder
end
variant("Town Concrete", Enum.Material.Concrete, 24, "Nuked Town", "Shell_WallConcrete_0_0_0")
variant("Town Plaster", Enum.Material.Concrete, 24, "Nuked Town", "Shell_WallPlaster_1_0_0")
variant("Vida Plaster", Enum.Material.Plaster, 24, "La Vida", "T02_WCream")
variant("Vida Wood", Enum.Material.WoodPlanks, 12, "La Vida", "T20_CTeal")

local hex = Color3.fromHex
local WHITE, DARK = hex("ffffff"), hex("2b2f36")

-- A wall across an opening: at `at` (the middle of its foot), `wide`, up to `top`, seen from `front` (a direction).
type Wall = { at: Vector3, front: Vector3, wide: number, top: number, color: string?, plain: boolean? }

local function make(where: Instance, name: string, size: Vector3, cframe: CFrame, material: Enum.Material, variantName: string?, color: Color3, solid: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size, part.CFrame = size, cframe
	part.Material, part.Color = material, color
	part.MaterialVariant = variantName or ""
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if not solid then
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	end
	part.Parent = where
	return part
end

local STYLES = {}

STYLES["Nuked Town"] = function(walls: Instance, look: Instance, wall: Wall, index: number)
	local high = wall.top - wall.at.Y
	local face = CFrame.lookAlong(wall.at, wall.front) -- (-Z is out of the wall)
	local C, M = Enum.Material.Concrete, Enum.Material.Metal
	make(walls, "Building", Vector3.new(wall.wide, high, 3), face * CFrame.new(0, high / 2, 0), C, if index % 2 == 0 then "Town Plaster" else "Town Concrete", WHITE, true)
	local function bit(x: number, y: number, out: number, w: number, h: number, material: Enum.Material, v: string?, color: Color3)
		make(look, "Closed", Vector3.new(w, h, out), face * CFrame.new(x, y, -1.5 - out / 2), material, v, color)
	end
	bit(0, 0.7, 0.5, wall.wide, 1.4, C, "Town Plaster", hex("d8cfc0"))
	bit(0, high - 1.2, 0.7, wall.wide, 0.9, C, "Town Plaster", hex("cfc4b2"))
	bit(0, high - 2.1, 0.35, wall.wide, 0.5, C, "Town Plaster", hex("b9ad9b"))
	if wall.plain then
		return
	end
	-- a rusty gate that is shut, and boarded windows over it
	bit(0, 5.4, 0.5, 11.4, 10.8, M, nil, hex("4a2f28"))
	for _, x in { -2.6, 2.6 } do
		bit(x, 5, 0.75, 4.9, 9.6, M, "Rig Corr", hex("8d8177"))
	end
	bit(0, 5.6, 1, 10.6, 0.55, M, nil, hex("5b3a31"))
	for x = -math.floor((wall.wide - 8) / 9) / 2, math.floor((wall.wide - 8) / 9) / 2 do
		bit(x * 9, 15.4, 0.25, 4.6, 4.2, C, "Town Plaster", hex("e0d6c6"))
		bit(x * 9, 15.4, 0.3, 3.7, 3.3, Enum.Material.SmoothPlastic, nil, hex("14161a"))
		for _, y in { -0.9, 0.1, 1.1 } do
			make(look, "Closed", Vector3.new(4.3, 0.55, 0.15), face * CFrame.new(x * 9, 15.4 + y, -1.92) * CFrame.Angles(0, 0, math.rad(y * 5 - 2)), Enum.Material.WoodPlanks, nil, hex("7d5f43"))
		end
	end
end

STYLES["La Vida"] = function(walls: Instance, look: Instance, wall: Wall)
	local high = wall.top - wall.at.Y
	local face = CFrame.lookAlong(wall.at, wall.front)
	local P, W = Enum.Material.Plaster, Enum.Material.WoodPlanks
	local cream = hex("fff6ea")
	make(walls, "Building", Vector3.new(wall.wide, high, 3), face * CFrame.new(0, high / 2, 0), P, "Vida Plaster", hex(wall.color or "ffcf6b"), true)
	local function bit(x: number, y: number, out: number, w: number, h: number, material: Enum.Material, v: string?, color: Color3)
		make(look, "Closed", Vector3.new(w, h, out), face * CFrame.new(x, y, -1.5 - out / 2), material, v, color)
	end
	bit(0, 1.4, 0.35, wall.wide, 2.8, P, "Vida Plaster", cream)
	bit(0, 12.6, 0.5, wall.wide, 0.7, P, "Vida Plaster", cream)
	bit(0, high - 1.5, 0.6, wall.wide, 0.8, P, "Vida Plaster", cream)
	bit(0, high - 0.35, 1.1, wall.wide, 0.7, P, "Vida Plaster", cream)
	for _, side in { -1, 1 } do
		bit(side * (wall.wide / 2 - 0.8), high / 2, 0.55, 1.6, high, P, "Vida Plaster", cream)
	end
	local count = math.max(math.floor((wall.wide - 6) / 9.5), 1)
	for index = 1, count do
		local x = (index - (count + 1) / 2) * 9.5
		local door = index % 2 == count % 2
		-- the ground floor: doors and shutters that are down
		bit(x, 4.6, 0.55, if door then 6.4 else 7, 9.2, P, "Vida Plaster", cream)
		bit(x, 4.3, 0.7, if door then 5 else 5.8, 8.6, W, "Vida Wood", if door then hex("6e3324") else hex("5fc4b5"))
		if door then
			bit(x, 4.3, 0.76, 0.16, 8.6, W, nil, hex("3f1d15"))
		end
		-- upstairs: a window with shutters
		bit(x, 17.6, 0.45, 4.6, 6.6, P, "Vida Plaster", cream)
		bit(x, 17.6, 0.55, 3.2, 5.4, Enum.Material.SmoothPlastic, nil, hex("243a4a"))
		bit(x, 17.6, 0.65, 0.2, 5.4, W, nil, cream)
		for _, side in { -1, 1 } do
			bit(x + side * 2.65, 17.6, 0.65, 1.9, 5.6, W, "Vida Wood", hex("3f9c8e"))
		end
		bit(x, 14.1, 0.95, 5.4, 0.45, P, "Vida Plaster", cream)
	end
end

STYLES.Oilrig = function(walls: Instance, look: Instance, wall: Wall)
	local high = wall.top - wall.at.Y
	local face = CFrame.lookAlong(wall.at, wall.front)
	local M = Enum.Material.Metal
	make(walls, "Building", Vector3.new(wall.wide, high, 3), face * CFrame.new(0, high / 2, 0), M, "Rig Steel", hex("c4cbd0"), true)
	local function bit(x: number, y: number, out: number, w: number, h: number, v: string?, color: Color3, material: Enum.Material?)
		make(look, "Closed", Vector3.new(w, h, out), face * CFrame.new(x, y, -1.5 - out / 2), material or M, v, color)
	end
	bit(0, 0.35, 0.5, wall.wide, 0.7, "Rig Steel", DARK)
	bit(0, high - 0.6, 0.5, wall.wide, 1.2, "Rig Steel", DARK)
	bit(0, 13, 0.4, wall.wide, 0.8, "Rig Steel", DARK)
	for _, side in { -1, 1 } do
		bit(side * (wall.wide / 2 - 0.5), high / 2, 0.55, 1, high, "Rig Steel", DARK)
	end
	-- a watertight door, shut, with a light over it
	bit(0, 5.2, 0.5, 6, 10, "Rig Steel", DARK)
	bit(0, 5, 0.75, 4.9, 9, "Rig Steel", hex("b9bcb4"))
	for _, y in { 2, 5, 8 } do
		for _, side in { -1, 1 } do
			bit(side * 2.2, y, 0.95, 0.9, 0.5, "Rig Steel", hex("a8241a"))
		end
	end
	local wheel = make(look, "Closed", Vector3.new(0.2, 1.9, 1.9), face * CFrame.new(0, 5, -2.4) * CFrame.Angles(0, math.rad(90), 0), M, "Rig Steel", hex("a8241a"))
	wheel.Shape = Enum.PartType.Cylinder
	local hub = make(look, "Closed", Vector3.new(0.3, 1.3, 1.3), face * CFrame.new(0, 5, -2.42) * CFrame.Angles(0, math.rad(90), 0), M, "Rig Steel", hex("b9bcb4"))
	hub.Shape = Enum.PartType.Cylinder
	bit(0, 11.2, 0.6, 2, 0.6, nil, hex("ffd98a"), Enum.Material.Neon)
end

local X, Z = Vector3.xAxis, Vector3.zAxis
type Box = { number } -- x from, x to, z from, z to, and y from, y to if it isn't the usual

local MAPS = {
	["Nuked Town"] = { -- A, its long way in, and mid with the catwalk
		view = CFrame.lookAt(Vector3.new(-85.5, 19.1, -406.5), Vector3.new(-105.6, 9.8, -386.4)),
		top = 25,
		low = 1,
		walls = {
			{ at = Vector3.new(-18, 1, -208), front = -Z, wide = 19 },
			{ at = Vector3.new(21.5, 1, -220), front = -X, wide = 21 },
			{ at = Vector3.new(-128.5, 1, -255), front = -Z, wide = 24 },
			{ at = Vector3.new(30, 1, -362.5), front = -X, wide = 27 },
			{ at = Vector3.new(27, 1, -443), front = -X, wide = 28 },
			{ at = Vector3.new(28, 1, -310), front = -X, wide = 21, plain = true }, -- where one that breaks was
		},
		cut = {
			{ -160, 160, -207, -115 },
			{ -141, -114, -254, -207 },
			{ 23, 160, -300, -207 },
			{ 27.5, 160, -335, -290 },
			{ 31.5, 160, -428, -335 },
			{ 28.5, 160, -460, -428 },
		},
		attackers = Vector3.new(-3, 0, -232),
		barriers = {
			Attacker = { { CFrame.new(-32, 12.9, -267) * CFrame.Angles(0, math.rad(90), 0), 20.6 }, { CFrame.new(4.5, 12.9, -284), 33.4 } },
			Defender = { Vector3.new(-89.5, 12.9, -326), Vector3.new(-34, 16.9, -370) }, -- (the map's own)
		},
	},
	["La Vida"] = { -- B, the way round to it, and mid with the terrace
		top = 25.3,
		low = 1,
		walls = {
			{ at = Vector3.new(1985.5, 1, -178), front = -Z, wide = 32, color = "ff9d6e" },
			{ at = Vector3.new(1894.5, 1, -261), front = -Z, wide = 30, color = "7fd0e8" },
			{ at = Vector3.new(1855.5, 1, -399), front = X, wide = 58, color = "ffcf6b" },
		},
		cut = {
			{ 1676, 1968, -196, -135 },
			{ 1968, 2020, -176.5, -135 },
			{ 1676, 1854, -452, -196 },
			{ 1854, 1910, -259.5, -196 },
		},
		attackers = Vector3.new(1985.5, 0, -200),
		barriers = {
			Attacker = { { CFrame.new(1966, 13, -245) * CFrame.Angles(0, math.rad(90), 0), 26 }, { CFrame.new(2025.5, 13, -238), 32 } },
			Defender = { Vector3.new(1866.5, 13, -369.5), Vector3.new(1952.6, 13, -357.1), Vector3.new(2064.2, 13, -321.3) },
		},
	},
	Oilrig = { -- A, both its ways in, and mid
		top = 27,
		low = 0,
		walls = {
			{ at = Vector3.new(2451.5, 1, -198.4), front = -X, wide = 12.6 },
			{ at = Vector3.new(2515.2, 1, -270), front = -Z, wide = 23 },
			{ at = Vector3.new(2541, 1, -315), front = -X, wide = 12 },
			{ at = Vector3.new(2542, 4, -369), front = -X, wide = 15 },
			{ at = Vector3.new(2549.5, 7, -419.6), front = -X, wide = 12.2 },
			{ at = Vector3.new(2287.5, 1, -200), front = X, wide = 18 },
		},
		cut = {
			{ 2454, 2745, -268, -187 },
			{ 2466, 2534, -187, -144 },
			{ 2543, 2745, -376, -268 },
			{ 2551, 2745, -436, -376 },
			{ 2236, 2286, -246, -186, -16, 0 },
		},
		attackers = Vector3.new(2425, 0, -199),
		barriers = {
			Attacker = { Vector3.new(2388.7, 14, -212.5), Vector3.new(2356.6, 14, -198.1) },
			Defender = { Vector3.new(2320, 14, -318.7), Vector3.new(2486.4, 14, -344.8), Vector3.new(2405.5, 14, -320.8) },
		},
		without = { "Ziplines" }, -- they went to the side that is closed
	},
}

local old = DEST:FindFirstChild("SmallMaps")
if old then
	old:Destroy()
end
local all = Instance.new("Folder")
all.Name = "SmallMaps"
for name, info in MAPS do
	local map = Maps[name]
	local small = Instance.new("Folder")
	small.Name = name
	if (info :: any).view then
		small:SetAttribute("LoadingCamera", (info :: any).view)
	end
	small:SetAttribute("Without", table.concat((info :: any).without or {}, ","))
	local parts = {}
	for _, child in { "Walls", "Look", "Cut", "RoofBarriers", "TeamWalls", "Spawns" } do
		parts[child] = Instance.new("Folder")
		parts[child].Name = child
		parts[child].Parent = small
	end
	for index, wall in info.walls do
		(wall :: any).top = info.top
		STYLES[name](parts.Walls, parts.Look, wall :: any, index)
	end
	local roof = map.RoofBarriers:FindFirstChildWhichIsA("BasePart", true)
	local function overhead(size: Vector3, at: Vector3)
		local part = Instance.new("Part")
		part.Name = roof.Name
		part.Anchored = true
		part.Size, part.CFrame = size, CFrame.new(at)
		part.Transparency, part.CastShadow, part.CollisionGroup = roof.Transparency, false, roof.CollisionGroup
		part.CanCollide, part.CanQuery, part.CanTouch = roof.CanCollide, roof.CanQuery, roof.CanTouch
		for key, value in roof:GetAttributes() do
			part:SetAttribute(key, value)
		end
		part.Parent = parts.RoofBarriers
	end
	for _, box in info.cut :: { Box } do
		local low, top = box[5] or info.low, box[6] or info.top - 0.3
		local size = Vector3.new(box[2] - box[1], top - low, box[4] - box[3])
		local at = Vector3.new((box[1] + box[2]) / 2, (low + top) / 2, (box[3] + box[4]) / 2)
		local fill = make(parts.Walls, "Filled", size, CFrame.new(at), Enum.Material.Concrete, nil, WHITE, true)
		fill.Transparency, fill.CastShadow = 1, false
		local cut = make(parts.Cut, "Cut", size, CFrame.new(at), Enum.Material.Concrete, nil, WHITE)
		cut.Transparency = 1
		if not box[5] then
			overhead(Vector3.new(size.X, 78 - info.top, size.Z), Vector3.new(at.X, (78 + info.top) / 2, at.Z))
		end
	end
	for _, wall in info.walls do
		local across = if math.abs(wall.front.X) > 0.5 then Vector3.new(4, 0, wall.wide) else Vector3.new(wall.wide, 0, 4)
		overhead(across + Vector3.yAxis * (78 - info.top), Vector3.new(wall.at.X, (78 + info.top) / 2, wall.at.Z))
	end
	-- the barriers of the buy phase: the map's own ones that still make sense, and copies of one elsewhere
	for team, list in info.barriers do
		local side = Instance.new("Folder")
		side.Name = team
		side.Parent = parts.TeamWalls
		local from = map.TeamWalls[team]
		for _, item in list :: { any } do
			local copy: BasePart
			if typeof(item) == "Vector3" then
				local best, distance = nil, 2
				for _, one in from:GetChildren() do
					if (one.Position - item).Magnitude < distance then
						best, distance = one, (one.Position - item).Magnitude
					end
				end
				assert(best, `{name}: no {team} barrier at {item}`)
				copy = best:Clone()
			else
				copy = from:GetChildren()[1]:Clone()
				local move = item[1] * copy.CFrame:Inverse()
				local more = item[2] - copy.Size.X
				for _, inner in copy:GetDescendants() do
					if inner:IsA("BasePart") then
						inner.CFrame = move * inner.CFrame
						inner.Size += Vector3.new(more, 0, 0)
					end
				end
				copy.CFrame, copy.Size = item[1], copy.Size + Vector3.new(more, 0, 0)
				for _, line in copy:GetChildren() do -- (the border is one picture, as wide as the barrier)
					if line:IsA("Texture") and line.Name:find("^Border") then
						line.StudsPerTileU = item[2]
					end
				end
			end
			copy.Parent = side
		end
	end
	for _, spawn in map.Spawns:GetChildren() do
		local copy = spawn:Clone()
		if spawn.Name == "AttackerSpawn" then
			copy.Position = Vector3.new(info.attackers.X, spawn.Position.Y, info.attackers.Z)
		end
		copy.Parent = parts.Spawns
	end
	small.Parent = all
end
all.Parent = DEST
return all
