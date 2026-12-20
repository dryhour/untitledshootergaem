-- The map's potentially visible set: which spots on it could see which. The floor is cut into cells CELL studs across
-- (on every level something can stand: the floor, ramps, the tops of cover), and two cells see each other if a line
-- between them, at any of a few heights a body has, passes no wall, floor or ramp. Cover, team walls and smokes don't
-- count: they can be shot through or go away. Each cell also counts as seeing what the cells next to it see, so
-- what is seen is never less than what could be. One bit per pair, worked out once for the map over many frames.
--
-- VisibilityService asks it which enemies a side could see. Anywhere with no cell (the top of a wall, out of the
-- map) is answered "yes": it never hides what might be there.
local RunService = game:GetService("RunService")

local CurrentMap = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").CurrentMap)

local CELL = 8 -- studs
local LEVELS = 4 -- most floors found above one another in a column
local HEADROOM = 4.5 -- studs above a floor for it to be somewhere to stand
local STAND = 3.7 -- from the floor to the middle of a root part
-- heights above the floor that lines are drawn between, one pair at a time: high over low walls, and low under
local RAYS = { { 5.8, 5.8 }, { 3.2, 3.2 }, { 5.8, 1.5 }, { 1.5, 5.8 } }
local BUDGET = 0.012 -- seconds of each frame spent on it while it is being worked out

type Cell = { position: Vector3, column: number }

local Pvs = {}

local cells: { Cell } = {}
local columns: { [number]: { number } } = {} -- column index -> its cells, lowest first
local width = 0 -- columns along x
local origin = Vector3.zero
local rowBytes = 0
local seen: buffer? = nil -- one row per cell: the cells it sees, grown by one cell
local ready = false
local building = false

local function columnIndex(x: number, z: number): number?
	local cx = math.floor((x - origin.X) / CELL)
	local cz = math.floor((z - origin.Z) / CELL)
	if cx < 0 or cz < 0 or cx >= width then
		return nil
	end
	return cz * width + cx
end

-- The cell someone whose root part is at `position` stands in (or over), or nil if there is none.
function Pvs.cellAt(position: Vector3): number?
	if not ready then
		return nil
	end
	local column = columnIndex(position.X, position.Z)
	local list = column and columns[column]
	if not list then
		return nil
	end
	local feet = position.Y - STAND
	local best = list[1]
	for _, index in list do
		if cells[index].position.Y <= feet + 2.5 then
			best = index -- the highest floor not above them
		end
	end
	return best
end

local function bit(row: number, column: number): boolean
	local data = seen :: buffer
	local at = (row - 1) * rowBytes + (column - 1) // 8
	return bit32.btest(buffer.readu8(data, at), bit32.lshift(1, (column - 1) % 8))
end

-- Whether cells `a` and `b` could see each other. Nil cells see everything.
function Pvs.sees(a: number?, b: number?): boolean
	if not ready or not a or not b then
		return true
	end
	return bit(a, b) or bit(b, a)
end

function Pvs.isReady(): boolean
	return ready
end

-- How many cells there are (numbered 1 to this).
function Pvs.count(): number
	return #cells
end

-- Every cell's floor position, for drawing them (the `pvs` command).
function Pvs.cellPositions(): { Vector3 }
	local list = {}
	for _, cell in cells do
		table.insert(list, cell.position)
	end
	return list
end

local function folders(map: Instance, names: { string }): { Instance }
	local list = {}
	for _, name in names do
		local found = map:FindFirstChild(name)
		if found then
			table.insert(list, found)
		end
	end
	return list
end

