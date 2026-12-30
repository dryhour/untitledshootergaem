-- Puts the small Nuked Town of Quickplay in ServerStorage.SmallMaps. Run in Studio's Edit mode; safe to run again. Made by
-- make_install.py from this template and the lists that layout.py and export.py write. MODEL is art/towers/roblox/smalltown.glb.
-- Textures, crates, the skyline, both spawns and the patio's plants are copies of what the big Nuked Town has, at their own size.
local MODEL = 71800848506081
local PARTS = "@parts@"
local PIECES = "@pieces@"
local PROPS = "@props@"
local SOLIDS = "@solids@"
local BAYS = "@bays@"
local NORTH = Vector3.new(0, 0, -85) -- the attackers' camp is that much nearer here
local town = game:GetService("ReplicatedStorage").Assets.Maps["Nuked Town"]
local store = game:GetService("ServerStorage")
local SKIN = { -- what each material of the model is copied from
	WallConcrete = "Roof_0_0", WallConcrete_0_92__0_89__0_83_ = "Shell_WallConcrete_0_0_0", WallPlaster = "Shell_WallPlaster_1_0_0",
	WallPlaster_1__0_88__0_74_ = "Shell_WallPlaster_2_0_0", WallPlaster_0_86__0_92__0_88_ = "Shell_WallPlaster_3_0_0", WallBlock = "Shell_WallBlock_1_0_0",
	WallBrick = "Shell_WallBrick_1_0_0", Kit = "Details_0_0", BrickPave = "Brick_0_0", PatioTile = "BSite", Patio = "Patio", Ground = "Floor",
	Ground_0_7__0_7__0_72_ = "PatchDark", Ground_1__0_93__0_82_ = "PatchDust", WallConcrete_1_05__0_93__0_82_ = "ASite",
	Camp = "Spawn_D1_Camp", Leaf = "Spawn_A2_Leaf", Rock = "Spawn_A2_Rock", Sand = "Spawn_A2_Sand",
}
local function rows(text: string): { { any } }
	local list = {}
	for row in text:gmatch("[^;]+") do
		local v: { any } = row:split(" ")
		for i, each in v do
			v[i] = tonumber(each) or each
		end
		table.insert(list, v)
	end
	return list
end
local function at(v: { any }, i: number): Vector3
	return Vector3.new(v[i], v[i + 1], v[i + 2])
end
local map = Instance.new("Folder")
map.Name = town.Name
for name, value in town:GetAttributes() do
	map:SetAttribute(name, value)
end
map:SetAttribute("Small", true)
local function folder(name: string): Instance
	local new = Instance.new(town[name].ClassName)
	new.Name = name
	if new:IsA("Model") then
		new.ModelStreamingMode = town[name].ModelStreamingMode
	end
	new.Parent = map
	return new
