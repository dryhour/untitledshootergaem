-- The small maps of Quickplay: the same maps, both bomb sites and every way between them, squeezed. Nothing is stored: a map
-- is made small as the server starts. For another one, give it a line in MAPS and put it in MapPools.quickplay.
local SmallMaps = {}

local FLOOR = 1 -- the height of the ground, which stays where it is

-- middle: what it is squeezed towards      across, up: how much of its width and its height is left
-- pad: studs across a spawn pad (nobody may start in a wall)
-- spawns: where each team can still buy after the buy phase until they walk out, as x, z, x, z on the full map
type Info = { middle: Vector3, across: number, up: number, pad: number, spawns: { [string]: { { number } } } }
local MAPS: { [string]: Info } = {
	["Nuked Town"] = {
		middle = Vector3.new(0, FLOOR, -309.5),
		across = 0.55,
		up = 0.75, -- (more than across: people stay as tall as they are)
		pad = 8.5,
		spawns = {
			Attackers = { { -142, -182, 80, -128 }, { 80, -166, 112, -128 }, { -142, -232, -64, -182 } },
			Defenders = { { -50, -502, 50, -430 } },
		},
	},
}

-- A box after the squeeze. One that stands square to the map comes out exact. A slanted one keeps the way of its longest side,
-- with the others square to that.
local function squeeze(cframe: CFrame, size: Vector3, middle: Vector3, by: Vector3): (CFrame, Vector3)
	local sizes = { size.X, size.Y, size.Z }
	local ways = {} -- where each of its sides goes, and how much longer or shorter it gets
	for index, way in { cframe.XVector, cframe.YVector, cframe.ZVector } do
		ways[index] = way * by
	end
	local order = { 1, 2, 3 }
	table.sort(order, function(a, b)
		return sizes[a] > sizes[b]
	end)
	local new = {}
	local first = ways[order[1]].Unit
	local second = (ways[order[2]] - first * ways[order[2]]:Dot(first)).Unit
	local third = first:Cross(second)
	new[order[1]], new[order[2]] = first, second
	new[order[3]] = if third:Dot(ways[order[3]]) < 0 then -third else third
	for index = 1, 3 do
		sizes[index] *= math.abs(ways[index]:Dot(new[index]))
	end
	return CFrame.fromMatrix(middle + (cframe.Position - middle) * by, new[1], new[2], new[3]), Vector3.new(sizes[1], sizes[2], sizes[3])
end

-- Makes `map` small, if there is a small one of it. The server does it to the one in Assets.Maps as it starts, so everything
-- that looks a map up there (the minimap, the loading screen) finds the small one.
function SmallMaps.apply(map: Instance): boolean
	local info = MAPS[map.Name]
	if not info then
		return false
	end
	local middle, by = info.middle, Vector3.new(info.across, info.up, info.across)
	local colliders = map:FindFirstChild("ClothColliders")
	if colliders then
		colliders:Destroy() -- (they are fitted to the cloth at its full size)
	end
	for _, item in map:GetDescendants() do
		if item:IsA("Texture") and item.Name:find("^Border") then -- (one picture over a whole barrier)
			item.StudsPerTileU *= info.across
			item.StudsPerTileV *= info.up
		elseif item:IsA("BasePart") then
			local cframe, size = squeeze(item.CFrame, item.Size, middle, by)
			if item:IsA("SpawnLocation") then
				item.Size = Vector3.new(info.pad, item.Size.Y, info.pad)
				item.CFrame = item.CFrame.Rotation + cframe.Position
			elseif item.Name == "LoadingCamera" then
				item.CFrame = item.CFrame.Rotation + cframe.Position
			else
				item.Size, item.CFrame = size, cframe
			end
		end
	end
	local areas = Instance.new("Folder")
	areas.Name = "SpawnAreas"
	for team, boxes in info.spawns do
		for _, box in boxes do
			local part = Instance.new("Part")
			part.Name = team
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Transparency = 1
			part.CastShadow = false
			part.Size = Vector3.new(box[3] - box[1], 1, box[4] - box[2]) * Vector3.new(info.across, 1, info.across)
			part.Position = middle + (Vector3.new((box[1] + box[3]) / 2, FLOOR, (box[2] + box[4]) / 2) - middle) * by
			part.Parent = areas
		end
	end
	areas.Parent = map
	map:SetAttribute("Small", true)
	return true
end

return SmallMaps
