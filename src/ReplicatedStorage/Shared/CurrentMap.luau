-- The map being played: the one in workspace.CurrentMap. As the server starts (Server.server), whatever is
-- in there for testing is taken out and a copy of a random map from ReplicatedStorage.Assets.Maps goes in.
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

-- Every map that can be played, by name (the tutorial's isn't one).
function CurrentMap.names(): { string }
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local maps = assets and assets:FindFirstChild("Maps")
	local list = {}
	for _, map in if maps then maps:GetChildren() else {} do
		if map.Name ~= "Tutorial" then
			table.insert(list, map.Name)
		end
	end
	table.sort(list)
	return list
end

-- Server only, once, before the services start: picks the map.
function CurrentMap.load(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local maps = assets and assets:FindFirstChild("Maps")
	local choices = if maps then maps:GetChildren() else {}
	if #choices == 0 then
		warn("No maps in ReplicatedStorage.Assets.Maps: keeping what is in workspace.CurrentMap")
		return CurrentMap.get()
	end
	local holder = workspace:FindFirstChild("CurrentMap")
	if not holder then
		holder = Instance.new("Folder")
		holder.Name = "CurrentMap"
		holder.Parent = workspace
	end
	holder:ClearAllChildren()
	local chosen: Instance? = nil
	local flags = require(script.Parent.FLAGS) :: any
	local wanted = flags.MAP :: string
	if flags.MODE == "quickplay" and not table.find((require(script.Parent.MapPools) :: any).quickplay, wanted) then
		wanted = "" -- (there is no small one of that)
	end
	if type(wanted) == "string" and wanted ~= "" then
		for _, choice in choices do
			if choice.Name:lower() == wanted:lower() then
				chosen = choice
			end
		end
		if not chosen then
			warn(`No map called {wanted} in Assets.Maps: picking one at random`)
		end
	end
	if not chosen then
		for index = #choices, 1, -1 do -- the tutorial's map is only ever asked for by name
			if choices[index].Name == "Tutorial" then
				table.remove(choices, index)
			end
		end
		-- the maps this mode is played on (MapPools), or any when it names none
		local mode = tostring(flags.MODE)
		local named = (require(script.Parent.MapPools) :: any)[mode] or {}
		local pool = {}
		for _, choice in choices do
			local modes = choice:GetAttribute("Modes")
			local tagged = type(modes) == "string" and table.find(string.split((modes:gsub("%s", "")), ","), mode) ~= nil
			if tagged or table.find(named, choice.Name) then
				table.insert(pool, choice)
			end
		end
		if #pool > 0 then
			choices = pool
		elseif #named > 0 then
			warn(`No map for the {mode} mode in Assets.Maps (MapPools): picking any`)
		end
	end
	local original = chosen or choices[Random.new():NextInteger(1, #choices)]
	if flags.MODE == "quickplay" then
		original = (require(script.Parent.SmallMaps) :: any).apply(original) -- (takes its place, so that everything that reads it there gets the small one)
	end
	local map = original:Clone()
	map.Parent = holder
	return map
end

return CurrentMap
