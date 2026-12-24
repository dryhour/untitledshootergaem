-- What the ground looks to be made of, on clients. A map can be drawn with meshes that nothing hits (Nuked Town's Look), over a
-- plain floor that is what bullets and feet do hit: so its sand is looked for apart, in every mesh of the map whose
-- Material is Sand. To make another count, set its Material to Sand, and see that its CollisionFidelity follows its shape
-- (Box would make sand of everything under it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrentMap = require(script.Parent:WaitForChild("CurrentMap"))

local UP = 3 -- studs over what was hit that the sand drawn there can be
local DOWN = 0.4 -- and under it

local Ground = {}

Ground.SandColor = Color3.fromRGB(206, 178, 134)

local sands: WorldModel? = nil -- the map's sand that nothing hits, by itself, out of the world
local of: Instance? = nil -- the map it is from

local function sandOf(map: Instance): WorldModel
	local current = sands
	if current and of == map then
		return current
	end
	if current then
		current:Destroy()
	end
	local world = Instance.new("WorldModel")
	world.Name = "GroundSand"
	-- the original has all of it, however much of the one being played has been sent
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local maps = assets and assets:FindFirstChild("Maps")
	local source = maps and maps:FindFirstChild(map.Name) or map
	for _, item in source:GetDescendants() do
		if item:IsA("MeshPart") and item.Material == Enum.Material.Sand and not item.CanQuery then
			local copy = item:Clone()
			copy:ClearAllChildren()
			copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = true, false, false, true
			copy.Parent = world
		end
	end
	world.Parent = ReplicatedStorage -- (rays find nothing in one that is nowhere)
	sands, of = world, map
	return world
end

-- If what was hit is sand to look at: where its surface is, and which way that faces.
function Ground.sand(hit: RaycastResult): (Vector3?, Vector3)
	local map = CurrentMap.get()
	if map and hit.Normal.Y > 0.5 and hit.Instance:IsDescendantOf(map) then
		local top = sandOf(map):Raycast(hit.Position + Vector3.yAxis * UP, Vector3.yAxis * -(UP + DOWN))
		if top then
			return top.Position, top.Normal
		end
	end
	if hit.Material == Enum.Material.Sand then
		return hit.Position, hit.Normal
	end
	return nil, hit.Normal
end

function Ground.material(hit: RaycastResult): Enum.Material
	return if Ground.sand(hit) then Enum.Material.Sand else hit.Material
end

return Ground
