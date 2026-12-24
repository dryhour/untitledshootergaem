-- Made by art/oilrig/build.py: builds the map --NAME--. Only touches ReplicatedStorage.Assets.Maps.--NAME--.
local Maps = game:GetService("ReplicatedStorage").Assets.Maps
local LOOKS: { [string]: any } = {
--LOOKS--
}
local DATA = [[
--DATA--
]]
local old = Maps:FindFirstChild("--NAME--")
assert(not old or old:GetAttribute("MadeBy") == "art/oilrig", "a map of that name somebody else made: left alone")
local map = Instance.new("Folder")
map.Name = "--NAME--"
map:SetAttribute("MadeBy", "art/oilrig")
map:SetAttribute("Weather", "Storm") -- StormController
map:SetAttribute("SeaLevel", --SEA--) -- FallService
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
local MIDDLE = Vector3.new(--MIDDLE--)
map:SetAttribute("Middle", MIDDLE)
local roofs = Maps.Chorus.RoofBarriers:Clone() -- stops people only, never bullets: the roof, and here the edges over the sea
roofs.Roofs.Size = Vector3.new(--ROOFSIZE--)
roofs.Roofs.CFrame = CFrame.new(--ROOF--)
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
return `--NAME--: {count} parts, {#map:GetDescendants()} instances`
