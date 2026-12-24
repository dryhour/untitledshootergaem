-- Made by art/greybox/build.py: builds the map Greybox. Only touches ReplicatedStorage.Assets.Maps.Greybox.
local Maps = game:GetService("ReplicatedStorage").Assets.Maps
local LOOKS: { [string]: any } = {
	floor = { Enum.Material.SmoothPlastic, Color3.fromRGB(95, 97, 102) },
	raised1 = { Enum.Material.SmoothPlastic, Color3.fromRGB(112, 115, 121) },
	raised2 = { Enum.Material.SmoothPlastic, Color3.fromRGB(128, 131, 138) },
	raised3 = { Enum.Material.SmoothPlastic, Color3.fromRGB(140, 143, 150) },
	dais = { Enum.Material.SmoothPlastic, Color3.fromRGB(122, 125, 132) },
	ramp = { Enum.Material.SmoothPlastic, Color3.fromRGB(104, 107, 114) },
	wall = { Enum.Material.SmoothPlastic, Color3.fromRGB(150, 152, 158) },
	pillar = { Enum.Material.SmoothPlastic, Color3.fromRGB(74, 77, 84) },
	cover = { Enum.Material.SmoothPlastic, Color3.fromRGB(164, 166, 172) },
	crate = { Enum.Material.Wood, Color3.fromRGB(108, 88, 75) },
	breakable = { Enum.Material.Plaster, Color3.fromRGB(178, 170, 154) },
	siteA = { Enum.Material.SmoothPlastic, Color3.fromRGB(196, 132, 84) },
	siteB = { Enum.Material.SmoothPlastic, Color3.fromRGB(86, 134, 188) },
}
local DATA = [[
#Floor|Floor|P|floor
169.05 0.5 -45.9 81.9 1 73.8
0.3 0.5 -0.15 77.4 1 63.3
-11.55 0.5 111.15 234.9 1 20.7
-0.15 0.5 140.85 63.9 1 38.7
-6.45 0.5 66.45 65.1 1 35.7
-111.3 0.5 72.9 35.4 1 55.8
-71.4 0.5 -0.3 66 1 17.4
-178.5 0.5 100.8 27 1 33.6
-53.4 0.5 34.2 15.6 1 51.6
67.2 0.5 -4.65 56.4 1 10.5
94.95 0.5 87.3 21.9 1 27
184.575 0.5 7.2 26.25 1 19.2
-77.4 0.5 52.5 32.4 1 15
-94.5 0.5 -19.5 19.8 1 21
-147 0.5 111.9 36 1 11.4
117.75 0.5 -41.25 20.7 1 18.9
-13.65 0.5 -41.7 19.5 1 19.8
15.15 0.5 40.05 21.9 1 17.1
86.7 0.5 -19.95 17.4 1 20.1
-138.6 0.5 55.8 19.2 1 18
-29.55 0.5 92.55 18.9 1 16.5
143.7 0.5 -91.2 17.4 1 16.8
184.2 0.5 -5.7 16.8 1 6.6
-134.1 0.5 45.9 10.2 1 1.8
#Ramps|Raised|P|raised1
-167.7 2 -47.4 85.8 4 70.8
140.85 2 54.9 113.7 4 21
-180 2 36 24 4 96
-39.9 2 -67.875 157.8 4 14.55
-221.7 2 -57.6 22.2 4 50.4
26.85 2 -56.1 100.5 4 9
-158.1 2 42.3 19.8 4 45
76.8 2 -44.25 61.2 4 12.9
-97.8 2 -46.2 26.4 4 28.8
184.575 2 30.6 26.25 4 27.6
-75.975 2 -87.375 21.15 4 24.45
-109.8 2 -89.175 16.8 4 28.05
29.4 2 -87.375 19.2 4 24.45
-117.9 2 -40.5 13.8 4 15
58.05 2 -63.3 38.1 4 5.4
94.95 2 69.6 21.9 4 8.4
92.7 2 -34.8 29.4 4 6
-93.975 2 -78.975 14.85 4 7.65
-166.5 2 74.4 3 4 19.2
-94.5 2 -30.9 19.8 4 1.8
86.7 2 -30.9 17.4 4 1.8
62.1 2 -51.15 31.8 4 0.9
-114.9 2 -49.35 7.8 4 2.7
-114.9 2 -32.4 7.8 4 1.2
-118.5 2 -78.975 0.6 4 7.65
221.1 2.5 -45.75 22.2 5 30.9
#Ramps|Raised|P|raised2
32.925 3.5 -109.8 238.95 7 20.4
0.15 3.5 -139.875 63.9 7 39.75
98.7 3.5 -80.1 21 7 39
115.8 3.5 -71.7 13.2 7 22.2
#Ramps|Heaven|P|raised2
-122.1 3.75 -111.6 41.4 7.5 16.8
#Ramps|Heaven|P|raised3
-166.2 5.5 -104.85 44.4 11 30.3
-143.4 5.5 -111.6 1.2 11 16.8
#Walls|Building|P|wall
105.225 13.5 22.5 132.45 27 43.8
55.05 13.5 72.6 57.9 27 56.4
-126.3 13.5 16.5 43.8 27 57
-61.5 13.5 -34.8 46.2 27 51.6
-66.3 13.5 80.4 54.6 27 40.8
-22.8 13.5 -87.375 85.2 27 24.45
63.6 13.5 -82.8 49.2 27 33.6
-82.8 13.5 26.7 43.2 27 36.6
-147 13.5 85.5 36 27 41.4
111.75 13.5 -15.6 32.7 27 32.4
21.15 13.5 -41.7 50.1 27 19.8
62.1 13.5 -23.85 31.8 27 27.9
-20.7 13.5 40.05 49.8 27 17.1
-195 13.5 55.8 6 27 135.6
3 13.5 92.55 46.2 27 16.5
95.25 13.5 -123 126.3 27 6
-158.1 13.5 3.9 19.8 27 31.8
-144.9 13.5 -123 99 27 6
154.8 13.5 68.4 97.8 27 6
-80.55 13.5 124.5 96.9 27 6
-131.1 13.5 -93 25.8 27 20.4
71.85 13.5 124.5 80.1 27 6
102.6 13.5 -56.1 51 27 9
-0.15 13.5 163.2 75.9 27 6
0.15 13.5 -162.75 75.9 27 6
200.7 13.5 28.2 6 27 74.4
122.1 13.5 -91.2 25.8 27 16.8
-30.9 13.5 -46.2 15 27 28.8
149.775 13.5 -4.2 43.35 27 9.6
-114.6 13.5 -21.9 20.4 27 19.8
184.2 13.5 -85.8 63.6 27 6
-160.5 13.5 120.6 63 27 6
-207.6 13.5 -85.8 62.4 27 6
-62.175 13.5 -123 60.75 27 6
-235.8 13.5 -54.6 6 27 56.4
108.9 13.5 96.45 6 27 50.1
235.2 13.5 -45.75 6 27 42.9
-98.4 13.5 -101.4 6 27 37.2
-89.55 13.5 -101.4 6 27 37.2
-121.8 13.5 -65.4 6 27 34.8
35.1 13.5 -142.875 6 27 33.75
-34.8 13.5 -142.875 6 27 33.75
34.8 13.5 143.85 6 27 32.7
-35.1 13.5 143.85 6 27 32.7
155.4 13.5 -104.4 6 27 31.2
-191.4 13.5 -104.4 6 27 31.2
32.55 13.5 37.95 12.9 27 12.9
-42 13.5 19.95 7.2 27 23.1
213 13.5 -16.65 6 27 27.3
-213.6 13.5 -19.2 6 27 26.4
42.6 13.5 -20.85 7.2 27 21.9
221.1 13.5 -64.2 22.2 27 6
224.1 13.5 -27.3 16.2 27 6
-224.7 13.5 -29.4 16.2 27 6
213 13.5 -75 6 27 15.6
-149.7 13.5 -86.25 11.4 27 6.9
-114.9 13.5 -55.65 7.8 27 9.9
-204.3 13.5 -9 12.6 27 6
-42.3 13.5 54.3 6.6 27 11.4
82.65 13.5 -63.3 11.1 27 5.4
103.05 13.5 -51.15 50.1 27 0.9
206.85 13.5 -6 6.3 27 6
195.15 13.5 -5.7 5.1 27 6.6
173.625 13.5 -5.7 4.35 27 6.6
-132 13.5 125.55 6 27 3.9
125.25 13.5 -62.4 5.7 27 3.6
125.25 13.5 -81 5.7 27 3.6
-93.975 13.5 -85.8 2.85 27 6
-143.7 13.5 45.9 9 27 1.8
-182.4 13.5 -89.25 12 27 0.9
-121.8 13.5 -32.4 6 27 1.2
-49.5 13.5 -117.6 5.4 27 4.8
-49.5 13.5 -101.7 5.4 27 4.2
49.5 13.5 -117.6 5.4 27 4.8
49.5 13.5 -101.7 5.4 27 4.2
-49.5 13.5 103.2 5.4 27 4.8
-49.5 13.5 119.55 5.4 27 3.9
49.5 13.5 103.2 5.4 27 4.8
49.5 13.5 119.55 5.4 27 3.9
-111.15 13.5 60 2.1 27 30
-14.1 13.5 -3 16.2 27 22.8
27.6 13.5 4.2 22.8 27 6
#Walls|Pillar|P|pillar
-174.45 13.5 -48 20.7 27 19.2
-141.6 13.5 -41.1 7.2 27 23.4
169.65 13.5 -63 37.5 27 14.4
#Ramps|Heaven|P|raised3
-165.9 5.5 -86.25 21 11 6.9
#Ramps|Raised|P|raised2
125.25 3.5 -71.7 5.7 7 15
#Walls|Parapet|P|wall
-165.9 12.1 -83.55 21 2.2 1.5
127.35 8.1 -71.7 1.5 2.2 15
#Walls|Building|C|wall
63 13.5 -58.35 -28.2 27 15.3
58.5 13.5 -44.7 24.6 27 -13.8
-17.7 13.5 58.8 42.6 27 20.4
3 13.5 73.05 -46.2 27 -22.5
#Ramps|Ramp|W|ramp
-75.975 5.5 -91.2 21.15 3 16.8 180
29.4 5.5 -91.2 19.2 3 16.8 180
143.7 4 -91.2 17.4 6 16.8 180
-109.8 5.75 -93.6 16.8 3.5 19.2 180
-132.6 9.25 -111.6 16.8 3.5 20.4 270
-13.65 2.5 -48.6 19.5 3 19.2 180
86.7 2.5 -21.6 17.4 3 16.8 180
-94.5 2.5 -21.6 19.8 3 16.8 180
117.75 2.5 -41.25 18.9 3 20.7 270
-139.5 2.5 55.8 18 3 17.4 270
-178.5 2.5 93 27 3 18 180
184.575 2.5 7.8 26.25 3 18
94.95 2.5 82.8 21.9 3 18 180
203.7 3 -56.4 9.6 4 12.6 90
#Ramps|Raised|P|dais
-176.25 4.5 -48 44.7 1 42
#Ramps|Ledge|P|raised1
9.9 2.8 -27.9 27 3.6 7.8
-9.45 2.8 28.05 27.3 3.6 6.9
#Cover|FullCover|P|cover
-156.6 6.5 -68.1 13.2 5 12.6
#Cover|HalfCover|P|cover
-190.2 6.7 -57.9 16.8 3.4 4.2
-196.2 6.7 -42.3 4.8 3.4 27
153.3 2.8 -42.3 4.8 3.6 27
-129.6 5.5 -14.7 9.6 3 5.4
-189.3 5.5 24.6 5.4 3 14.4
-120.3 2.5 47.25 15 3 4.5
-35.4 2.5 -19.8 6 3 6
36.3 2.5 28.8 5.4 3 5.4
3 2.5 -12 2.4 3 2.4
109.05 8.5 -117.15 10.5 3 5.7
187.2 2.5 -80.4 14.4 3 4.8
194.85 5.5 24.6 5.7 3 14.4
#Cover|FullCover|P|crate
-208.05 6.5 -80.55 5.1 5 4.5
-208.05 11.5 -80.55 5.1 5 4.5
-208.05 6.5 -76.05 5.1 5 4.5
-202.95 6.5 -80.55 5.1 5 4.5
-202.95 11.5 -80.55 5.1 5 4.5
-202.95 6.5 -76.05 5.1 5 4.5
-197.85 6.5 -80.55 5.1 5 4.5
-197.85 6.5 -76.05 5.1 5 4.5
-192.75 6.5 -80.55 5.1 5 4.5
-192.75 6.5 -76.05 5.1 5 4.5
-230.1 6.5 -64.875 5.4 5 4.65
-230.1 11.5 -64.875 5.4 5 4.65
-230.1 6.5 -60.225 5.4 5 4.65
-230.1 11.5 -60.225 5.4 5 4.65
-230.1 6.5 -55.575 5.4 5 4.65
-230.1 6.5 -50.925 5.4 5 4.65
-224.7 6.5 -64.875 5.4 5 4.65
-224.7 6.5 -60.225 5.4 5 4.65
-224.7 6.5 -55.575 5.4 5 4.65
-224.7 6.5 -50.925 5.4 5 4.65
-132 6.5 -24.6 4.8 5 4.8
-132 6.5 -19.8 4.8 5 4.8
-127.2 6.5 -24.6 4.8 5 4.8
-127.2 11.5 -24.6 4.8 5 4.8
-127.2 6.5 -19.8 4.8 5 4.8
-127.2 11.5 -19.8 4.8 5 4.8
14.4 9.5 -156.15 4.8 5 4.5
14.4 9.5 -151.65 4.8 5 4.5
19.2 9.5 -156.15 4.8 5 4.5
19.2 9.5 -151.65 4.8 5 4.5
-19.425 3.5 152.4 4.95 5 4.8
-19.425 3.5 157.2 4.95 5 4.8
-19.425 8.5 157.2 4.95 5 4.8
-14.475 3.5 152.4 4.95 5 4.8
-14.475 3.5 157.2 4.95 5 4.8
14.175 3.5 152.4 4.95 5 4.8
14.175 3.5 157.2 4.95 5 4.8
19.125 3.5 152.4 4.95 5 4.8
19.125 3.5 157.2 4.95 5 4.8
19.125 8.5 157.2 4.95 5 4.8
-126.75 3.5 82.275 4.5 5 4.35
-126.75 8.5 82.275 4.5 5 4.35
-126.75 3.5 86.625 4.5 5 4.35
-122.25 3.5 82.275 4.5 5 4.35
-122.25 3.5 86.625 4.5 5 4.35
130.8 3.5 -15.75 4.8 5 4.5
130.8 8.5 -15.75 4.8 5 4.5
130.8 3.5 -11.25 4.8 5 4.5
130.8 8.5 -11.25 4.8 5 4.5
135.6 3.5 -15.75 4.8 5 4.5
135.6 3.5 -11.25 4.8 5 4.5
140.4 3.5 -15.75 4.8 5 4.5
140.4 3.5 -11.25 4.8 5 4.5
145.2 3.5 -15.75 4.8 5 4.5
145.2 3.5 -11.25 4.8 5 4.5
225 7.5 -36.825 4.8 5 4.35
225 7.5 -32.475 4.8 5 4.35
229.8 7.5 -36.825 4.8 5 4.35
229.8 7.5 -32.475 4.8 5 4.35
#Cover|Breakable|P|breakable
-97.8 9.5 -55.65 26.4 11 2.4
#Walls|Building|P|wall
-97.8 21 -55.65 26.4 12 9.9
#Floor|ASite|P|siteA
-173.85 5.05 -32.7 39.9 0.1 11.4
#Floor|Site|P|siteA
-189.3 5.05 -47.1 9 0.1 17.4
-159 5.05 -50.1 10.2 0.1 23.4
-179.7 5.05 -64.5 33 0.1 9
#Floor|BSite|P|siteB
175.5 1.05 -39.6 39.6 0.1 32.4
#Floor|Site|P|siteB
191.85 1.05 -60.9 6.9 0.1 10.2
#TeamWalls/Attacker|Barriers|B|
-111.3 14 97.5 36 26 3
-143.4 14 111.9 12 26 3 90
15.15 14 34.8 22.5 26 3
94.95 14 98.1 22.5 26 3
#TeamWalls/Defender|Barriers|B|
-180 14 -8.7 24.6 26 3
-13.65 14 -34.8 20.1 26 3
184.2 14 -5.7 17.4 26 3
-94.5 14 -10.8 20.4 26 3
86.7 14 -11.4 18 26 3
#Spawns|DefenderSpawn|S|
0 7.1 -136.2 14 0.2 14 180
#Spawns|AttackerSpawn|S|
0 1.1 135.6 14 0.2 14
#Callouts|Heaven|T|
-166.8 13 -106.2 2 2 2
#Callouts|A Link|T|
-93.6 6 -72.6 2 2 2
#Callouts|CT Mid|T|
-0.6 6 -67.2 2 2 2
#Callouts|Vent|T|
-94.8 6 -39.6 2 2 2
#Callouts|A Short|T|
-78.6 3 0 2 2 2
#Callouts|Mid|T|
0 3 -1.2 2 2 2
#Callouts|B Link|T|
107.4 9 -73.2 2 2 2
#Callouts|B Connector|T|
98.4 6 -41.4 2 2 2
#Callouts|A Main|T|
-135.6 3 55.2 2 2 2
#Callouts|Mid Main|T|
-6.6 3 66.6 2 2 2
#Callouts|B Main|T|
140.4 6 55.2 2 2 2
#Signs|Sign A|G|siteA
-204.6 19 -82.68 12 7 0.2 180
#Signs|Sign B|G|siteB
169.2 17 -82.68 12 7 0.2 180
]]
local old = Maps:FindFirstChild("Greybox")
assert(not old or old:GetAttribute("MadeBy") == "art/greybox", "a map of that name somebody else made: left alone")
local map = Instance.new("Folder")
map.Name = "Greybox"
map:SetAttribute("MadeBy", "art/greybox")
local function under(path: string): Instance
	local at: Instance = map
	for name in path:gmatch("[^/]+") do
		local found = at:FindFirstChild(name)
		if not found then
			found = Instance.new("Folder")
			found.Name = name
			found.Parent = at
		end
		at = found
	end
	return at
