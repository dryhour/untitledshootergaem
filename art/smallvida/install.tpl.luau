-- Puts the small La Vida of Quickplay in ServerStorage.SmallMaps. Studio, Edit mode; safe to run again. Made by make_install.py from this
-- template and the lists of solids.py and make.py's town. MODELS are work/town_1.glb and town_2.glb, uploaded.
-- Textures, crates, barriers, signs and lamps are copies of what the big La Vida has, at their own size.
local MODELS: { number } = { --models-- }
local PARTS = "--parts--"
local PROPS = "--props--" -- what stands free in the two spawns: x, y, z, size, turn
local LOW = "--low--" -- stalls, barrels and boxes by the walls that come up to the hips (drawn only): people are stopped by them
local AREAS = "--areas--"
local ORG = Vector3.new(1880, 0, -309.5)
local town = game:GetService("ReplicatedStorage").Assets.Maps["La Vida"]
local store = game:GetService("ServerStorage")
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
map:SetAttribute("MadeBy", "art/smallvida")
map:SetAttribute("Small", true)
local folders: { [string]: Instance } = {}
for _, f in town:GetChildren() do
	if f:IsA("Folder") or f:IsA("Model") then
		local new = Instance.new(f.ClassName)
		new.Name = f.Name
		for name, value in f:GetAttributes() do
			new:SetAttribute(name, value)
		end
		if new:IsA("Model") then
			new.ModelStreamingMode = f.ModelStreamingMode
		end
		new.Parent = map
		folders[f.Name] = new
		if f.Name == "TeamWalls" then
			for _, side in f:GetChildren() do
				folders["TeamWalls/" .. side.Name] = side:Clone()
				folders["TeamWalls/" .. side.Name]:ClearAllChildren()
				folders["TeamWalls/" .. side.Name].Parent = new
			end
		end
	end
end
local sand, stone, prop
for _, p in town.Floor:GetChildren() do
	if p.Name == "Floor" then
		if p.Material == Enum.Material.Sand then
			sand = p
		else
			stone = p
		end
	end
end
for _, p in town.Walls:GetChildren() do
	if p.Name == "Prop" then
		prop = p
	end
end

-- the shape: what stops people and shots, not drawn
for _, v in rows(PARTS) do
	local folder, name, kind = v[1], (v[2]:gsub("_", " ")), v[3]
	local pos, size = at(v, 4), at(v, 7)
	local turn = CFrame.fromOrientation(math.rad(v[10]), math.rad(v[11]), math.rad(v[12]))
	local from
	if folder == "Cover" then
		for _, p in town.Cover:GetChildren() do
			if (p.Position + Vector3.new(v[10], 0, v[11]) - pos).Magnitude < 0.1 then
				from = p
			end
		end
		turn = from.CFrame.Rotation
	elseif name == "Floor" then
		from = if pos.Z > ORG.Z + (482 - 321.5) * 0.55 then sand else stone
	elseif folder == "LoadingCamera" then
		from = town.LoadingCamera
	elseif folder:find("^TeamWalls") then
		from = town.TeamWalls[folder:sub(11)]:FindFirstChild("Barriers")
	else
		from = town[folder]:FindFirstChild(name)
		if folder == "Walls" and name == "Building" then
			for _, p in town.Walls:GetChildren() do -- (the same paint: A, B or neither, in case somebody ever draws them)
				if p.Name == name and p.Position.X < pos.X + 60 and p.Position.X > pos.X - 60 then
					from = p
				end
			end
		end
	end
	assert(from, folder .. " " .. name)
	local new = from:Clone()
	new.CFrame = CFrame.new(pos) * turn
	if folder ~= "Cover" and folder ~= "LoadingCamera" then
		new.Size = size
	end
	for _, d in new:GetDescendants() do -- the panes of a barrier
		if d:IsA("BasePart") then
			d.Size = Vector3.new(size.X, size.Y, d.Size.Z)
			d.CFrame = new.CFrame
		end
	end
	new.Parent = folders[folder] or map
end
for _, v in rows(PROPS) do
	if v[4] >= 1 then -- sunshade poles stay thin air, as on the big map
		local new = prop:Clone()
		new.Size, new.CFrame = at(v, 4), CFrame.new(ORG + at(v, 1)) * CFrame.Angles(0, v[7], 0)
		new.Parent = folders.Walls
	end
