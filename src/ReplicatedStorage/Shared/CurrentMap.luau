-- The map being played: the one in workspace.CurrentMap. As the server starts (Server.server), whatever is
-- in there for testing is taken out and a copy of a random map from ReplicatedStorage.Maps goes in.
-- A map is a folder with Floor (parts named ...Site are bomb sites), Walls, Cover, Ramps, Spawns and TeamWalls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrentMap = {}

-- The map, or nil before there is one.
function CurrentMap.get(): Instance?
	local holder = workspace:FindFirstChild("CurrentMap")
	return holder and holder:GetChildren()[1]
end

-- The map, once there is one. For clients.
function CurrentMap.wait(): Instance
	local holder = workspace:WaitForChild("CurrentMap")
	local map = CurrentMap.get()
	while not map do
		holder.ChildAdded:Wait()
		map = CurrentMap.get()
	end
	return map
end

-- Server only, once, before the services start: picks the map.
function CurrentMap.load(): Instance?
	local maps = ReplicatedStorage:FindFirstChild("Maps")
	local choices = if maps then maps:GetChildren() else {}
	if #choices == 0 then
		warn("No maps in ReplicatedStorage.Maps: keeping what is in workspace.CurrentMap")
		return CurrentMap.get()
	end
	local holder = workspace:FindFirstChild("CurrentMap")
	if not holder then
		holder = Instance.new("Folder")
		holder.Name = "CurrentMap"
		holder.Parent = workspace
	end
	holder:ClearAllChildren()
	local map = choices[Random.new():NextInteger(1, #choices)]:Clone()
	map.Parent = holder
	return map
end

return CurrentMap