end
for _, name in { "Floor", "Walls", "Cover", "Ramps", "Signs", "Spawns", "TeamWalls/Attacker", "TeamWalls/Defender", "Callouts" } do
	under(name)
end
local MIDDLE = Vector3.new(2500, 0, -310)
local folder, name, kind, look = map :: Instance, "", "", nil :: any
for line in DATA:gmatch("[^\n]+") do
	if line:sub(1, 1) == "#" then
		local f = line:sub(2):split("|")
		folder, name, kind, look = under(f[1]), f[2], f[3], LOOKS[f[4]]
		continue
	end
	local n = {}
	for i, text in line:split(" ") do
		n[i] = tonumber(text) :: number
	end
	local size = Vector3.new(n[4], n[5], n[6])
	local at = CFrame.new(MIDDLE + Vector3.new(n[1], n[2], n[3])) * CFrame.Angles(0, math.rad(n[7] or 0), 0)
	local part: any
	if kind == "P" or kind == "W" then
		part = Instance.new(if kind == "W" then "WedgePart" else "Part")
	elseif kind == "C" then -- fills a corner: a wedge on its side. The signs of the size say which way it goes from the right angle
		part = Instance.new("WedgePart")
		local a, b = Vector3.xAxis * math.sign(size.X), Vector3.zAxis * math.sign(size.Z)
		at = CFrame.fromMatrix(at.Position, a:Cross(-b), a, -b)
		size = Vector3.new(size.Y, math.abs(size.X), math.abs(size.Z))
	elseif kind == "B" then
		part = Maps.Chorus.TeamWalls.Attacker:FindFirstChild("Barriers"):Clone()
		for _, pane in part:GetChildren() do
			if pane:IsA("BasePart") then
				pane.Size = Vector3.new(size.X, size.Y, pane.Size.Z)
				pane.CFrame = at
			end
		end
	elseif kind == "S" then
		part = Maps.Chorus.Spawns[name]:Clone()
	elseif kind == "G" then
		part = Maps.Tutorial.Signs["Sign B"]:Clone()
		part:FindFirstChildWhichIsA("TextLabel", true).Text = name:sub(-1)
	else
		part = Maps.Chorus.Callouts.Mid:Clone()
	end
	part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, at
	if look then
		part.Color = look[2]
		if kind ~= "G" then
			part.Material = look[1]
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		end
	end
	part.Parent = folder
end
local roofs = Maps.Chorus.RoofBarriers:Clone()
roofs.Roofs.Size = Vector3.new(497, 52, 351.95)
roofs.Roofs.CFrame = CFrame.new(2499.7, 52, -309.775)
roofs.Parent = map
local camera = Maps.Towers.LoadingCamera:Clone() -- what the loading screen looks from
camera.CFrame = CFrame.lookAt(MIDDLE + Vector3.new(-190, 150, 215), MIDDLE + Vector3.new(-10, 0, -5))
camera.Parent = map
if old then
	old:Destroy()
end
map.Parent = Maps
local count = 0
for _, d in map:GetDescendants() do
	count += if d:IsA("BasePart") then 1 else 0
end
return `Greybox: {count} parts, {#map:GetDescendants()} instances`
