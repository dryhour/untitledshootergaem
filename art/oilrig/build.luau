-- Made by art/oilrig/build.py: builds the map Oilrig. Only touches ReplicatedStorage.Assets.Maps.Oilrig.
local Maps = game:GetService("ReplicatedStorage").Assets.Maps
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
-42 0.5 19.2 7.2 1 13.2
-195 0.5 109.8 6 1 13.2
-134.1 0.5 45.9 10.2 1 1.8
#Ramps|Raised|P|raised1
-167.7 2 -47.4 85.8 4 70.8
140.85 2 54.9 113.7 4 21
-180 2 36 24 4 96
-42.9 2 -69.975 163.8 4 10.35
26.85 2 -58.2 100.5 4 13.2
-221.7 2 -57.6 22.2 4 50.4
-158.1 2 42.3 19.8 4 45
-97.8 2 -48.3 26.4 4 33
76.8 2 -44.25 61.2 4 12.9
184.575 2 30.6 26.25 4 27.6
-75.975 2 -87.375 21.15 4 24.45
-109.8 2 -89.175 16.8 4 28.05
29.4 2 -87.375 19.2 4 24.45
-54 2 -62.7 61.2 4 4.2
-117.9 2 -40.5 13.8 4 15
94.95 2 69.6 21.9 4 8.4
92.7 2 -34.8 29.4 4 6
-93.975 2 -78.975 14.85 4 7.65
183 2 68.4 13.2 4 6
-166.5 2 74.4 3 4 19.2
58.05 2 -65.4 38.1 4 1.2
-94.5 2 -30.9 19.8 4 1.8
-114.9 2 -62.7 7.8 4 4.2
86.7 2 -30.9 17.4 4 1.8
62.1 2 -51.15 31.8 4 0.9
-114.9 2 -49.35 7.8 4 2.7
-121.5 2 -76.575 6.6 4 2.85
-114.9 2 -32.4 7.8 4 1.2
-118.5 2 -80.4 0.6 4 4.8
221.1 2.5 -45.75 22.2 5 30.9
#Ramps|Raised|P|raised2
32.925 3.5 -109.8 238.95 7 20.4
0.15 3.5 -139.875 63.9 7 39.75
98.7 3.5 -80.1 21 7 39
115.8 3.5 -71.7 13.2 7 22.2
100.2 3.5 -55.65 13.2 7 9.9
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
3 13.5 92.55 46.2 27 16.5
-158.1 13.5 3.9 19.8 27 31.8
-131.1 13.5 -93 25.8 27 20.4
122.1 13.5 -91.2 25.8 27 16.8
-30.9 13.5 -46.2 15 27 28.8
149.775 13.5 -4.2 43.35 27 9.6
-163.5 13.5 120.6 69 27 6
-114.6 13.5 -21.9 20.4 27 19.8
184.2 13.5 -85.8 63.6 27 6
-207.6 13.5 -85.8 62.4 27 6
108.9 13.5 96.45 6 27 62.1
-62.175 13.5 -123 60.75 27 6
129.9 13.5 -123 57 27 6
-195 13.5 12.9 6 27 49.8
35.1 13.5 -142.875 6 27 45.75
-35.1 13.5 143.85 6 27 44.7
34.8 13.5 143.85 6 27 44.7
-98.4 13.5 -104.4 6 27 43.2
-34.8 13.5 -145.875 6 27 39.75
-89.55 13.5 -101.4 6 27 37.2
-191.4 13.5 -107.4 6 27 37.2
117.45 13.5 -55.65 21.3 27 9.9
-118.5 13.5 -123 34.2 27 6
200.7 13.5 7.5 6 27 33
155.4 13.5 -104.4 6 27 31.2
-195 13.5 88.5 6 27 29.4
-224.7 13.5 -29.4 28.2 27 6
224.1 13.5 -27.3 28.2 27 6
224.1 13.5 -64.2 28.2 27 6
32.55 13.5 37.95 12.9 27 12.9
82.65 13.5 -58.8 11.1 27 14.4
42.6 13.5 -20.85 7.2 27 21.9
50.25 13.5 -123 24.3 27 6
-117.9 13.5 -55.65 13.8 27 9.9
213 13.5 -13.65 6 27 21.3
-213.6 13.5 -16.2 6 27 20.4
-47.85 13.5 124.5 19.5 27 6
47.1 13.5 124.5 18.6 27 6
213 13.5 -75 6 27 15.6
196.65 13.5 68.4 14.1 27 6
-149.7 13.5 -86.25 11.4 27 6.9
-204.3 13.5 -9 12.6 27 6
-42.3 13.5 54.3 6.6 27 11.4
-26.25 13.5 163.2 11.7 27 6
-123.3 13.5 124.5 11.4 27 6
26.1 13.5 163.2 11.4 27 6
26.85 13.5 -162.75 10.5 27 6
-26.7 13.5 -162.75 10.2 27 6
90.9 13.5 -55.65 5.4 27 9.9
172.2 13.5 68.4 8.4 27 6
-42 13.5 28.65 7.2 27 5.7
206.85 13.5 -6 6.3 27 6
102.75 13.5 124.5 6.3 27 6
200.7 13.5 62.4 6 27 6
195.15 13.5 -5.7 5.1 27 6.6
-42 13.5 10.5 7.2 27 4.2
235.2 13.5 -58.8 6 27 4.8
-121.8 13.5 -80.4 6 27 4.8
-186 13.5 -123 4.8 27 6
173.625 13.5 -5.7 4.35 27 6.6
235.2 13.5 -32.55 6 27 4.5
-121.8 13.5 -62.7 6 27 4.2
-132 13.5 125.55 6 27 3.9
-235.8 13.5 -81 6 27 3.6
-235.8 13.5 -34.2 6 27 3.6
125.25 13.5 -62.4 5.7 27 3.6
125.25 13.5 -81 5.7 27 3.6
-93.975 13.5 -85.8 2.85 27 6
-121.8 13.5 -49.35 6 27 2.7
-143.7 13.5 45.9 9 27 1.8
-182.4 13.5 -89.25 12 27 0.9
83.1 13.5 -51.15 10.2 27 0.9
112.65 13.5 68.4 1.5 27 6
-121.8 13.5 -32.4 6 27 1.2
-195 13.5 117 6 27 1.2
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
#Walls|Bulwark|P|wall
0 2.1 163.2 40.8 4.2 6
-87.6 2.1 124.5 60 4.2 6
78 2.1 124.5 43.2 4.2 6
-195 3.6 55.8 6 7.2 36
-235.8 3.6 -57.6 6 7.2 43.2
0 5.1 -162.75 43.2 10.2 6
-159.6 7.1 -123 48 14.2 6
235.2 4.1 -45.6 6 8.2 21.6
200.7 3.6 41.7 6 7.2 35.4
140.7 3.6 68.4 54.6 7.2 6
81.9 5.1 -123 39 10.2 6
#Floor|Deck|P|grate
-205.8 0.6 109.8 15.6 0.8 18
-250.8 -14.4 93.6 21.6 0.8 45.6
-235.2 -14.4 78 9.6 0.8 14.4
116.7 -14.4 78 9 0.8 14.4
133.2 -14.4 88.8 24 0.8 36
#Ramps|Deck|P|grate
185.4 3.6 89.1 18 0.8 35.4
#Ramps|Stairs|R|grate
-226.602 -6.848 109.8 30.364 0.8 13.2 29.604
161 -5.346 100.2 36.02 0.8 13.2 29.982
#RoofBarriers|Edge|P|
0 15.6 163.2 40.8 22.8 6
-87.6 15.6 124.5 60 22.8 6
78 15.6 124.5 43.2 22.8 6
-195 17.1 55.8 6 19.8 36
-235.8 17.1 -57.6 6 19.8 43.2
0 18.6 -162.75 43.2 16.8 6
-159.6 20.6 -123 48 12.8 6
235.2 17.6 -45.6 6 18.8 21.6
200.7 17.1 41.7 6 19.8 35.4
140.7 17.1 68.4 54.6 19.8 6
81.9 18.6 -123 39 16.8 6
-205.8 13.6 100.8 16.2 26.8 0.6
-205.8 13.6 118.8 16.2 26.8 0.6
-213.6 13.6 102 0.6 26.8 3
-213.6 13.6 117.6 0.6 26.8 3
-226.8 6.1 103.2 27 41.8 0.6
-226.8 6.1 116.4 27 41.8 0.6
-250.8 6.1 70.8 22.2 41.8 0.6
-261.6 6.1 93.6 0.6 41.8 46.2
-250.8 6.1 116.4 22.2 41.8 0.6
-240 6.1 94.2 0.6 41.8 18.6
-235.2 6.1 70.8 10.2 41.8 0.6
128.7 -7.4 70.8 33.6 14.8 0.6
-235.2 6.1 85.2 10.2 41.8 0.6
116.7 -7.4 85.2 9.6 14.8 0.6
121.2 6.1 96 0.6 41.8 22.2
133.2 6.1 106.8 24.6 41.8 0.6
145.2 6.1 82.2 0.6 41.8 23.4
160.8 6.1 93.6 31.8 41.8 0.6
160.8 6.1 106.8 31.8 41.8 0.6
176.4 15.1 82.5 0.6 23.8 22.8
185.4 15.1 106.8 18.6 23.8 0.6
194.4 15.1 89.1 0.6 23.8 36
-219 13.5 70.8 42 27 0.6
-219 13.5 85.2 42 27 0.6
117.3 13.5 85.2 7.8 27 0.6
#Walls|Pocket|P|pocket
-230.25 -8.4 70.8 64.5 12.8 1.8
-219.45 -8.4 85.2 42.9 12.8 1.8
-240 -8.4 90.9 1.8 12.8 9.6
-247.05 -8.4 94.8 12.3 12.8 1.8
133.65 -8.4 70.8 24.9 12.8 1.8
117.15 -8.4 85.2 9.9 12.8 1.8
121.2 -8.4 88.5 1.8 12.8 4.8
137.85 -8.4 90 16.5 12.8 1.8
145.2 -8.4 80.4 1.8 12.8 17.4
#Shelter|Roof|P|pocket
-230.25 -1.6 78 64.5 0.8 16.2
-250.8 -1.6 90.9 23.4 0.8 9.6
129.15 -1.6 78 33.9 0.8 16.2
133.2 -1.6 88.5 25.8 0.8 4.8
#Ziplines/AtoB|From|Z|
-243.6 -4.6 75 0.4 0.4 0.4
#Ziplines/AtoB|To|Z|
138 -6.4 75 0.4 0.4 0.4
#Ziplines/BtoA|From|Z|
140.4 -4.6 81 0.4 0.4 0.4
#Ziplines/BtoA|To|Z|
-248.4 -6.4 81 0.4 0.4 0.4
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
#Cover|Breakable|P|breakable
-190.2 8.5 -57.9 16.8 7 4.2
-196.2 8.5 -42.3 4.8 7 27
153.3 4.5 -42.3 4.8 7 27
#Cover|HalfCover|P|cover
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
#Cover|Breakable|P|breakable
-121.8 9.5 -71.4 2.4 11 13.2
#Walls|Building|P|wall
-121.8 21 -71.4 6 12 13.2
#Cover|Breakable|P|breakable
-42 6.5 19.2 2.4 11 13.2
#Walls|Building|P|wall
-42 19.5 19.2 7.2 15 13.2
#Cover|Breakable|P|breakable
100.2 12.5 -55.65 13.2 11 2.4
#Walls|Building|P|wall
100.2 22.5 -55.65 13.2 9 9.9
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
#Callouts|Zipline A|T|
-250.8 -12 87.6 2 2 2
#Callouts|Zipline B|T|
133.2 -12 86.4 2 2 2
#Signs|Sign A|G|siteA
-204.6 19 -82.68 12 7 0.2 180
#Signs|Sign B|G|siteB
169.2 17 -82.68 12 7 0.2 180
]]
local old = Maps:FindFirstChild("Oilrig")
assert(not old or old:GetAttribute("MadeBy") == "art/oilrig", "a map of that name somebody else made: left alone")
local map = Instance.new("Folder")
map.Name = "Oilrig"
map:SetAttribute("MadeBy", "art/oilrig")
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
local roofs = Maps.Chorus.RoofBarriers:Clone() -- stops people only, never bullets: the roof, and here the edges over the sea
roofs.Roofs.Size = Vector3.new(509, 52, 363.95)
roofs.Roofs.CFrame = CFrame.new(2499.7, 52, -309.775)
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
	elseif kind == "P" or kind == "W" then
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
end
local camera = Maps["Nuked Town"].LoadingCamera:Clone() -- what the loading screen looks from
camera.CFrame = CFrame.lookAt(MIDDLE + Vector3.new(-190, 150, 215), MIDDLE + Vector3.new(-10, 0, -5))
camera.Parent = map
local sea = Instance.new("Folder") -- look/install.luau puts the waves in; until then, and far out under them, it is flat
sea.Name = "Sea"
local flat = Instance.new("Part")
flat.Name, flat.Anchored, flat.CanCollide, flat.CanQuery, flat.CanTouch, flat.CastShadow = "Flat", true, false, false, false, false
flat.Size, flat.CFrame = Vector3.new(2048, 1, 2048), CFrame.new(MIDDLE - Vector3.yAxis * 60)
flat.Material, flat.MaterialVariant, flat.Color = Enum.Material.Slate, "Rig Sea", Color3.new(1, 1, 1)
flat.Parent = sea
sea.Parent = map
for _, before in { old, Maps:FindFirstChild("Oil Rig") } do -- (its name before)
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