end
local look = folder("Look")
local function still(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

-- the shape: what stops people and shots, not drawn
local folders = {}
for _, name in { "Floor", "Walls", "Ramps", "Spawns", "Cover", "Signs", "Callouts", "TeamWalls", "RoofBarriers", "ClothColliders" } do
	folders[name] = folder(name)
end
local wall, prop
for _, p in town.Walls:GetChildren() do
	if p.Name == "Building" and p.Transparency == 0 and p.Material == Enum.Material.Concrete and p:IsA("Part") and p.Shape == Enum.PartType.Block then
		wall = p
	elseif p.Name == "Prop" and p.ClassName == "Part" then
		prop = p
	end
end
local crates = {}
for _, p in town.Cover:GetChildren() do
	if p.Name == "FullCover" and (p.Size - Vector3.one * 6).Magnitude < 0.01 then
		crates[p.MaterialVariant] = p
	end
end
for _, v in rows(PARTS) do
	local pos, size = at(v, 4), at(v, 7)
	local from
	if v[1] == "Cover" then
		if v[2] == "HalfCover" then
			for _, p in town.Cover:GetChildren() do
				if p.Name == "HalfCover" and (p.Size - size).Magnitude < 0.2 then
					from = p
				end
			end
		else
			from = if (math.round(pos.X * 7 + pos.Y * 3 + pos.Z * 5) % 5) < 3 then crates["Towers Crate"] else crates["Towers Crate Green"]
		end
	elseif v[1] == "Walls" then
		from = wall
	elseif v[1] == "Ramps" then
		for _, p in town.Ramps:GetChildren() do
			if p.Name == v[2] and p.ClassName == (if v[3] == "PW" then "WedgePart" else "Part") and (p.Material == Enum.Material.Concrete) == (pos.X == 90) then
				from = p
			end
		end
	else
		from = town[v[1]][v[2]]
	end
	local new = from:Clone()
	new.Size, new.CFrame = size, CFrame.new(pos) * CFrame.Angles(0, math.rad(v[10]), 0)
	new.Parent = folders[v[1]]
end
local bay
for _, p in town.Walls:GetChildren() do
	if p.Name == "Building" and p.Transparency == 1 and p.ClassName == "Part" then
		bay = p
	end
end
for _, v in rows(BAYS) do -- where a house front stands half a stud out from its wall
	local new = bay:Clone()
	new.Size, new.CFrame = at(v, 5), CFrame.new(at(v, 1)) * CFrame.Angles(0, math.rad(v[4]), 0)
	new.Parent = folders.Walls
end
for _, v in rows(SOLIDS) do
	local new = Instance.new(if v[1] == "Wedge" then "WedgePart" else "Part")
	new.Name, new.Anchored, new.Transparency, new.CastShadow = "Prop", true, 1, false
	new.TopSurface, new.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	new.Material, new.CollisionGroup = Enum.Material[v[9]], prop.CollisionGroup
	new.Size, new.CFrame = at(v, 5), CFrame.new(at(v, 2)) * CFrame.Angles(0, math.rad(v[8]), 0)
	new.Parent = folders.Walls
end
for _, p in town.Walls:GetChildren() do -- what stands in both spawns
	if p.Name == "Prop" then
		local by = if p.Position.Z > -180 and p.Position.X > -66 then NORTH elseif p.Position.Z < -430 and p.Position.X > -22 then Vector3.zero else nil
		if by then
			local new = p:Clone()
			new.CFrame += by
			new.Parent = folders.Walls
		end
	end
end
for name, cframe in { ["Sign A"] = town.Signs["Sign A"].CFrame + Vector3.new(50, 0, 0), ["Sign B"] = town.Signs["Sign B"].CFrame, ["Sign CATWALK"] = town.Signs["Sign CATWALK"].CFrame + Vector3.new(14, 0, 0) } do
	local new = town.Signs[name]:Clone()
	new.CFrame = cframe
	new.Parent = folders.Signs
end
for name, place in { Mid = Vector3.new(11, 3, -318), ["Top Mid"] = Vector3.new(12, 3, -380), ["A Link"] = Vector3.new(-39, 3, -320), ["B Link"] = Vector3.new(58, 3, -312), ["A Main"] = Vector3.new(-78, 3, -290), ["B Main"] = Vector3.new(110, 3, -312), ["B Back"] = Vector3.new(125, 3, -410) } do
	local new = town.Callouts[name]:Clone()
	new.Position = place
	new.Parent = folders.Callouts
end
local WALLS = { -- side, where the barrier stands on the big map (x, z), and here
	{ "Attacker", 95, -166, 95, -251 }, { "Attacker", -128.5, -233, -78.5, -262 }, { "Attacker", -17.5, -184, -17.5, -269 },
	{ "Defender", 45, -362.5, 45, -362.5 }, { "Defender", 110, -327, 110, -327 }, { "Defender", 58.5, -327, 58.5, -328 }, { "Defender", -89.5, -326, -39.5, -326 }, { "Defender", -34, -370, -18.5, -380 },
}
for _, side in town.TeamWalls:GetChildren() do
	local new = Instance.new(side.ClassName)
	new.Name = side.Name
	for name, value in side:GetAttributes() do
		new:SetAttribute(name, value)
	end
	new.Parent = folders.TeamWalls
	for _, p in side:GetChildren() do
		for _, w in WALLS do
			if w[1] == side.Name and math.abs(p.Position.X - w[2]) < 0.6 and math.abs(p.Position.Z - w[3]) < 0.6 then
				local b = p:Clone()
				local by = Vector3.new(w[4] - w[2], 0, w[5] - w[3])
				b.CFrame += by
				for _, c in b:GetDescendants() do
					if c:IsA("BasePart") then
						c.CFrame += by
					end
				end
				b.Parent = new
			end
		end
	end
end
local roofs = town.RoofBarriers:GetChildren()[1]:Clone()
roofs.Size, roofs.CFrame = Vector3.new(310, roofs.Size.Y, 360), CFrame.new(25, roofs.Position.Y, -355)
roofs.Parent = folders.RoofBarriers
town.LoadingCamera:Clone().Parent = map -- (it looks at B, which is where it was)
local areas = Instance.new("Folder")
areas.Name = "SpawnAreas" -- where each team can still buy after the buy phase, until they walk out (MatchService)
for _, a in { { "Attackers", -92, -255, 60, -205 }, { "Attackers", 60, -251, 112, -205 }, { "Attackers", -92, -262, -62, -255 }, { "Attackers", -30, -269, -5, -255 }, { "Attackers", -5, -264, 60, -255 }, { "Defenders", -56, -500, 50, -430 } } do
	local p = Instance.new("Part")
	p.Name, p.Transparency, p.CastShadow = a[1], 1, false
	still(p)
	p.Size, p.Position = Vector3.new(a[4] - a[2], 1, a[5] - a[3]), Vector3.new((a[2] + a[4]) / 2, 1, (a[3] + a[5]) / 2)
	p.Parent = areas
end
areas.Parent = map
@ledges@ledges(map)

-- the look
local pieces = {}
for _, v in rows(PIECES) do
	pieces[v[1]] = v
end
local model = game:GetService("InsertService"):LoadAsset(MODEL)
for _, p in model:GetDescendants() do
	local a = p:IsA("MeshPart") and pieces[p.Name]
	if a then
		local from = town.Look:FindFirstChild(SKIN[a[3]])
		p:ClearAllChildren()
		still(p)
		p.CFrame = CFrame.new(at(a, 4)) * CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)
		p.Name, p.Material, p.Color, p.Reflectance = a[2], from.Material, from.Color, from.Reflectance
		p.CastShadow = if a[2]:find("^Spawn_") then from.CastShadow else a[2]:find("^Shell") ~= nil or a[2]:find("^Roof") ~= nil or a[2] == "Patio"
		p.CollisionFidelity = Enum.CollisionFidelity.Box
		p.RenderFidelity = if a[3] == "Leaf" then Enum.RenderFidelity.Precise else from.RenderFidelity
		from:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = p
		p.Parent = look
		pieces[p.Name] = nil
	end
