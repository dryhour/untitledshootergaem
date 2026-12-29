-- The small maps of Quickplay: the same maps with one bomb site, and the far half closed off. What is different about each
-- is in Assets.SmallMaps, made by art/quickplay/build.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SmallMaps = {}

-- taken out where the map is closed off
local THINGS = { "Cover", "Callouts", "Floor", "Signs", "Ziplines" }

local function inside(boxes: { BasePart }, spot: Vector3): boolean
	for _, box in boxes do
		local from = box.CFrame:PointToObjectSpace(spot)
		if math.abs(from.X) < box.Size.X / 2 and math.abs(from.Z) < box.Size.Z / 2 then
			return true
		end
	end
	return false
end

-- Makes `map` small, if there is a small one of it. The server does it to the one in Assets.Maps as it starts, so everything
-- that looks a map up there (the minimap, the loading screen) finds the small one.
function SmallMaps.apply(map: Instance): boolean
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local all = assets and assets:FindFirstChild("SmallMaps")
	local small = all and all:FindFirstChild(map.Name)
	if not small then
		return false
	end
	for _, name in string.split(small:GetAttribute("Without") or "", ",") do
		local gone = if name ~= "" then map:FindFirstChild(name) else nil
		if gone then
			gone:Destroy()
		end
	end
	local boxes = small.Cut:GetChildren() :: { BasePart }
	for _, name in THINGS do
		local folder = map:FindFirstChild(name)
		for _, item in if folder then folder:GetDescendants() else {} do
			-- (of the floor only the sites: the rest is one big piece)
			if item:IsA("BasePart") and (name ~= "Floor" or item.Name:find("Site$")) and inside(boxes, item.Position) then
				item:Destroy()
			end
		end
	end
	for _, name in { "Spawns", "TeamWalls" } do
		local old = map:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		small[name]:Clone().Parent = map
	end
	for _, name in { "Walls", "Look", "RoofBarriers" } do
		local folder = map:FindFirstChild(name)
		if folder then
			for _, item in small[name]:GetChildren() do
				item:Clone().Parent = folder
			end
		end
	end
	local camera = map:FindFirstChild("LoadingCamera")
	local view = small:GetAttribute("LoadingCamera")
	if camera and camera:IsA("BasePart") and view then
		camera.CFrame = view
	end
	map:SetAttribute("Small", true)
	return true
end

return SmallMaps
