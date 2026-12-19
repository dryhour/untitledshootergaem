-- Ability walls (Flame Wall, Water Wall) hide what is behind them. The server tags each one while it stands (AgentAbilities),
-- and this says whether one stands between two points, so outlines are not drawn through them.
local CollectionService = game:GetService("CollectionService")

local SightWalls = { Tag = "SightWall" }

-- Whether the line from `from` to `to` passes through any standing wall.
function SightWalls.blocks(from: Vector3, to: Vector3): boolean
	for _, wall in CollectionService:GetTagged(SightWalls.Tag) do
		if not wall:IsA("BasePart") then
			continue
		end
		local a = wall.CFrame:PointToObjectSpace(from)
		local b = wall.CFrame:PointToObjectSpace(to)
		local half = wall.Size / 2
		local d = b - a
		local lo, hi = 0, 1
		for _, axis in { "X", "Y", "Z" } do
			local start, step, size = (a :: any)[axis], (d :: any)[axis], (half :: any)[axis]
			if math.abs(step) < 1e-6 then
				if math.abs(start) > size then
					lo, hi = 1, 0
					break
				end
			else
				local t1, t2 = (-size - start) / step, (size - start) / step
				lo = math.max(lo, math.min(t1, t2))
				hi = math.min(hi, math.max(t1, t2))
			end
		end
		if lo <= hi then
			return true
		end
	end
	return false
end

return SightWalls
