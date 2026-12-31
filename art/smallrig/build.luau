-- Made by art/smallrig/build.py: builds the small Oilrig. Only touches ServerStorage.SmallMaps.Oilrig.
local Big = game:GetService("ReplicatedStorage").Assets.Maps["Oilrig"]
local Maps = game:GetService("ServerStorage").SmallMaps
assert(not Big:GetAttribute("Small"))
local LOOKS: { [string]: any } = {
	floor = { Enum.Material.DiamondPlate, Color3.fromRGB(122, 138, 134), "Rig Deck" },
	raised1 = { Enum.Material.DiamondPlate, Color3.fromRGB(158, 104, 88), "Rig Deck" },
	raised2 = { Enum.Material.DiamondPlate, Color3.fromRGB(138, 146, 156), "Rig Deck" },
	raised3 = { Enum.Material.DiamondPlate, Color3.fromRGB(164, 168, 172), "Rig Deck" },
	dais = { Enum.Material.DiamondPlate, Color3.fromRGB(178, 128, 76), "Rig Deck" },
	ramp = { Enum.Material.DiamondPlate, Color3.fromRGB(120, 124, 130), "Rig Deck" },
	grate = { Enum.Material.DiamondPlate, Color3.fromRGB(176, 180, 186), "Rig Grating" },
	wall = { Enum.Material.Metal, Color3.fromRGB(196, 203, 208), "Rig Steel" },
	pillar = { Enum.Material.Metal, Color3.fromRGB(58, 108, 164), "Rig Steel" },
	cover = { Enum.Material.Metal, Color3.fromRGB(190, 160, 70), "Rig Corr" },
	pocket = { Enum.Material.Metal, Color3.fromRGB(206, 104, 48), "Rig Corr" },
	crate = { Enum.Material.WoodPlanks, Color3.fromRGB(150, 120, 92), "" },
	breakable = { Enum.Material.Plaster, Color3.fromRGB(250, 246, 236), "Rig Breach" },
	siteA = { Enum.Material.DiamondPlate, Color3.fromRGB(206, 128, 66), "Rig Deck" },
	siteB = { Enum.Material.DiamondPlate, Color3.fromRGB(84, 138, 196), "Rig Deck" },
}
local DATA = [[
#Floor|Floor|P|floor
-15.9 0.5 93 226.2 1 20.4
84.3 0.5 -22.2 53.4 1 73.2
-1.8 0.5 -3 56.4 1 58.8
0 0.5 122.4 63.6 1 38.4
-5.4 0.5 55.8 56.4 1 37.2
42 0.5 -14.4 16.8 1 57.6
-115.8 0.5 72 26.4 1 21.6
117.3 0.5 18 12.6 1 40.8
120 0.5 -45.6 18 1 26.4
87 0.5 72 20.4 1 21.6
108.3 0.5 -70.8 17.4 1 24
-45 0.5 17.4 18 1 18
-12 0.5 -40.8 19.2 1 16.8
13.2 0.5 31.8 19.2 1 10.8
-23.4 0.5 78.6 20.4 1 8.4
107.4 0.5 29.4 7.2 1 18
54 0.5 -13.8 7.2 1 15.6
30 0.5 7.2 7.2 1 14.4
126.3 0.5 29.4 5.4 1 18
126.3 0.5 6 5.4 1 16.8
-33 0.5 17.4 6 1 13.2
108.9 0.5 17.4 4.2 1 6
#Ramps|Raised|P|raised1
-90.3 2 -31.8 77.4 4 68.4
-115.8 2 34.8 26.4 4 52.8
3 2 -56.4 94.8 4 14.4
102.9 2 49.8 52.2 4 22.8
-78.3 2 17.4 48.6 4 18
41.4 2 -73.2 18 4 19.2
-35.4 2 -73.2 18 4 19.2
24 2 -46.2 52.8 4 6
-112.8 2 5.4 24 4 6
-33 2 -46.2 22.8 4 6
-48 2 -53.4 7.2 4 13.2
-72 2 5.4 14.4 4 6
-132 2 51 6 4 13.2
132 2 51 6 4 13.2
120 2.5 -17.4 18 5 30
#Ramps|Raised|P|raised2
17.7 3.5 -93 198.6 7 20.4
0 3.5 -122.4 63.6 7 38.4
75.6 3.5 -73.8 36 7 18
84 3.5 -61.8 12 7 6
#Ramps|Heaven|P|raised3
-101.1 5.5 -88.2 39 11 30
#Walls|Building|P|wall
-68.1 13.5 54.6 69 27 56.4
51.6 13.5 48.6 50.4 27 68.4
3 13.5 -73.2 58.8 27 19.2
-40.8 13.5 -17.4 21.6 27 51.6
90.3 13.5 26.4 27 27 24
-63 13.5 -74.4 37.2 27 16.8
54 13.5 -52.2 7.2 27 61.2
-15 13.5 31.8 37.2 27 10.8
15.6 13.5 -37.8 36 27 10.8
-132 13.5 15.6 6 27 57.6
132 13.5 16.2 6 27 56.4
6.6 13.5 78.6 39.6 27 8.4
-59.1 13.5 -106.2 54.6 27 6
120 13.5 -84 6 27 50.4
100.2 13.5 85.2 6 27 48
-111.3 13.5 106.2 47.4 27 6
-34.8 13.5 125.4 6 27 44.4
34.8 13.5 125.4 6 27 44.4
34.8 13.5 -125.4 6 27 44.4
-123.6 13.5 -87.6 6 27 43.2
30 13.5 -16.2 7.2 27 32.4
-34.8 13.5 -128.4 6 27 38.4
132 13.5 -47.4 6 27 34.8
24.6 13.5 50.4 3.6 27 48
50.1 13.5 -106.2 24.6 27 6
54 13.5 4.2 7.2 27 20.4
96.6 13.5 -70.8 6 27 24
-90 13.5 5.4 21.6 27 6
-132 13.5 67.8 6 27 20.4
-132 13.5 -62.4 6 27 19.2
47.1 13.5 106.2 18.6 27 6
109.2 13.5 -106.2 15.6 27 6
-25.8 13.5 -37.8 8.4 27 10.8
-58.2 13.5 5.4 13.2 27 6
-86.7 13.5 -69.6 10.2 27 7.2
26.1 13.5 144.6 11.4 27 6
-26.1 13.5 144.6 11.4 27 6
-132 13.5 97.8 6 27 10.8
-26.7 13.5 -144.6 10.2 27 6
26.7 13.5 -144.6 10.2 27 6
129.9 13.5 64.2 10.2 27 6
-116.7 13.5 -69.6 7.8 27 7.2
-48 13.5 -63 7.2 27 6
126 13.5 -61.8 6 27 6
94.2 13.5 106.2 6 27 6
126.3 13.5 17.4 5.4 27 6
-48 13.5 -45 7.2 27 3.6
-118.5 13.5 -106.2 4.2 27 6
-126.9 13.5 5.4 4.2 27 6
91.8 13.5 -61.8 3.6 27 6
132 13.5 59.4 6 27 3.6
105.3 13.5 17.4 3 27 6
76.5 13.5 -61.8 3 27 6
58.8 13.5 -61.8 2.4 27 6
-33 13.5 25.2 6 27 2.4
-127.8 13.5 -69 2.4 27 6
-33 13.5 9.6 6 27 2.4
-38.7 13.5 106.2 1.8 27 6
-23.34 13.47 -88.2 5.4 26.94 10.8
55.26 13.47 -100.8 5.4 26.94 4.8
55.26 13.47 -84.9 5.4 26.94 4.2
-49.5 13.47 85.2 5.4 26.94 4.8
-49.5 13.47 101.25 5.4 26.94 3.9
49.5 13.47 85.2 5.4 26.94 4.8
49.5 13.47 101.25 5.4 26.94 3.9
-96.3 13.47 85.2 5.4 26.94 4.8
-96.3 13.47 101.25 5.4 26.94 3.9
-11.1 13.47 -3 16.2 26.94 22.8
19.8 13.47 -3.6 13.2 26.94 6
#Walls|Bulwark|P|wall
0 5.1 -144.6 43.2 10.2 6.12
-101.4 7.1 -106.2 30 14.2 6.12
81.9 5.1 -106.2 39 10.2 6.12
-132 3.6 -33 6.12 7.2 39.6
-132 2.1 85.2 6.12 4.2 14.4
-63.6 2.1 106.2 48 4.2 6.12
0 2.1 144.6 40.8 4.2 6.12
73.8 2.1 106.2 34.8 4.2 6.12
132 4.1 -21 6.12 8.2 18
114 3.6 64.2 21.6 7.2 6.12
#Ramps|Deck|P|grate
-145.2 3.6 51 20.4 0.8 18
145.2 3.6 51 20.4 0.8 18
#Floor|Deck|P|grate
-145.5 -14.4 -14.4 21 0.8 43.2
145.5 -14.4 -14.4 21 0.8 43.2
-130.2 -14.4 -25.2 9.6 0.8 21.6
130.2 -14.4 -25.2 9.6 0.8 21.6
#Ramps|Stairs|Q|grate
-145.2 -5.355 24.784 13.2 0.8 39.18 27.35
145.2 -5.355 24.784 13.2 0.8 39.18 27.35
#RoofBarriers|Edge|P|
0 18.6 -144.6 43.2 16.8 6
-101.4 20.6 -106.2 30 12.8 6
81.9 18.6 -106.2 39 16.8 6
-132 17.1 -33 6 19.8 39.6
-132 15.6 85.2 6 22.8 14.4
-63.6 15.6 106.2 48 22.8 6
0 15.6 144.6 40.8 22.8 6
73.8 15.6 106.2 34.8 22.8 6
132 17.6 -21 6 18.8 18
114 17.1 64.2 21.6 19.8 6
-145.2 15.1 60 21 23.8 0.6
145.2 15.1 60 21 23.8 0.6
-155.4 15.1 51 0.6 23.8 18.6
155.4 15.1 51 0.6 23.8 18.6
-136.8 15.1 42 4.2 23.8 0.6
136.8 15.1 42 4.2 23.8 0.6
-153.6 15.1 42 4.2 23.8 0.6
153.6 15.1 42 4.2 23.8 0.6
-138.6 6.1 24.6 0.6 41.8 35.4
138.6 6.1 24.6 0.6 41.8 35.4
-151.8 6.1 24.6 0.6 41.8 35.4
151.8 6.1 24.6 0.6 41.8 35.4
-136.8 6.1 7.2 4.2 41.8 0.6
136.8 6.1 7.2 4.2 41.8 0.6
-153.9 6.1 7.2 4.8 41.8 0.6
153.9 6.1 7.2 4.8 41.8 0.6
-156 6.1 -14.4 0.6 41.8 43.8
156 6.1 -14.4 0.6 41.8 43.8
-135 6.1 -3.6 0.6 41.8 22.2
135 6.1 -3.6 0.6 41.8 22.2
-145.5 6.1 -36 21.6 41.8 0.6
145.5 6.1 -36 21.6 41.8 0.6
-130.2 -7.4 -36 10.2 14.8 0.6
130.2 -7.4 -36 10.2 14.8 0.6
-130.2 -7.4 -14.4 10.2 14.8 0.6
130.2 -7.4 -14.4 10.2 14.8 0.6
#Walls|Pocket|P|pocket
-156 -8.4 -19.2 1.8 12.8 35.4
156 -8.4 -19.2 1.8 12.8 35.4
-140.25 -8.4 -36 29.7 12.8 1.8
140.25 -8.4 -36 29.7 12.8 1.8
-130.65 -8.4 -14.4 10.5 12.8 1.8
130.65 -8.4 -14.4 10.5 12.8 1.8
-135 -8.4 -7.5 1.8 12.8 12
135 -8.4 -7.5 1.8 12.8 12
-141.15 -8.4 -2.4 10.5 12.8 1.8
141.15 -8.4 -2.4 10.5 12.8 1.8
-145.5 -8.4 -8.25 1.8 12.8 9.9
145.5 -8.4 -8.25 1.8 12.8 9.9
#Shelter|Roof|P|pocket
-141.15 -1.6 -25.2 31.5 0.8 23.4
141.15 -1.6 -25.2 31.5 0.8 23.4
-145.5 -1.6 -7.5 22.8 0.8 12
145.5 -1.6 -7.5 22.8 0.8 12
#Ziplines/AtoB|From|Z|
-139.2 -4.6 -28.8 0.4 0.4 0.4
#Ziplines/AtoB|To|Z|
136.8 -6.4 -28.8 0.4 0.4 0.4
#Ziplines/BtoA|From|Z|
139.2 -4.6 -21.6 0.4 0.4 0.4
#Ziplines/BtoA|To|Z|
-136.8 -6.4 -21.6 0.4 0.4 0.4
#Walls|Pillar|P|pillar
-94.65 13.5 -33 20.7 27 19.2
-65.4 13.5 -45.9 7.2 27 23.4
88.35 13.5 -38.4 37.5 27 14.4
#Ramps|Heaven|P|raised3
-102.3 5.5 -69.6 21 11 7.2
#Ramps|Raised|P|raised2
67.5 3.5 -61.8 15 7 6
#Walls|Parapet|P|wall
-102.3 12.1 -66.75 21 2.2 1.5
67.5 8.1 -59.55 15 2.2 1.5
#Walls|Building|C|wall
-15 13.5 47.4 37.2 27 20.4
4.8 13.5 63.3 -36 27 -22.2
#Ramps|Ramp|W|ramp
-35.4 5.5 -74.4 18 3 16.8 180
41.4 5.5 -74.4 18 3 16.8 180
108.3 4 -71.4 17.4 6 22.8 180
-73.2 9 -93 20.4 4 16.8 270
-12 2.5 -40.8 19.2 3 16.8 180
42 2.5 -34.8 16.8 3 16.8 180
-115.8 2.5 69.6 26.4 3 16.8 180
-45.6 2.5 17.4 18 3 16.8 270
116.4 2.5 30 25.2 3 16.8
87 2.5 69.6 20.4 3 16.8 180
115.8 3 -38.7 9.6 4 12.6
#Ramps|Raised|P|dais
-96.6 4.5 -33 42 1 42
#Ramps|Ledge|P|raised1
11.7 2.8 -28.5 27 3.6 7.8
-10.65 2.8 22.95 27.3 3.6 6.9
#Cover|FullCover|P|cover
-84.6 6.5 -58.5 13.2 5 12.6
#Cover|Breakable|P|breakable
-109.2 8.5 -42.9 16.8 7 4.2
-115.2 8.5 -27.3 4.8 7 27
72 4.5 -17.7 4.8 7 27
#Cover|HalfCover|P|cover
-54.3 5.5 -20.4 5.4 3 14.4
-126.3 5.5 27.6 5.4 3 14.4
-110.1 5.5 47.85 15 3 4.5
-27 2.5 -27 6 3 6
3.6 2.5 -14.4 2.4 3 2.4
77.25 8.5 -100.35 10.5 3 5.7
87.6 2.5 -56.4 14.4 3 4.8
87.6 5.5 41.25 14.4 3 5.7
#Cover|FullCover|P|crate
-126.45 6.5 -63.75 5.1 5 4.5
-126.45 6.5 -59.25 5.1 5 4.5
-121.35 6.5 -63.75 5.1 5 4.5
-121.35 6.5 -59.25 5.1 5 4.5
-58.8 6.5 -4.8 4.8 5 4.8
-58.8 6.5 0 4.8 5 4.8
-54 6.5 -4.8 4.8 5 4.8
-54 11.5 -4.8 4.8 5 4.8
-54 6.5 0 4.8 5 4.8
-54 11.5 0 4.8 5 4.8
14.4 9.5 -139.35 4.8 5 4.5
14.4 9.5 -134.85 4.8 5 4.5
19.2 9.5 -139.35 4.8 5 4.5
19.2 9.5 -134.85 4.8 5 4.5
-19.425 3.5 134.4 4.95 5 4.8
-19.425 3.5 139.2 4.95 5 4.8
-19.425 8.5 139.2 4.95 5 4.8
-14.475 3.5 134.4 4.95 5 4.8
-14.475 3.5 139.2 4.95 5 4.8
14.175 3.5 134.4 4.95 5 4.8
14.175 3.5 139.2 4.95 5 4.8
19.125 3.5 134.4 4.95 5 4.8
19.125 3.5 139.2 4.95 5 4.8
19.125 8.5 139.2 4.95 5 4.8
-126.75 3.5 96.45 4.5 5 4.5
-126.75 3.5 100.95 4.5 5 4.5
-126.75 8.5 100.95 4.5 5 4.5
-122.25 3.5 96.45 4.5 5 4.5
-122.25 3.5 100.95 4.5 5 4.5
60 3.5 7.65 4.8 5 4.5
60 8.5 7.65 4.8 5 4.5
60 3.5 12.15 4.8 5 4.5
60 8.5 12.15 4.8 5 4.5
64.8 3.5 7.65 4.8 5 4.5
64.8 3.5 12.15 4.8 5 4.5
69.6 3.5 7.65 4.8 5 4.5
69.6 3.5 12.15 4.8 5 4.5
74.4 3.5 7.65 4.8 5 4.5
74.4 3.5 12.15 4.8 5 4.5
121.8 7.5 -9.39 4.8 5 4.5
121.8 7.5 -4.89 4.8 5 4.5
126.6 7.5 -9.39 4.8 5 4.5
126.6 7.5 -4.89 4.8 5 4.5
#Cover|Breakable|P|breakable
-33 6.5 17.4 2.4 11 13.2
#Walls|Building|P|wall
-33 19.47 17.4 6.12 14.94 13.2
#Cover|Breakable|P|breakable
84 12.5 -61.8 12 11 2.4
#Walls|Building|P|wall
84 22.47 -61.8 12 8.94 6.12
#Floor|ASite|P|siteA
-94.2 5.05 -17.7 37.2 0.1 11.4
#Floor|Site|P|siteA
-108.9 5.05 -32.1 7.8 0.1 17.4
-79.95 5.05 -37.8 8.7 0.1 28.8
-103.2 5.05 -49.5 24 0.1 9
#Floor|BSite|P|siteB
91.8 1.05 -15 34.8 0.1 32.4
#Floor|Site|P|siteB
109.05 1.05 -36.6 3.9 0.1 10.8
#TeamWalls/Attacker|Barriers|B|
-96.3 14 93 21 26 3 90
13.2 14 31.2 19.8 26 3
87 14 80.4 21 26 3
#TeamWalls/Defender|Barriers|B|
-112.8 14 5.4 24.6 26 3
-72 14 5.4 15 26 3
-12 14 -36 19.8 26 3
30 14 7.2 15 26 3 90
115.2 14 17.4 17.4 26 3
#Spawns|DefenderSpawn|S|
0 7.1 -120 14 0.2 14 180
#Spawns|AttackerSpawn|S|
0 1.1 120 14 0.2 14
#Callouts|Heaven|T|
-100.8 13 -88.2 2 2 2
#Callouts|A Link|T|
-34.8 6 -56.4 2 2 2
#Callouts|CT Mid|T|
11.4 6 -56.4 2 2 2
#Callouts|A Short|T|
-75.6 6 17.4 2 2 2
#Callouts|Mid|T|
5.4 3 10.8 2 2 2
#Callouts|B Link|T|
75.6 9 -75.6 2 2 2
#Callouts|B Connector|T|
42 3 -13.2 2 2 2
#Callouts|A Main|T|
-115.8 6 40.8 2 2 2
#Callouts|Mid Main|T|
-4.8 3 55.8 2 2 2
#Callouts|B Main|T|
107.4 6 49.8 2 2 2
#Callouts|Zipline A|T|
-146.4 -12 -19.2 2 2 2
#Callouts|Zipline B|T|
146.4 -12 -19.2 2 2 2
#Signs|Sign A|G|siteA
-71.4 22 -65.48 12 7 0.2 180
#Signs|Sign B|G|siteB
84 22.6 -58.28 12 7 0.2 180
#SpawnAreas|Attackers|P|
0 1 122.4 63.6 1 38.4
2.4 1 93 189.6 1 20.4
#SpawnAreas|Defenders|P|
0 7 -122.4 63.6 1 38.4
2.7 7 -93 99 1 20.4
#Ledges|Ledge|P|
-54.3 5.575 -20.4 5.28 3.15 14.28
-126.3 5.575 27.6 5.28 3.15 14.28
-110.1 5.575 47.85 14.88 3.15 4.38
-27 2.575 -27 5.88 3.15 5.88
3.6 2.575 -14.4 2.28 3.15 2.28
77.25 8.575 -100.35 10.38 3.15 5.58
87.6 2.575 -56.4 14.28 3.15 4.68
87.6 5.575 41.25 14.28 3.15 5.58
-102.3 12.575 -66.75 21 3.15 1.5
67.5 8.575 -59.55 15 3.15 1.5
]]
local old = Maps:FindFirstChild("Oilrig")
assert(not old or old:GetAttribute("MadeBy") == "art/smallrig", "a map of that name somebody else made: left alone")
local map = Instance.new("Folder")
map.Name = "Oilrig"
map:SetAttribute("MadeBy", "art/smallrig")
map:SetAttribute("Small", true) -- Shared/SmallMaps
map:SetAttribute("Weather", "Storm") -- StormController
map:SetAttribute("SeaLevel", -58) -- FallService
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
map:SetAttribute("Middle", MIDDLE)
local roofs = Instance.new("Model")
roofs.Name = "RoofBarriers"
Big.RoofBarriers.Roofs:Clone().Parent = roofs -- stops people only, never bullets: the roof, and here the edges over the sea
roofs.Roofs.Size = Vector3.new(302, 52, 327.2)
roofs.Roofs.CFrame = CFrame.new(2500, 52, -310)
roofs.Parent = map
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
	if name == "Edge" then
		part = roofs.Roofs:Clone()
		part:ClearAllChildren()
		part.Transparency = 1
	elseif kind == "Z" then -- an end of a zipline's cable
		part = Instance.new("Part")
		part.Transparency, part.CanCollide, part.CanQuery, part.CanTouch = 1, false, false, false
	elseif kind == "R" then -- a slab on a slope
		part = Instance.new("Part")
		at = CFrame.new(at.Position) * CFrame.Angles(0, 0, math.rad(n[7]))
	elseif kind == "Q" then -- the same, along z
		part = Instance.new("Part")
		at = CFrame.new(at.Position) * CFrame.Angles(math.rad(-n[7]), 0, 0)
	elseif folder.Name == "Ledges" or folder.Name == "SpawnAreas" then
		local ledge = folder.Name == "Ledges"
		part = Instance.new("Part")
		part.Transparency, part.CastShadow, part.CanTouch, part.CanQuery = 1, false, false, ledge
		part.CanCollide, part.AudioCanCollide = ledge, false
		if ledge then -- paths go by what is there already
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = part
		end
	elseif kind == "P" or kind == "W" then
		part = Instance.new(if kind == "W" then "WedgePart" else "Part")
	elseif kind == "C" then -- fills a corner: a wedge on its side. The signs of the size say which way it goes from the right angle
		part = Instance.new("WedgePart")
		local a, b = Vector3.xAxis * math.sign(size.X), Vector3.zAxis * math.sign(size.Z)
		at = CFrame.fromMatrix(at.Position, a:Cross(-b), a, -b)
		size = Vector3.new(size.Y, math.abs(size.X), math.abs(size.Z))
	elseif kind == "B" then
		part = Big.TeamWalls.Attacker:FindFirstChild("Barriers"):Clone()
		for _, pane in part:GetChildren() do
			if pane:IsA("BasePart") then
				pane.Size = Vector3.new(size.X, size.Y, pane.Size.Z)
				pane.CFrame = at
			end
		end
	elseif kind == "S" then
		part = Big.Spawns[name]:Clone()
	elseif kind == "G" then
		part = Big.Signs["Sign B"]:Clone()
		part:FindFirstChildWhichIsA("TextLabel", true).Text = name:sub(-1)
	else
		part = Big.Callouts.Mid:Clone()
	end
	part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, at
	if name == "Bulwark" or name == "Parapet" then -- what the minimap draws them as (Minimap, drawPlan)
		part:SetAttribute("Plan", if name == "Bulwark" then "Wall" else "Path")
	end
	if look then
		part.Color = look[2]
		if kind ~= "G" then
			part.Material, part.MaterialVariant = look[1], look[3]
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		end
	end
	part.Parent = folder
	if kind == "C" then -- a wedge on its side wears its rust sideways: a thin upright plate over its slanted face
		local w, d = math.abs(size.Y), math.abs(size.Z)
		local a, b = at.YVector, -at.ZVector -- away from the right angle
		local out = (a * d + b * w).Unit
		local plate = Instance.new("Part")
		plate.Name, plate.Anchored, plate.Size = name, true, Vector3.new(math.sqrt(w * w + d * d) - 1, size.X - 0.1, 0.2)
		plate.CFrame = CFrame.lookAt(at.Position - Vector3.yAxis * 0.05 - out * 0.05, at.Position - Vector3.yAxis * 0.05 - out)
		plate.Color, plate.Material, plate.MaterialVariant = part.Color, part.Material, part.MaterialVariant
		plate.TopSurface, plate.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		plate.Parent = folder
	end
end
local camera = Big.LoadingCamera:Clone() -- what the loading screen looks from
camera.CFrame = CFrame.lookAt(MIDDLE + Vector3.new(-150, 125, 185), MIDDLE + Vector3.new(0, 0, 0))
camera.Parent = map
Big.Sea:Clone().Parent = map -- the same sea, which is far bigger than either
if old and old:FindFirstChild("Look") then -- the look stays until look/install.luau puts in a new one
	old.Look.Parent = map
end
for _, before in { old } do -- (its name before)
	if before and before:GetAttribute("MadeBy") then
		before:Destroy()
	end
end
map.Parent = Maps
local count = 0
for _, d in map:GetDescendants() do
	count += if d:IsA("BasePart") then 1 else 0
end
return `Oilrig: {count} parts, {#map:GetDescendants()} instances`
