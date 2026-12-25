-- What grenades do to cover, shared by both sides. Each client cuts the blocks up for itself
-- (CoverController), from the same pattern, so everyone gets the same hole. On the server the blocks
-- stay whole: it remembers where the holes are, and raycast() here sees through them. For moving people about it
-- makes the same cut, out of clients' sight (ServerScriptService.Modules.ServerCover).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))

local JITTER = 0.35 -- how uneven the pieces are: each site is moved up to this share of PieceSize

local CoverBreak = {}

CoverBreak.SmallestRest = 2 -- cubic studs; less than this left standing goes flying too

-- A RaycastResult, or our own for the inside of a hole.
export type Hit = { Instance: BasePart, Position: Vector3, Normal: Vector3, Material: Enum.Material, Distance: number }

local function inBox(part: BasePart, point: Vector3, margin: number): boolean
	local at = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2 + Vector3.one * margin
	return math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z
end

-- Whether a blast reaches a part, by its bounding box.
function CoverBreak.touches(part: BasePart, position: Vector3, radius: number?): boolean
	local half = part.Size / 2
	local at = part.CFrame:PointToObjectSpace(position)
	return (at - at:Max(-half):Min(half)).Magnitude < (radius or Config.BreakRadius)
end

-- The sites to give GeometryService:FragmentAsync for a blast at `position`: an uneven grid around the
-- blast that depends only on `position` and `seed`. If some of `part` is out of reach, the first
-- entry is a list of sites, which makes one piece of it. Nil if there is nothing to cut.
function CoverBreak.sites(part: BasePart, position: Vector3, seed: number, blastRadius: number?): { any }?
	local spacing, radius = Config.PieceSize, blastRadius or Config.BreakRadius
	local reach = radius + spacing * 1.5
	local n = math.ceil(reach / spacing)
	local inside: { any } = {}
	local outside = {}
	for x = -n, n do
		for y = -n, n do
			for z = -n, n do
				local offset = Vector3.new(x, y, z) * spacing
				if offset.Magnitude > reach or not inBox(part, position + offset, spacing / 2) then
					continue
				end
				local rng = Random.new((seed * 1000003 + (x + 50) * 10007 + (y + 50) * 101 + (z + 50)) % 2 ^ 31)
				local jitter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
				offset += jitter * JITTER * spacing
				table.insert(if offset.Magnitude < radius then inside else outside, position + offset)
			end
		end
	end
	if #inside == 0 then
		return nil
	end
	if #outside > 0 then
		table.insert(inside, 1, outside)
	end
	return inside
end

---------------------------------------------------------------------
-- Holes: server only, so on a client these are plain casts
---------------------------------------------------------------------
local holes: { [BasePart]: { { center: Vector3, radius: number } } } = {}

-- Forgets every hole, when cover is put back.
function CoverBreak.reset()
	table.clear(holes)
end

-- Whether nothing has been blown out of `block` yet.
function CoverBreak.isWhole(block: BasePart): boolean
	return holes[block] == nil
end

-- Remembers that a blast at `position` went through `block`.
function CoverBreak.open(block: BasePart, position: Vector3, radius: number?)
	local list = holes[block]
	if not list then
		list = {}
		holes[block] = list
		block.Destroying:Once(function()
			holes[block] = nil
		end)
	end
	table.insert(list, { center = position, radius = radius or Config.BreakRadius })
end

-- The middle of the hole in this block that a point is in, if it is in one.
local function holeAt(block: BasePart, point: Vector3): ({ center: Vector3, radius: number })?
	local list: { { center: Vector3, radius: number } } = holes[block] or {}
	for _, hole in list do
		if (point - hole.center).Magnitude < hole.radius then
			return hole
		end
	end
	return nil
end

-- For a ray in one of the block's holes at `from`: where it meets what is left of the block, if it
-- does, and which way that faces.
local function leaveHole(block: BasePart, from: Vector3, unit: Vector3): (Vector3?, Vector3)
	local point, normal = from, -unit
	for _ = 1, 16 do
		local hole = holeAt(block, point)
		if not hole then
			break
		end
		local center = hole.center
		local to = point - center
		local along = to:Dot(unit)
		local out = -along + math.sqrt(math.max(along * along - to:Dot(to) + hole.radius ^ 2, 0))
		point += unit * (out + 0.01)
		normal = (center - point).Unit
	end
	return if inBox(block, point, 0) then point else nil, normal
end

