-- The small maps of Quickplay: the same places built again on less ground, both bomb sites and every way between them, with
-- crates, doors and houses at their own size. They are in ServerStorage.SmallMaps under the name of the full map (made by
-- art/smalltown, art/smallrig and art/smallvida). For another one, put it there and its name in MapPools.quickplay.
local ServerStorage = game:GetService("ServerStorage")

local SmallMaps = {}

-- Puts the small map in the place of the full one, if there is one. The server does it in Assets.Maps as it starts, so
-- everything that looks a map up there (the minimap, the loading screen) finds the small one. Returns the map to play.
-- (It has the attribute Small, and a folder SpawnAreas: where each team can still buy after the buy phase until they walk out.)
function SmallMaps.apply(map: Instance): Instance
	local folder = ServerStorage:FindFirstChild("SmallMaps")
	local small = folder and folder:FindFirstChild(map.Name)
	if not small then
		warn(`No small map of {map.Name} in ServerStorage.SmallMaps: playing the full one`)
		return map
	end
	local new = small:Clone()
	new.Parent = map.Parent
	map:Destroy()
	return new
end

return SmallMaps
