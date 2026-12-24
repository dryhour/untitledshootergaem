-- Made by art/greybox/build.py: builds the map --NAME--. Only touches ReplicatedStorage.Assets.Maps.--NAME--.
local Maps = game:GetService("ReplicatedStorage").Assets.Maps
local LOOKS: { [string]: any } = {
--LOOKS--
}
local DATA = [[
--DATA--
]]
local old = Maps:FindFirstChild("--NAME--")
assert(not old or old:GetAttribute("MadeBy") == "art/greybox", "a map of that name somebody else made: left alone")
local map = Instance.new("Folder")
map.Name = "--NAME--"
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
local MIDDLE = Vector3.new(--MIDDLE--)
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
roofs.Roofs.Size = Vector3.new(--ROOFSIZE--)
roofs.Roofs.CFrame = CFrame.new(--ROOF--)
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
return `--NAME--: {count} parts, {#map:GetDescendants()} instances`
