--!native
local Vagabond = {VRay = {}, Trace = {}}

--
-- Realtime Voxel Raytracer
--

function RoundV3(V3, Step)
	return Vector3.new(math.round(V3.X/Step)*Step,math.round(V3.Y/Step)*Step,math.round(V3.Z/Step)*Step)
end

function Vagabond.VRay.New(Direction, Origin, Distance, voxelScale)
	local resultTable = {}

	local delta = Direction.unit * Distance
	local longestAxis = math.max(math.abs(delta.x), math.abs(delta.y), math.abs(delta.z))

	local step = delta / longestAxis
	step = step * voxelScale

	local currentPos = Origin
	for _ = 1, longestAxis / voxelScale do
		table.insert(resultTable, RoundV3(currentPos, voxelScale))
		currentPos = currentPos + step
	end

	return resultTable
end

-- Which blocks of the world have nothing in them, kept for BLOCK_LIFE seconds (things move): a ray steps through an empty one
-- without asking the engine about each of its voxels. Big blocks first, and small ones inside those that aren't empty.
local BLOCK_LIFE = 3
local MOST_BLOCKS = 60000
local blockOverlap = OverlapParams.new()
blockOverlap.MaxParts = 1

local function emptyBlocks(size: number)
	local blocks: { [Vector3]: number } = {} -- until when: positive for an empty block, negative for one that isn't
	local count = 0
	return function(block: Vector3, resolution: number, now: number): boolean
		local known = blocks[block]
		if known and math.abs(known) > now then
			return known > 0
		end
		if not known then
			if count >= MOST_BLOCKS then
				table.clear(blocks)
				count = 0
			end
			count += 1
		end
		-- a voxel's width bigger, so voxels on its edge are covered too
		local box = Vector3.one * (size + resolution * 2)
		local empty = #workspace:GetPartBoundsInBox(CFrame.new((block + Vector3.one * 0.5) * size), box, blockOverlap) == 0
		blocks[block] = if empty then now + BLOCK_LIFE else -(now + BLOCK_LIFE)
		return empty
	end
end

local BIG, SMALL = 8, 2 -- studs
local bigIsEmpty, smallIsEmpty = emptyBlocks(BIG), emptyBlocks(SMALL)

-- How many more steps from `from` stay inside the block of `size` studs it is in.
local function stepsLeft(from: Vector3, step: Vector3, block: Vector3, size: number): number
	local low = block * size
	local x = if step.X > 0 then (low.X + size - from.X) / step.X elseif step.X < 0 then (low.X - from.X) / step.X else math.huge
	local y = if step.Y > 0 then (low.Y + size - from.Y) / step.Y elseif step.Y < 0 then (low.Y - from.Y) / step.Y else math.huge
	local z = if step.Z > 0 then (low.Z + size - from.Z) / step.Z elseif step.Z < 0 then (low.Z - from.Z) / step.Z else math.huge
	return math.max(math.floor(math.min(x, y, z)), 0)
end

function Vagabond.Trace.Cast(Direction, Origin, Distance, Resolution, Overlap)
	local delta = Direction.Unit * Distance
	local longestAxis = math.max(math.abs(delta.X), math.abs(delta.Y), math.abs(delta.Z))
	local step = delta / longestAxis * Resolution
	local last = math.floor(longestAxis / Resolution)
	local voxel = Vector3.one * Resolution
	local now = os.clock()
	Overlap.MaxParts = 5

	local index = 0
	while index < last do
		local from = Origin + step * index
		index += 1
		local block = (from / BIG):Floor()
		if bigIsEmpty(block, Resolution, now) then
			index += stepsLeft(from, step, block, BIG) -- straight to its far side
			continue
		end
		block = (from / SMALL):Floor()
		if smallIsEmpty(block, Resolution, now) then
			index += stepsLeft(from, step, block, SMALL)
			continue
		end
		local at = RoundV3(from, Resolution)
		local found = workspace:GetPartBoundsInBox(CFrame.new(at), voxel, Overlap)
		local hit = found[#found]
		if hit then
			return {
				Col = hit.Color,
				Mat = hit.Material,
				Ins = hit,
				Nor = hit.CFrame:VectorToWorldSpace(Vector3.new(0, 0, -1)).Unit,
				Pos = at,
			}
		end
	end

	return nil
end

function Vagabond.Trace.Bounced(Direction, Origin, Distance, Resolution, Bounces)
	local Traces = {}

	local Dat = {
		Position = Origin,
		Orientation = Direction,
		Enabled = true,
		Overlap = OverlapParams.new(),
	}
	Dat.Overlap.FilterType = Enum.RaycastFilterType.Exclude

	for BounceCount = 1, Bounces do
		if Dat.Enabled == true then
			local Trace = Vagabond.Trace.Cast(Dat.Orientation, Dat.Position, Distance, Resolution, Dat.Overlap)
			if Trace == nil then Dat.Enabled = false else
				local prepos = Dat.Position
				Dat.Overlap.FilterDescendantsInstances = {Trace.Ins}
				Dat.Orientation = (Dat.Orientation - (2 * Dat.Orientation:Dot(Trace.Nor) * Trace.Nor)) --Reflection
				Dat.Position = Trace.Pos + Trace.Nor * 0.2 --Hit origin
				local dist = (Dat.Position - prepos).Magnitude
				table.insert(Traces, {Pos = Trace.Pos, Col = Trace.Col, Ins = Trace.Ins, Nor = Trace.Nor, Mat = Trace.Mat, Num = BounceCount, Dis = dist})
			end
		end
	end

	return Traces
end

return Vagabond
