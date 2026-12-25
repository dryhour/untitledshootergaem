-- The map's potentially visible set: which spots on it could see which. The floor is cut into cells CELL studs across
-- (on every level something can stand: the floor, ramps, the tops of cover), and two cells see each other if a line
-- between them, at any of a few heights a body has, passes no wall, floor or ramp. Cover, team walls and smokes don't
-- count: they can be shot through or go away. Nor does what is see-through, like glass and grates. Each cell also counts as seeing what the cells around it see, so
-- what is seen is never less than what could be: the ones next to it, and on a bigger map further out (ALLOWANCE), where
-- people come into view from further away and there is more ground to be late over. One bit per pair, worked out once for the map over many frames. Seeing
-- goes both ways, so each pair is kept once.
--
-- VisibilityService asks it which enemies a side could see. Anywhere with no cell (the top of a wall, out of the
-- map) is answered "yes": it never hides what might be there. The cells can still miss a view (through a narrow gap, or
-- from higher up than someone standing), so there is `clear` for whether one spot really sees another.
local RunService = game:GetService("RunService")

local CurrentMap = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").CurrentMap)

local CELL = 8 -- studs
local LEVELS = 4 -- most floors found above one another in a column
local HEADROOM = 4.5 -- studs above a floor for it to be somewhere to stand
local STAND = 3.7 -- from the floor to the middle of a root part
-- heights above the floor that lines are drawn between, one pair at a time: high over low walls, and low under
local RAYS = { { 5.8, 5.8 }, { 3.2, 3.2 }, { 5.8, 1.5 }, { 1.5, 5.8 } }
-- how many cells out that is: one on a map up to SMALL studs long, and one more for each ALLOWANCE studs past that, at most
-- MOST_OUT (Nuked Town, 380 studs: 1; La Vida, 440: 2; Oilrig, 490: 3)
local SMALL = 380
local ALLOWANCE = 60
local MOST_OUT = 4
local BUDGET = 0.012 -- seconds of each frame spent on it while it is being worked out

local Pvs = {}

local cells: { Vector3 } = {} -- where each one's floor is. A column's cells come one after another, the highest first.
local firsts = buffer.create(0) -- for each column (from 0), its first cell (0: it has none), and how many it has
local FIRST_BYTES = 5
local columnCount = 0
local width = 0 -- columns along x
local origin = Vector3.zero
local seen: buffer? = nil -- a bit for each pair of cells (pairAt), grown (cellsOut)
local ready = false
local building = false
local sightParams: RaycastParams? = nil -- hits only what can't be seen through

local function columnIndex(x: number, z: number): number?
	local cx = math.floor((x - origin.X) / CELL)
	local cz = math.floor((z - origin.Z) / CELL)
	if cx < 0 or cz < 0 or cx >= width then
		return nil
	end
	return cz * width + cx
end

-- A column's first cell and how many it has (0: none).
local function cellsIn(column: number?): (number, number)
	if not column or column < 0 or column >= columnCount then
		return 0, 0
	end
	return buffer.readu32(firsts, column * FIRST_BYTES), buffer.readu8(firsts, column * FIRST_BYTES + 4)
end

-- The cell someone whose root part is at `position` stands in (or over), or nil if there is none.
function Pvs.cellAt(position: Vector3): number?
	if not ready then
		return nil
	end
	local first, count = cellsIn(columnIndex(position.X, position.Z))
	if count == 0 then
		return nil
	end
	local feet = position.Y - STAND
	for index = first, first + count - 1 do
		if cells[index].Y <= feet + 2.5 then
			return index -- the highest floor not above them
		end
	end
	return first + count - 1
end

-- Which bit is cells `a` and `b`'s, whichever way round.
local function pairAt(a: number, b: number): number
	if a < b then
		a, b = b, a
	end
	return a * (a - 1) // 2 + b - 1
end

