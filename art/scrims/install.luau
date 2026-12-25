-- Dresses the 1v1 map (Assets.Maps.Scrims) in Nuked Town's look. Run in Studio's Edit mode; safe to run again.
-- The grey parts stay where they are, solid but not drawn. MODEL is art/towers/roblox/scrims.glb (build.py, export.py); the
-- textures, the crates and everything on the skyline are copies of what Nuked Town has. PIECES is pieces.txt; BAYS and PROPS come from stats2.json and props.json.
local MODEL, OFF = 132808072452303, Vector3.new(304, 0, 0)
local PIECES = "M1 AttackerSpawn WallConcrete -307 1.1 -309.5;M2 Brick_0_0 BrickPave -353.32 5.479 -399.63;M3 Brick_1_0 BrickPave -213.455 11.331 -390.231;M4 Brick_1_1 BrickPave -281.875 5.929 -278.06;M5 BSite PatioTile -209 2.2 -380;M6 DefenderSpawn WallConcrete -238 1.1 -440;M7 Details_0_0 Kit -374.793 19.602 -432.666;M8 Details_0_1 Kit -369.249 20.67 -393.105;M9 Details_1_0 Kit -308.65 18.264 -458.148;M10 Details_1_1 Kit -309.641 19.18 -365.053;M11 Details_1_2 Kit -295.1 17.247 -295.292;M12 Details_2_0 Kit -209.42 17.932 -457.474;M13 Details_2_1 Kit -206.95 18.677 -363.056;M14 Details_2_2 Kit -219.67 16.311 -306.235;M15 Floor Ground -304 0.5 -309.5;M16 PatchDark Ground_0_7__0_7__0_72_ -273.156 1.03 -397.207;M17 PatchDust Ground_1__0_93__0_82_ -273.186 1.03 -385.61;M18 Patio Patio -213.112 4.404 -377.973;M19 PatioTop PatioTile -223 7.04 -394.35;M20 Ramp BrickPave -326.5 9 -365;M21 Ramp_001 BrickPave -375.54 5 -422.87;M22 Ramp_002 PatioTile -214 2.2 -355;M23 Ramp_003 BrickPave -344 8.97 -370;M24 Ramp_004 BrickPave -368.315 9 -390.64;M25 Roof_0_0 WallConcrete -369.5 17.424 -392;M26 Roof_0_1 WallConcrete -390 24.916 -270;M27 Roof_1_0 WallConcrete -265 15.888 -420.5;M28 Roof_1_1 WallConcrete -249 14 -270;M29 Shell_WallBlock_0_0_0 WallBlock -387.25 14.82 -451.665;M30 Shell_WallBlock_0_1_0 WallBlock -218 18.655 -420;M31 Shell_WallBlock_0_1_1 WallBlock -246.25 13 -290.25;M32 Shell_WallBrick_0_0_0 WallBrick -315.6 14.3 -386.667;M33 Shell_WallBrick_0_1_0 WallBrick -192.5 17.355 -438.5;M34 Shell_WallConcrete_0_0_0 WallConcrete -374.101 13 -394.783;M35 Shell_WallConcrete_0_0_1 WallConcrete -316.75 15.4 -294.167;M36 Shell_WallConcrete_0_1_0 WallConcrete -224.375 17.054 -442.5;M37 Shell_WallConcrete_2_0_0 WallConcrete_0_92__0_89__0_83_ -357.576 14.8 -432.549;M38 Shell_WallConcrete_2_0_1 WallConcrete_0_92__0_89__0_83_ -325 18.733 -284;M39 Shell_WallConcrete_2_1_0 WallConcrete_0_92__0_89__0_83_ -229.225 18.637 -402.917;M40 Shell_WallConcrete_2_1_1 WallConcrete_0_92__0_89__0_83_ -195.75 15.4 -312.25;M41 Shell_WallPlaster_0_0_0 WallPlaster -330.6 19.697 -446.761;M42 Shell_WallPlaster_0_1_0 WallPlaster -285.6 16.908 -415.055;M43 Shell_WallPlaster_0_1_1 WallPlaster -285.25 15.549 -289;M44 Shell_WallPlaster_1_0_0 WallPlaster_0_86__0_92__0_88_ -361.955 19.762 -405.974;M45 Shell_WallPlaster_1_1_0 WallPlaster_0_86__0_92__0_88_ -220.5 18.553 -397.333;M46 Shell_WallPlaster_1_1_1 WallPlaster_0_86__0_92__0_88_ -233.024 19.767 -296;M47 Shell_WallPlaster_3_0_0 WallPlaster_1__0_88__0_74_ -339.65 17.436 -356.716;M48 Shell_WallPlaster_3_1_0 WallPlaster_1__0_88__0_74_ -224 17.19 -458.5"
local BAYS = "-164.25 13 -410 -90 20 24 0.5;-164.25 13 -370 -90 20 24 0.5;-306.25 13 -278.25 0 19.5 24 0.5;-246.25 13 -290.25 0 18.5 24 0.5;-319.357 13 -425.31 -24.999 19.453 24 0.5;-367.436 13 -437.812 65.001 13.078 24 0.449;-344.1 13 -360.25 0 15.8 24 0.5;-333.75 13 -325 -90 23.334 24 0.5;-172.9 13 -340.225 0 17.8 24 0.45;-184.25 13 -313.75 -90 17.5 24 0.5;-197.25 13 -305.25 0 26.5 24 0.5;-237.225 13 -296.4 -90 12.8 24 0.45;-285.4 13 -339.775 0 16.8 24 0.45;-264.875 13 -496.75 0 20.25 24 0.5;-224.375 13 -496.75 0 20.25 24 0.5;-283.9 13 -350.225 0 19.8 24 0.45;-253.75 13 -330.85 -90 17.3 24 0.5;-333.775 13 -391.1 -90 17.8 24 0.45;-344 13 -379.775 0 15.6 24 0.45;-322.1 13 -399.775 0 23.8 24 0.45;-284 13 -430.225 0 15.6 24 0.45;-284 13 -399.775 0 15.6 24 0.45;-294.225 13 -415 -90 25.6 24 0.45;-264 13 -400.225 0 15.6 24 0.45;-264 13 -374.775 0 15.6 24 0.45;-385.75 13 -451.666 -90 16.669 24 0.5;-374.101 13 -394.783 -70.001 22.789 24 0.5;-367.845 13 -417.058 -70 24.8 24 0.5;-194.25 11 -468.125 -90 19.25 20 0.5;-194.175 23 -441.167 -90 22.333 4 0.35;-274.75 13 -487.75 -90 18.5 24 0.5;-374.9 13 -459.75 0 22.2 24 0.5;-330.5 13 -459.75 0 22.2 24 0.5;-287.2 13 -459.75 0 20 24 0.5;-264 13 -359.225 0 15.6 24 0.45;-209 23 -430.175 0 30 4 0.35;-209 23 -419.825 0 30 4 0.35;-214.5 13 -336.225 0 22.6 24 0.45;-214.5 13 -325.775 0 22.6 24 0.45"
local PROPS = "Antenna -286.01 29.45 -200.01 22.918 2.3 9 0.13;Antenna -342 29.45 -300.01 0 2.3 9 0.13;Antenna -424 29.45 -310.01 0 2.3 9 0.13;Antenna -274.01 29.45 -420.01 57.296 2.3 9 0.13;Antenna -212 29.45 -262.01 0 2.3 9 0.13;BlockA -453 30.99 -402 90 24 12 14;BlockA -155 30.99 -134 -90 24 12 14;BlockA -155 30.99 -236 -90 24 12 14;BlockA -155 30.99 -260 -90 24 12 14;BlockA -155 30.99 -314 -90 24 12 14;BlockA -155 30.99 -338 -90 24 12 14;BlockA -155 30.99 -362 -90 24 12 14;BlockA -412 30.99 -508 0 24 12 14;BlockA -350 30.99 -508 0 24 12 14;BlockA -216 30.99 -508 0 24 12 14;BlockA -176 30.99 -508 0 24 12 14;BlockA -382 30.99 -121.92 180 24 12 14;BlockA -352 30.99 -121.86 180 24 12 14;BlockA -280 30.99 -121.74 180 24 12 14;BlockB -453 36.97 -166 90 24 23.96 14;BlockB -453 36.97 -190 90 24 23.96 14;BlockB -453 36.97 -252 90 24 23.96 14;BlockB -453 36.97 -276 90 24 23.96 14;BlockB -453 36.97 -348 90 24 23.96 14;BlockB -453 36.97 -378 90 24 23.96 14;BlockB -155 36.97 -158 -90 24 23.96 14;BlockB -155 36.97 -188 -90 24 23.96 14;BlockB -155 36.97 -212 -90 24 23.96 14;BlockB -155 36.97 -290 -90 24 23.96 14;BlockB -155 36.97 -386 -90 24 23.96 14;BlockB -278 36.97 -508 0 24 23.96 14;BlockB -328 36.97 -121.82 180 24 23.96 14;BlockB -304 36.97 -121.78 180 24 23.96 14;BlockB -212 36.97 -121.63 180 24 23.96 14;BlockC -453 36.99 -138 90 32 24 14;BlockC -453 36.99 -218 90 32 24 14;BlockC -453 36.99 -304 90 32 24 14;BlockC -384 36.99 -508 0 32 24 14;BlockC -322 36.99 -508 0 32 24 14;BlockC -416 36.99 -121.97 180 32 24 14;BlockC -246 36.99 -121.69 180 32 24 14;BlockD -453 42.91 -328 90 16 35.84 14;BlockD -298 42.91 -508 0 16 35.84 14;BlockD -252 42.91 -508 0 16 35.84 14;BlockD -236 42.91 -508 0 16 35.84 14;BlockD -196 42.91 -508 0 16 35.84 14;BlockD -156 42.91 -508 0 16 35.84 14;CollapsedC -351.45 43.51 -241.77 0 17.11 37.05 16.45;CollapsedC -392.77 43.51 -241.55 90 17.11 37.05 16.45;CollapsedC -255.23 43.51 -255.45 -90 17.11 37.05 16.45;CollapsedC -368.77 43.51 -302.55 90 17.11 37.05 16.45;CollapsedC -256.45 43.51 -187.77 0 17.11 37.05 16.45;CollapsedC -325.55 43.51 -411.23 180 17.11 37.05 16.45;CollapsedC -371.45 43.51 -474.77 0 17.11 37.05 16.45;CollapsedC -428.45 43.51 -438.77 0 17.11 37.05 16.45;CollapsedC -175.45 43.51 -438.77 0 17.11 37.05 16.45;CollapsedC -477.98 51.79 -240.11 68.755 25.66 55.58 24.68;CollapsedC -127.42 51.79 -328.56 -68.755 25.66 55.58 24.68;CollapsedC -292.99 51.79 -546.25 5.729 25.66 55.58 24.68;CollapsedC -404.34 49.94 -93.85 166.158 23.95 51.87 23.04;CollapsedC -133.56 49.94 -453.94 -80.214 23.95 51.87 23.04;CollapsedR -351.06 44.31 -241.58 0 17.43 41.34 16.7;CollapsedR -392.58 44.31 -241.94 90 17.43 41.34 16.7;CollapsedR -255.42 44.31 -255.06 -90 17.43 41.34 16.7;CollapsedR -368.58 44.31 -302.94 90 17.43 41.34 16.7;CollapsedR -256.06 44.31 -187.58 0 17.43 41.34 16.7;CollapsedR -325.94 44.31 -411.42 180 17.43 41.34 16.7;CollapsedR -371.06 44.31 -474.58 0 17.43 41.34 16.7;CollapsedR -428.06 44.31 -438.58 0 17.43 41.34 16.7;CollapsedR -175.06 44.31 -438.58 0 17.43 41.34 16.7;Heap -345.88 26.13 -205.75 0 11.84 4.39 10.12;Heap -352.94 26.13 -333.03 57.296 11.84 4.39 10.12;Heap -259.98 26.13 -242.52 114.592 11.84 4.39 10.12;Heap -341.85 26.13 -413.38 34.377 11.84 4.39 10.12;Heap -217.65 26.13 -257.91 51.566 11.84 4.39 10.12;Minaret -476 54 -345 0 12.55 108 13.2;Minaret -126 54 -215 0 12.55 108 13.2;Minaret -324 54 -545 0 12.55 108 13.2;Tank -292 29.2 -190 0 4.3 8.5 4.3;Tank -392 29.2 -227 0 4.3 8.5 4.3;Tank -429 29.2 -318 0 4.3 8.5 4.3;TowerA -509 46.98 -190 11.459 32 95.96 24;TowerA -494 46.98 -520 40.107 32 95.96 24;TowerA -194 46.98 -570 -5.729 32 95.96 24;TowerA -99 46.98 -270 6.875 32 95.96 24;TowerA -254 46.98 -48 0 32 95.96 24;TowerB -526 59 -300 5.729 24 120 24;TowerB -274 59 -590 0 24 120 24;TowerB -86 59 -390 -5.729 24 120 24;TowerB -154 59 -60 17.189 24 120 24;TowerB -454 59 -50 -11.459 24 120 24;TowerC -504 34.96 -400 -5.729 40 71.92 24;TowerC -374 34.96 -575 2.865 40 71.92 24;TowerC -99 34.96 -500 34.377 40 71.92 24;TowerC -89 34.96 -160 0 40 71.92 24;TowerC -354 34.96 -55 5.729 40 71.92 24;Wire -241 24.12 -331.12 180 28.19 1.4 0.34;Wire -382.43 24.12 -438.29 -90 46.95 1.4 0.34;Wire -365.77 24.12 -391.62 20 15.28 1.4 0.34;Wire -308.43 24.12 -440.5 -90 42.18 1.4 0.34;Wire -269.25 24.12 -305 90 32.5 1.4 0.34;Wire -301 24.12 -405.12 180 15.28 1.4 0.34;Wire -316.1 24.12 -443.52 65 39.23 1.4 0.34;Wire -192.5 24.12 -335.75 180 18.51 1.4 0.34;Wire -205.96 24.12 -315.5 90 22.81 1.4 0.34;Wire -377.46 24.12 -423.74 20 15.28 1.4 0.34;Wire -339.12 24.12 -370 -90 21.74 1.4 0.34;Wire -264 24.12 -425.12 180 21.74 1.4 0.34;Wire -315 24.12 -345.12 180 41.11 1.4 0.34"
local maps = game:GetService("ReplicatedStorage").Assets.Maps
local map, town = maps.Scrims, maps["Nuked Town"]
local SKIN = { -- what each material of the model is copied from
	WallConcrete = "Roof_0_0", WallConcrete_0_92__0_89__0_83_ = "Shell_WallConcrete_0_0_0", WallPlaster = "Shell_WallPlaster_1_0_0",
	WallPlaster_1__0_88__0_74_ = "Shell_WallPlaster_2_0_0", WallPlaster_0_86__0_92__0_88_ = "Shell_WallPlaster_3_0_0", WallBlock = "Shell_WallBlock_1_0_0",
	WallBrick = "Shell_WallBrick_1_0_0", Kit = "Details_0_0", BrickPave = "Brick_0_0", PatioTile = "BSite", Patio = "Patio", Ground = "Floor",
	Ground_0_7__0_7__0_72_ = "PatchDark", Ground_1__0_93__0_82_ = "PatchDust",
}
local look = Instance.new("Model")
look.Name = "Look"
local function still(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end
local pieces = {}
for row in PIECES:gmatch("[^;]+") do
	local v = row:split(" ")
	pieces[v[1]] = v
end
local model = game:GetService("InsertService"):LoadAsset(MODEL)
for _, p in model:GetDescendants() do
	if p:IsA("MeshPart") then
		local a = pieces[p.Name]
		local from = town.Look:FindFirstChild(SKIN[a[3]])
		p:ClearAllChildren()
		still(p)
		p.CFrame = CFrame.new(Vector3.new(tonumber(a[4]), tonumber(a[5]), tonumber(a[6]))) * CFrame.Angles(0, math.pi, 0)
		p.Name, p.Material, p.Color, p.Reflectance = a[2], from.Material, from.Color, from.Reflectance
		p.CastShadow = a[2]:find("^Shell") ~= nil or a[2]:find("^Roof") ~= nil or a[2] == "Patio"
		pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end)
		from:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = p
		p.Parent = look
	end