local function findCells(map: Instance)
	local mapParts = {}
	for _, folder in folders(map, { "Floor", "Walls", "Ramps", "Cover" }) do
		for _, item in folder:GetDescendants() do
			if item:IsA("BasePart") then
				table.insert(mapParts, item)
			end
		end
	end
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in mapParts do
		local half = part.CFrame:VectorToWorldSpace(part.Size / 2)
		local reach = Vector3.new(math.abs(half.X), math.abs(half.Y), math.abs(half.Z))
		-- (a rotated part's box is bigger than this; the floors are flat)
		low = low:Min(part.Position - reach)
		high = high:Max(part.Position + reach)
	end
	origin = Vector3.new(low.X, 0, low.Z)
	width = math.ceil((high.X - low.X) / CELL)
	local depth = math.ceil((high.Z - low.Z) / CELL)

	local standParams = RaycastParams.new()
	standParams.FilterType = Enum.RaycastFilterType.Include
	standParams.FilterDescendantsInstances = folders(map, { "Floor", "Walls", "Ramps", "Cover" })
	local walls = map:FindFirstChild("Walls")
	for cz = 0, depth - 1 do
		for cx = 0, width - 1 do
			local x = origin.X + (cx + 0.5) * CELL
			local z = origin.Z + (cz + 0.5) * CELL
			local top = high.Y + 10
			local column = cz * width + cx
			for _ = 1, LEVELS do
				local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top - low.Y + 10), 0), standParams)
				if not hit then
					break
				end
				local onWall = walls and hit.Instance:IsDescendantOf(walls)
				if hit.Normal.Y > 0.6 and not onWall then
					local up = workspace:Raycast(hit.Position + Vector3.yAxis * 0.1, Vector3.yAxis * HEADROOM, standParams)
					if not up then
						table.insert(cells, { position = hit.Position, column = column })
						local list = columns[column] or {}
						table.insert(list, 1, #cells) -- found top down: kept lowest first
						columns[column] = list
					end
				end
				top = hit.Position.Y - 0.5
			end
		end
	end
end

-- The cells next to each one (the columns around it, on about its level), itself included.
local function neighbours(): { { number } }
	local list = {}
	for index, cell in cells do
		local around = {}
		local cx, cz = cell.column % width, cell.column // width
		for dz = -1, 1 do
			for dx = -1, 1 do
				local near = columns[(cz + dz) * width + cx + dx]
				if near and cx + dx >= 0 and cx + dx < width then
					for _, other in near do
						if math.abs(cells[other].position.Y - cell.position.Y) < 10 then
							table.insert(around, other)
						end
					end
				end
			end
		end
		list[index] = around
	end
	return list
end

local function work(map: Instance)
	local started = os.clock()
	findCells(map)
	local count = #cells
	rowBytes = math.ceil(count / 32) * 4
	local raw = buffer.create(rowBytes * count)
	local blockParams = RaycastParams.new()
	blockParams.FilterType = Enum.RaycastFilterType.Include
	blockParams.FilterDescendantsInstances = folders(map, { "Walls", "Floor", "Ramps" })

	local function set(row: number, column: number)
		local at = (row - 1) * rowBytes + (column - 1) // 8
		buffer.writeu8(raw, at, bit32.bor(buffer.readu8(raw, at), bit32.lshift(1, (column - 1) % 8)))
	end
	local frame = os.clock()
	local rays, checked = 0, 0
	for a = 1, count do
		set(a, a)
		local from = cells[a].position
		for b = a + 1, count do
			local to = cells[b].position
			for _, heights in RAYS do
				rays += 1
				local start = from + Vector3.yAxis * heights[1]
				if not workspace:Raycast(start, to + Vector3.yAxis * heights[2] - start, blockParams) then
					set(a, b)
					set(b, a)
					break
				end
			end
			checked += 1
			if checked % 128 == 0 and os.clock() - frame > BUDGET then
				RunService.Heartbeat:Wait()
				frame = os.clock()
			end
		end
	end

	-- grown by one cell: a row sees what its neighbours' rows see
	local grown = buffer.create(rowBytes * count)
	local words = rowBytes // 4
	for index, around in neighbours() do
		local base = (index - 1) * rowBytes
		for _, other in around do
			local from = (other - 1) * rowBytes
			for w = 0, words - 1 do
				local at = base + w * 4
				buffer.writeu32(grown, at, bit32.bor(buffer.readu32(grown, at), buffer.readu32(raw, from + w * 4)))
			end
		end
		if index % 64 == 0 and os.clock() - frame > BUDGET then
			RunService.Heartbeat:Wait()
			frame = os.clock()
		end
	end
	seen = grown
	ready = true
	print(string.format("Pvs: %d cells, %d rays, %.1f KB, %.1fs", count, rays, rowBytes * count / 1024, os.clock() - started))
end

-- Works it out for the current map, over the frames to come. Until it is done, everyone sees everyone.
function Pvs.build()
	if building then
		return
	end
	local map = CurrentMap.get()
	if not map then
		warn("Pvs: no map to work out")
		return
	end
	building = true
	task.spawn(work, map)
end

return Pvs