-- Whether cells `a` and `b` could see each other. Nil cells see everything.
function Pvs.sees(a: number?, b: number?): boolean
	if not ready or not a or not b then
		return true
	end
	local at = pairAt(a, b)
	return bit32.btest(buffer.readu8(seen :: buffer, at // 8), bit32.lshift(1, at % 8))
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
	return table.clone(cells)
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

-- What can't be seen through: the walls, floors and ramps, but for parts that are partly see-through. (Ones that don't
-- show at all count: they are what is hit in place of the map's Look.)
local function solids(map: Instance): { Instance }
	local list = {}
	for _, folder in folders(map, { "Walls", "Floor", "Ramps" }) do
		local parts, all = {}, true
		for _, item in folder:GetDescendants() do
			if item:IsA("BasePart") then
				if item.Transparency > 0.05 and item.Transparency < 0.95 then
					all = false
				else
					table.insert(parts, item)
				end
			end
		end
		if all then
			table.insert(list, folder)
		else
			table.move(parts, 1, #parts, #list + 1, list)
		end
	end
	return list
end

-- Whether nothing solid of the map is between two spots.
function Pvs.clear(from: Vector3, to: Vector3): boolean
	return not sightParams or not workspace:Raycast(from, to - from, sightParams)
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
	columnCount = width * depth
	firsts = buffer.create(columnCount * FIRST_BYTES)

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
						table.insert(cells, hit.Position)
						local first, count = cellsIn(column)
						buffer.writeu32(firsts, column * FIRST_BYTES, if count == 0 then #cells else first)
						buffer.writeu8(firsts, column * FIRST_BYTES + 4, count + 1)
					end
				end
				top = hit.Position.Y - 0.5
			end
		end
	end
end

-- How many cells out each one's sight is grown, for a map this size: how far apart its furthest cells are, along x or z.
local function cellsOut(): number
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, cell in cells do
		low, high = low:Min(cell), high:Max(cell)
	end
	local long = if #cells > 0 then math.max(high.X - low.X, high.Z - low.Z) + CELL else 0
	return math.clamp(1 + math.round((long - SMALL) / ALLOWANCE), 1, MOST_OUT)
end

-- The cells around one (the columns up to `out` from it, on about its level), itself included. Past those right next to it,
-- only the ones `open` says it sees: somewhere it could go straight to, not the far side of a wall.
local function neighbours(index: number, column: number, out: number, open: (number, number) -> boolean): { number }
	local around = {}
	local cx, cz = column % width, column // width
	for dz = -out, out do
		for dx = -out, out do
			local beside = math.abs(dx) <= 1 and math.abs(dz) <= 1
			if cx + dx >= 0 and cx + dx < width then
				local first, count = cellsIn((cz + dz) * width + cx + dx)
				for other = first, first + count - 1 do
					if math.abs(cells[other].Y - cells[index].Y) < 10 and (beside or open(index, other)) then
						table.insert(around, other)
					end
				end
			end
		end
	end
	return around
end

local function work(map: Instance)
	local started = os.clock()
	findCells(map)
	local count = #cells
	local rowBytes = math.ceil(count / 32) * 4
	local raw = buffer.create(rowBytes * count)
	local blockParams = RaycastParams.new()
	blockParams.FilterType = Enum.RaycastFilterType.Include
	blockParams.FilterDescendantsInstances = solids(map)
	sightParams = blockParams

	local function set(row: number, column: number)
		local at = (row - 1) * rowBytes + (column - 1) // 8
		buffer.writeu8(raw, at, bit32.bor(buffer.readu8(raw, at), bit32.lshift(1, (column - 1) % 8)))
	end
	local frame = os.clock()
	local rays, checked = 0, 0
	for a = 1, count do
		set(a, a)
		local from = cells[a]
		for b = a + 1, count do
			local to = cells[b]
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

	-- grown: a cell sees what the ones around it see. A pair counts if either sees the other.
	local out = cellsOut()
	local function open(a: number, b: number): boolean
		return bit32.btest(buffer.readu8(raw, (a - 1) * rowBytes + (b - 1) // 8), bit32.lshift(1, (b - 1) % 8))
	end
	local grown = buffer.create(math.ceil(count * (count + 1) / 2 / 8))
	local row = buffer.create(rowBytes) -- one cell's
	local words = rowBytes // 4
	for column = 0, columnCount - 1 do
		local first, floors = cellsIn(column)
		for index = first, first + floors - 1 do
			buffer.fill(row, 0, 0)
			for _, other in neighbours(index, column, out, open) do
				local from = (other - 1) * rowBytes
				for w = 0, words - 1 do
					buffer.writeu32(row, w * 4, bit32.bor(buffer.readu32(row, w * 4), buffer.readu32(raw, from + w * 4)))
				end
			end
			for w = 0, words - 1 do
				local bits = buffer.readu32(row, w * 4)
				while bits ~= 0 do
					local low = bit32.countrz(bits)
					bits = bit32.band(bits, bits - 1)
					local at = pairAt(index, w * 32 + low + 1)
					buffer.writeu8(grown, at // 8, bit32.bor(buffer.readu8(grown, at // 8), bit32.lshift(1, at % 8)))
				end
			end
			if os.clock() - frame > BUDGET then
				RunService.Heartbeat:Wait()
				frame = os.clock()
			end
		end
	end
	seen = grown
	ready = true
	print(string.format("Pvs: %d cells, allowance %d, %d rays, %.1f KB, %.1fs", count, out * CELL, rays, buffer.len(grown) / 1024, os.clock() - started))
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