end
model:Destroy()
for row in PROPS:gmatch("[^;]+") do
	local v = row:split(" ")
	local p = town.Look:FindFirstChild(v[1]):Clone()
	still(p)
	p.Size = Vector3.new(tonumber(v[6]), tonumber(v[7]), tonumber(v[8]))
	p.CFrame = CFrame.new(tonumber(v[2]), tonumber(v[3]), tonumber(v[4])) * CFrame.Angles(0, math.rad(tonumber(v[5])) + math.pi, 0)
	p.Parent = look
end
if map:FindFirstChild("Look") then
	map.Look:Destroy()
end
look.Parent = map
-- the grey parts: there, but not drawn (not see-through: the map on screen reads them)
for _, folder in { "Floor", "Walls", "Ramps", "Spawns" } do
	for _, p in map[folder]:GetChildren() do
		if p:GetAttribute("Bay") then
			p:Destroy()
		elseif p:IsA("BasePart") and p.Transparency < 1 and not p:FindFirstChild("NotDrawn") then
			local mesh = Instance.new("BlockMesh")
			mesh.Name, mesh.Scale = "NotDrawn", Vector3.zero
			mesh.Parent = p
		end
	end
end
-- where a house front stands half a stud out from its wall
for row in BAYS:gmatch("[^;]+") do
	local v = table.create(7)
	for n in row:gmatch("%S+") do
		table.insert(v, tonumber(n))
	end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.CastShadow, p.Material = "Building", true, 1, false, Enum.Material.Concrete
	p.Size, p.CFrame = Vector3.new(v[5], v[6], v[7]), CFrame.new(v[1], v[2], v[3]) * CFrame.Angles(0, math.rad(v[4]), 0)
	p:SetAttribute("Bay", true)
	p.Parent = map.Walls
