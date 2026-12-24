-- Puts the rig (rig.glb, uploaded) over the solid parts of Assets.Maps.Oilrig. Run in Studio's Edit mode, after build.luau.
-- One new texture set every ~14 seconds: more than that at once come out blank. LAMPS is lamps.json.
local MODEL = 130285174984205 -- the asset id of rig.glb
local LAMPS = game:GetService("HttpService"):JSONDecode([==[[[-126.0,13.4,-17.25,-1.0,0.0,0.0,0.8,22,1],[30.9,16.4,-134.91,-1.0,0.0,0.0,0.8,22,1],[-1.13,10.4,30.3,0.0,0.0,-1.0,0.8,22,1],[14.47,13.4,-73.95,0.0,0.0,1.0,0.8,22,1],[12.19,10.4,-30.6,0.0,0.0,1.0,0.8,22,1],[-153.15,13.4,21.0,0.0,0.0,1.0,0.8,22,1],[122.26,13.4,45.6,0.0,0.0,1.0,0.8,22,1],[-33.6,10.4,49.8,0.0,0.0,1.0,0.8,22,1],[-22.8,10.4,49.8,0.0,0.0,1.0,0.8,22,1],[-190.8,13.4,22.86,1.0,0.0,0.0,0.8,22,1],[-190.8,13.4,12.9,1.0,0.0,0.0,0.8,22,1],[-30.9,10.4,126.34,1.0,0.0,0.0,0.8,22,1],[5.4,10.4,44.32,1.0,0.0,0.0,0.8,22,1],[129.3,10.4,-26.1,1.0,0.0,0.0,0.8,22,1],[172.65,13.4,30.6,1.0,0.0,0.0,0.8,22,1],[0.0,24,165.7,0,-1,0,1.1,40,1],[-87.6,24,127.0,0,-1,0,1.1,40,1],[78.0,24,127.0,0,-1,0,1.1,40,1],[-197.5,24,55.8,0,-1,0,1.1,40,1],[-238.3,24,-57.6,0,-1,0,1.1,40,1],[0.0,24,-165.25,0,-1,0,1.1,40,1],[-159.6,24,-125.5,0,-1,0,1.1,40,1],[237.7,24,-45.6,0,-1,0,1.1,40,1],[203.2,24,41.7,0,-1,0,1.1,40,1],[140.7,24,70.9,0,-1,0,1.1,40,1],[81.9,24,-125.5,0,-1,0,1.1,40,1],[-189.6,-5.5,78.0,0,-1,0,1.3,36,1],[-148.8,-5.5,78.0,0,-1,0,1.3,36,1],[-108.0,-5.5,78.0,0,-1,0,1.3,36,1],[-67.2,-5.5,78.0,0,-1,0,1.3,36,1],[-26.4,-5.5,78.0,0,-1,0,1.3,36,1],[14.4,-5.5,78.0,0,-1,0,1.3,36,1],[55.2,-5.5,78.0,0,-1,0,1.3,36,1],[96.0,-5.5,78.0,0,-1,0,1.3,36,1],[-260.7,-4,115.2,0,-1,0,1.5,44,1],[-212.4,11,117.9,0,-1,0,1.5,44,1],[193.2,14,105.6,0,-1,0,1.5,44,1],[144.0,-4,105.6,0,-1,0,1.5,44,1],[-250.8,-3.3,90.0,0,-1,0,1.0,26,1],[-243.6,-3.3,78.0,0,-1,0,1.0,26,1],[138.0,-3.3,78.0,0,-1,0,1.0,26,1],[125.4,-3.3,87.6,0,-1,0,1.0,26,1],[-188.0,11.0,109.8,0,-1,0,1.2,26,1],[183.0,14.0,61.4,0,-1,0,1.2,26,1],[113.4,178,22.8,0,1,0,2,60,0],[215.4,122.0,232.8,0,1,0,9,60,2]]]==])
local SEA = -58
local MAT = { Steel = "Metal", Corr = "Metal", Deck = "DiamondPlate", Grating = "DiamondPlate", Kit = "Metal", Sea = "Slate", Glow = "Neon" }
local TINT = { Orange = { 219, 69, 26 }, Yellow = { 224, 158, 26 }, White = { 235, 237, 235 }, Dark = { 59, 64, 69 }, Grey = { 148, 156, 161 }, Blue = { 46, 92, 140 }, Red = { 168, 36, 26 }, Green = { 64, 120, 94 } }
local TEX = { -- colour, normal, roughness, metalness
	Steel = { 83684552783559, 86866591749176, 118539570933790, 114290252210463 }, Corr = { 138694154623215, 120544027645385, 80576992720801, 77601089369891 },
	Deck = { 98477902985980, 102454443593219, 76673664287173 }, Kit = { 131644349234363, 82825149469217, 109896995171546, 133820353546287 },
	Sea = { 112569204183258, 73583688306193, 107800881305606 },
}
assert(MODEL ~= 0, "no model yet")
local map = game:GetService("ReplicatedStorage").Assets.Maps.Oilrig
assert(map:GetAttribute("MadeBy") == "art/oilrig")
local middle = map:GetAttribute("Middle")
local look, sea = Instance.new("Folder"), Instance.new("Folder")
look.Name, sea.Name = "Look", "Sea"
local skins, tris = {}, 0
local model = game:GetService("InsertService"):LoadAsset(MODEL)
for _, p in model:GetDescendants() do
	if not p:IsA("MeshPart") then
		continue
	end
	p:ClearAllChildren()
	local a = p.Name:split("~")
	local zone, mat = a[2]:match("^(%w+)_(.+)$")
	local src, tint = mat:match("^(%a+)_?(%a*)$")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CFrame = CFrame.new(middle + Vector3.new(tonumber(a[3]), tonumber(a[4]), tonumber(a[5])) / 100) * CFrame.Angles(0, math.pi, 0)
	p.Material = Enum.Material[MAT[src]]
	p.CastShadow = src ~= "Sea" and src ~= "Glow" and src ~= "Kit"
	pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end)
	p.Name = a[2]
	local c = TINT[tint] or { 255, 255, 255 }
	if src == "Glow" then
		p.Color = if tint == "Red" then Color3.fromRGB(170, 40, 30) else Color3.fromRGB(196, 168, 122) -- not bright: "lower glow"
	else
		p.Color = Color3.new(1, 1, 1)
		local skin = skins[src]
		if not skin then
			local t = TEX[src]
			skin = Instance.new("SurfaceAppearance")
			skin.ColorMap, skin.NormalMap, skin.RoughnessMap = `rbxassetid://{t[1]}`, `rbxassetid://{t[2]}`, `rbxassetid://{t[3]}`
			if t[4] then
				skin.MetalnessMap = `rbxassetid://{t[4]}`
			end
			skins[src] = skin
			task.wait(14)
		end
		local worn = skin:Clone()
		worn.Color = Color3.fromRGB(c[1], c[2], c[3])
		worn.Parent = p
	end
	if src == "Sea" then -- twice, sliding different ways (StormController)
		p.CFrame += Vector3.yAxis * SEA
		p:SetAttribute("Course", 1)
		local other = p:Clone()
		other.CFrame += Vector3.new(256, -0.8, 128)
		other:SetAttribute("Course", 2)
		other.Parent = sea
		p.Parent = sea
	else
		p.Parent = look
	end