end
model:Destroy()
for _, v in rows(PROPS) do
	if v[1] ~= "Wire" then -- (the wires are cloth: below)
		local p = town.Look:FindFirstChild(v[1]):Clone()
		still(p)
		p.Size, p.CFrame = at(v, 6), CFrame.new(at(v, 2)) * CFrame.Angles(0, math.rad(v[5]) + math.pi, 0)
		p.Parent = look
	end
end
local WIRES = { Wire_Mid_8 = Vector3.zero, Wire_Mid_10 = Vector3.zero, Wire_Mid_11 = Vector3.zero, Wire_Mid_12 = NORTH, -- by how much each one moves
	Wire_Mid_13 = Vector3.new(7, 0, -24.6), Wire_Mid_4 = Vector3.new(7.6, 0, -36.5), Wire_Mid_6 = Vector3.new(14.5, 0, 10), Wire_Mid_9 = Vector3.new(0, 0, 24.1), Wire_Mid_2 = Vector3.new(50, 0, 0) }
local moved: { [string]: Vector3 } = {}
for _, p in town.Look:GetChildren() do
	local n = p.Name
	local by = WIRES[n]
	if n:find("^Spawn_A[13]_") or n:find("^%a+_A[13]_%d") or n == "Spawn_AF_Rock" then
		by = NORTH
	elseif n:find("^Spawn_D[12]_") or n:find("^%a+_D[12]_%d") or (n:find("_Mid_%d") and not n:find("^Wire")) then
		by = Vector3.zero
	end
	if by then
		local new = p:Clone()
		new.CFrame += by
		new.Parent = look
		moved[n] = by
	end
end
for _, p in town.ClothColliders:GetChildren() do
	local by = moved[p.Name]
	if by then
		local new = p:Clone()
		new.CFrame += by
		new.Parent = folders.ClothColliders
	end
end

local holder = store:FindFirstChild("SmallMaps") or Instance.new("Folder")
holder.Name = "SmallMaps"
if holder:FindFirstChild(map.Name) then
	holder[map.Name]:Destroy()
end
map.Parent = holder
holder.Parent = store
local count = {}
for _, f in map:GetChildren() do
	table.insert(count, `{f.Name} {#f:GetDescendants()}`)
end
return table.concat(count, ", ")