end
-- what breaks: Nuked Town's own crates and walls, on the same spots
local crates = { [6] = {}, [3] = {} }
for _, p in town.Cover:GetChildren() do
	if p.Name == "FullCover" and p.Size.X == 6 and crates[p.Size.Y] then
		crates[p.Size.Y][p.MaterialVariant] = p
	end
end
local n = 0
for _, old in map.Cover:GetChildren() do
	if old:IsA("MeshPart") then
		continue
	end
	local from
	if old.Name == "HalfCover" then
		for _, p in town.Cover:GetChildren() do
			if p.Name == "HalfCover" and (p.Position - OFF - old.Position).Magnitude < 0.1 then
				from = p
			end
		end
	else
		local at = old.Position
		local kind = crates[math.round(old.Size.Y)]
		from = if (math.round(at.X * 7 + at.Y * 3 + at.Z * 5) % 5) < 3 then kind["Towers Crate"] else kind["Towers Crate Green"]
		from = from or select(2, next(kind))
	end
	local new = from:Clone()
	new.Size, new.CFrame = old.Size, old.CFrame
	new.Parent = map.Cover
	old:Destroy()
	n += 1
end
if not map:FindFirstChild("LoadingCamera") then
	town.LoadingCamera:Clone().Parent = map
end
map.LoadingCamera.CFrame = town.LoadingCamera.CFrame - OFF - Vector3.zAxis * 6 -- (clear of the window beside it)
return `look {#look:GetChildren()}, crates and walls swapped {n}, cover {#map.Cover:GetChildren()}, walls {#map.Walls:GetChildren()}`