end
model:Destroy()
local lamps = Instance.new("Part") -- holds the lights
lamps.Name, lamps.Size, lamps.Transparency = "Lamps", Vector3.one, 1
lamps.Anchored, lamps.CanCollide, lamps.CanQuery, lamps.CanTouch, lamps.CastShadow = true, false, false, false, false
lamps.CFrame = CFrame.new(middle)
for _, l in LAMPS do
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(l[1], l[2], l[3])
	local light = Instance.new("PointLight")
	light.Color = if l[9] == 0 then Color3.fromRGB(255, 70, 50) elseif l[9] == 2 then Color3.fromRGB(255, 150, 70) else Color3.fromRGB(255, 214, 160)
	light.Brightness, light.Range, light.Shadows = math.min(l[7], 3) * 0.8, l[8], false
	light.Parent = at
	at.Parent = lamps
end
lamps.Parent = look
local flat = map.Sea.Flat
flat.CFrame = CFrame.new(middle + Vector3.yAxis * (SEA - 14))
flat.Parent = sea
map.Sea:Destroy()
if map:FindFirstChild("Look") then
	map.Look:Destroy()
end
sea.Parent, look.Parent = map, map
for _, p in map.Spawns:GetChildren() do -- there, but not drawn
	if not p:FindFirstChild("NotDrawn") then
		local mesh = Instance.new("BlockMesh")
		mesh.Name, mesh.Scale = "NotDrawn", Vector3.zero
		mesh.Parent = p
	end
end
return `look {#look:GetChildren()}, sea {#sea:GetChildren()}, lamps {#LAMPS}`