-- Whether a cast with these params can hit the block.
local function allowed(params: RaycastParams, block: BasePart): boolean
	local listed = false
	for _, item in params.FilterDescendantsInstances do
		if item == block or block:IsDescendantOf(item) then
			listed = true
			break
		end
	end
	return listed == (params.FilterType == Enum.RaycastFilterType.Include)
end

-- workspace:Raycast, but through the holes.
function CoverBreak.raycast(origin: Vector3, direction: Vector3, params: RaycastParams): Hit?
	if not next(holes) or direction.Magnitude < 1e-6 then
		return workspace:Raycast(origin, direction, params) :: any
	end
	local unit, length = direction.Unit, direction.Magnitude
	local best: Hit? = nil
	local function consider(block: BasePart, from: Vector3)
		local point, normal = leaveHole(block, from, unit)
		if not point then
			return
		end
		local distance = (point - origin):Dot(unit)
		if distance < length and (not best or distance < best.Distance) then
			best = { Instance = block, Position = point, Normal = normal, Material = block.Material, Distance = distance }
		end
	end

	-- a ray that starts in a hole, so inside the whole block, wouldn't see the block at all
	for block in holes do
		if inBox(block, origin, 0) and holeAt(block, origin) and allowed(params, block) then
			consider(block, origin)
		end
	end

	local travelled = 0
	for _ = 1, 16 do
		local hit = workspace:Raycast(origin + unit * travelled, unit * (length - travelled), params)
		if not hit then
			break
		end
		local distance = travelled + hit.Distance
		if best and best.Distance <= distance then
			break
		end
		local block = hit.Instance :: BasePart
		if not holeAt(block, hit.Position) then
			return { Instance = block, Position = hit.Position, Normal = hit.Normal, Material = hit.Material, Distance = distance }
		end
		consider(block, hit.Position)
		travelled = distance + 0.005 -- on from just inside it, where a ray no longer sees it
		if travelled >= length then
			break
		end
	end
	return best
end

-- workspace:Spherecast for a ball, but through the holes. In a hole it goes by the middle of the ball.
function CoverBreak.spherecast(origin: Vector3, radius: number, move: Vector3, params: RaycastParams): Hit?
	local hit = workspace:Spherecast(origin, radius, move, params)
	if not next(holes) or (hit and not holeAt(hit.Instance :: BasePart, hit.Position)) or move.Magnitude < 1e-6 then
		return hit :: any
	end
	local ray = CoverBreak.raycast(origin, move.Unit * (move.Magnitude + radius), params)
	if not ray then
		return nil
	end
	ray.Distance = math.max(ray.Distance - radius, 0)
	return ray
end

-- Whether any of `part` is really in a box, for one that has been broken: overlap checks go by the whole box a part
-- fits in, so they still find a wall where there is only a hole. Rays through the box, both ways as a ray doesn't see
-- what it starts inside, and raycast() above goes through the holes.
local ACROSS = { Vector2.zero, Vector2.new(-0.9, -0.9), Vector2.new(-0.9, 0.9), Vector2.new(0.9, -0.9), Vector2.new(0.9, 0.9) }
local function fills(part: BasePart, box: CFrame, size: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { part }
	local half = size / 2
	local function hit(a: Vector3, b: Vector3): boolean
		local from, to = box * a, box * b
		return CoverBreak.raycast(from, to - from, params) ~= nil or CoverBreak.raycast(to, from - to, params) ~= nil
	end
	for _, at in ACROSS do
		local x, z = at.X * half.X, at.Y * half.Z
		if hit(Vector3.new(x, -half.Y, z), Vector3.new(x, half.Y, z)) then
			return true
		end
	end
	for level = -0.9, 0.9, 0.45 do
		local y = level * half.Y
		if
			hit(Vector3.new(-half.X, y, 0), Vector3.new(half.X, y, 0))
			or hit(Vector3.new(0, y, -half.Z), Vector3.new(0, y, half.Z))
		then
			return true
		end
	end
	return false
end

-- Marks a piece a client's cut left standing: the box it fits in is still the whole wall's (CoverController).
CoverBreak.Piece = "CutPiece"

-- Whether anything solid is in a box: workspace:GetPartBoundsInBox, but not what has been blown out of it.
function CoverBreak.blocked(box: CFrame, size: Vector3, overlap: OverlapParams): boolean
	for _, part in workspace:GetPartBoundsInBox(box, size, overlap) do
		if not (holes[part] or part:GetAttribute(CoverBreak.Piece)) or fills(part, box, size) then
			return true
		end
	end
	return false
end

return CoverBreak