end
local roofs = town.RoofBarriers:GetChildren()[1]:Clone()
roofs.Size, roofs.CFrame = Vector3.new(329.3, roofs.Size.Y, 326), CFrame.new(1877.8, roofs.Position.Y, -309.2)
roofs.Parent = folders.RoofBarriers
local function unseen(name: string, size: Vector3, cframe: CFrame): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.CastShadow, p.CanTouch = name, true, 1, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame = size, cframe
	return p
end
local areas = Instance.new("Folder")
areas.Name = "SpawnAreas" -- where each team can still buy after the buy phase, until they walk out (MatchService)
for _, a in rows(AREAS) do
	local p = unseen(a[1], Vector3.new(a[4] - a[2], 1, a[5] - a[3]), CFrame.new((a[2] + a[4]) / 2, 1, (a[3] + a[5]) / 2))
	p.CanCollide, p.CanQuery = false, false
	p.Parent = areas
end
areas.Parent = map
-- Only people meet these (CharacterCollider.fitMap): a body touches the world from its hips up (2.72), so it would walk through the
-- planters, which are lower. Everything else is a step (1.5) or higher than the hips.
local ledges = Instance.new("Folder")
ledges.Name = "Ledges"
for _, p in folders.Walls:GetChildren() do
	if p.Name == "Prop" and p.Position.Y + p.Size.Y / 2 > 2.75 and p.Position.Y + p.Size.Y / 2 < 4 then
		local new = unseen("Ledge", Vector3.new(p.Size.X - 0.1, 3.15, p.Size.Z - 0.1), p.CFrame + Vector3.yAxis * (2.575 - p.Position.Y))
		new.AudioCanCollide = false
		local modifier = Instance.new("PathfindingModifier")
		modifier.PassThrough = true
		modifier.Parent = new
		new.Parent = ledges
	end
end
for _, v in rows(LOW) do -- (no PassThrough but for one: the bots walk round these)
	local new = unseen("Ledge", at(v, 4), CFrame.new(ORG + at(v, 1)) * CFrame.Angles(0, v[7], 0))
	new.AudioCanCollide = false
	if v[8] then
		local modifier = Instance.new("PathfindingModifier")
		modifier.PassThrough = true
		modifier.Parent = new
	end
	new.Parent = ledges
end
ledges.Parent = map

-- the look: every mesh wears what the big map's meshes of the same material wear
local near, far, any = {}, {}, {}
for _, p in town.Look:GetChildren() do
	local zone, mat = p.Name:match("^(%w-)_(%w+)$")
	if zone and p:FindFirstChildOfClass("SurfaceAppearance") then
		any[mat] = p
		if zone:sub(1, 1) == "T" then
			near[mat] = p
		elseif zone:sub(-1) ~= "2" then
			far[mat] = p
		end
	end
end
for i, id in MODELS do
	local model = game:GetService("InsertService"):LoadAsset(id)
	for k, p in model:GetDescendants() do
		if p:IsA("MeshPart") then
			local a = p.Name:split("~")
			local zone, mat = a[2]:match("^(%w-)_(%w+)$")
			local from = assert(if zone:sub(1, 1) == "T" then near[mat] or any[mat] else far[mat] or any[mat], a[2])
			p:ClearAllChildren()
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.CFrame = CFrame.new(ORG + at({ tonumber(a[3]), tonumber(a[4]), tonumber(a[5]) }, 1) / 100) * CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)
			p.Name, p.Material, p.Color, p.Reflectance = a[2], from.Material, from.Color, from.Reflectance
			p.CastShadow = from.CastShadow and zone:sub(-1) ~= "2"
			p.CollisionFidelity = Enum.CollisionFidelity.Box
			p.RenderFidelity = if zone:sub(1, 1) == "T" then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic
			from:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = p
			p.Parent = folders.Look
		end
		if k % 40 == 0 then
			task.wait()
		end
	end
	model:Destroy()
end

local holder = store:FindFirstChild("SmallMaps") or Instance.new("Folder")
holder.Name = "SmallMaps"
if holder:FindFirstChild(map.Name) then
	assert(holder[map.Name]:GetAttribute("MadeBy") == "art/smallvida")
	holder[map.Name]:Destroy()
end
map.Parent = holder
holder.Parent = store
local count = {}
for _, f in map:GetChildren() do
	table.insert(count, `{f.Name} {#f:GetDescendants()}`)
end
return table.concat(count, ", ")
