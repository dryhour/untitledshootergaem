-- Puts the look (rig.glb, uploaded) over the solid parts of the small Oilrig in ServerStorage.SmallMaps. Run in Studio's Edit mode, after
-- ../build.luau. Every piece wears what the big rig's piece of the same material and colour wears, so nothing new has to load.
local MODEL = 82611853740869 -- the asset id of rig.glb
local LAMPS = game:GetService("HttpService"):JSONDecode([==[[[-103.8,13.4,43.8,-1.0,0.0,0.0,0.8,22,1],[-14.4,10.4,78.6,-1.0,0.0,0.0,0.8,22,1],[21.6,10.4,44.4,-1.0,0.0,0.0,0.8,22,1],[30.6,10.4,109.6,-1.0,0.0,0.0,0.8,22,1],[30.6,16.4,-109.6,-1.0,0.0,0.0,0.8,22,1],[49.2,10.4,9.3,-1.0,0.0,0.0,0.8,22,1],[-8.76,16.4,-84.0,0.0,0.0,-1.0,0.8,22,1],[-48.0,13.4,-48.0,0.0,0.0,-1.0,0.8,22,1],[-27.3,13.4,-44.4,0.0,0.0,-1.0,0.8,22,1],[-56.62,13.4,-64.8,0.0,0.0,1.0,0.8,22,1],[14.76,13.4,-62.4,0.0,0.0,1.0,0.8,22,1],[97.05,13.4,39.6,0.0,0.0,1.0,0.8,22,1],[-85.35,10.4,84.0,0.0,0.0,1.0,0.8,22,1],[48.67,10.4,84.0,0.0,0.0,1.0,0.8,22,1],[-26.7,16.4,-140.4,0.0,0.0,1.0,0.8,22,1],[-127.8,13.4,-5.4,1.0,0.0,0.0,0.8,22,1],[-28.8,10.4,-27.0,1.0,0.0,0.0,0.8,22,1],[0.0,24,-147.1,0,-1,0,1.1,40,1],[-101.4,24,-108.7,0,-1,0,1.1,40,1],[81.9,24,-108.7,0,-1,0,1.1,40,1],[-134.5,24,-33.0,0,-1,0,1.1,40,1],[-134.5,24,85.2,0,-1,0,1.1,40,1],[-63.6,24,108.7,0,-1,0,1.1,40,1],[0.0,24,147.1,0,-1,0,1.1,40,1],[73.8,24,108.7,0,-1,0,1.1,40,1],[134.5,24,-21.0,0,-1,0,1.1,40,1],[114.0,24,66.7,0,-1,0,1.1,40,1],[-103.2,-5.5,-25.2,0,-1,0,1.3,36,1],[-62.4,-5.5,-25.2,0,-1,0,1.3,36,1],[-21.6,-5.5,-25.2,0,-1,0,1.3,36,1],[19.2,-5.5,-25.2,0,-1,0,1.3,36,1],[60.0,-5.5,-25.2,0,-1,0,1.3,36,1],[-156.0,-4,7.2,0,-1,0,1.0,40,1],[-155.52,14,60.12,0,-1,0,1.0,40,1],[156.0,-4,7.2,0,-1,0,1.0,40,1],[155.52,14,60.12,0,-1,0,1.0,40,1],[-139.2,-3.3,-25.2,0,-1,0,1.0,26,1],[-150.0,-3.3,-18.0,0,-1,0,1.0,26,1],[139.2,-3.3,-25.2,0,-1,0,1.0,26,1],[150.0,-3.3,-18.0,0,-1,0,1.0,26,1],[-125.0,14.0,51.0,0,-1,0,0.7,26,1],[125.0,14.0,51.0,0,-1,0,0.7,26,1],[49.8,178,53.4,0,1,0,2,60,0],[207.6,122.0,213.6,0,1,0,9,60,2]]]==]) -- lamps.json
local big = game:GetService("ReplicatedStorage").Assets.Maps.Oilrig
local map = game:GetService("ServerStorage").SmallMaps.Oilrig
assert(map:GetAttribute("MadeBy") == "art/smallrig" and not big:GetAttribute("Small"))
local middle = map:GetAttribute("Middle")
local like = {}
for _, p in big.Look:GetChildren() do
	local kind = p.Name:match("^%w+_(.+)$")
	if p:IsA("MeshPart") and kind then
		like[kind] = p
	end
end
local look = Instance.new("Folder")
look.Name = "Look"
local model = game:GetService("InsertService"):LoadAsset(MODEL)
local missing = {}
for _, p in model:GetDescendants() do
	if not p:IsA("MeshPart") then
		continue
	end
	p:ClearAllChildren()
	local a = p.Name:split("~")
	local from = like[a[2]:match("^%w+_(.+)$")]
	if not from then
		table.insert(missing, a[2])
		continue
	end
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CFrame = CFrame.new(middle + Vector3.new(tonumber(a[3]), tonumber(a[4]), tonumber(a[5])) / 100) * CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)
	p.Material, p.Color, p.CastShadow, p.RenderFidelity = from.Material, from.Color, from.CastShadow, from.RenderFidelity
	pcall(function()
		p.CollisionFidelity = Enum.CollisionFidelity.Box
	end)
	for _, child in from:GetChildren() do
		child:Clone().Parent = p
	end
	p.Name = a[2]
	p.Parent = look
end
model:Destroy()
local lamps = big.Look.Lamps:Clone() -- holds the lights
lamps:ClearAllChildren()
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
if map:FindFirstChild("Look") then
	map.Look:Destroy()
end
look.Parent = map
return `look {#look:GetChildren()}, lamps {#LAMPS}, missing {table.concat(missing, " ")}`
