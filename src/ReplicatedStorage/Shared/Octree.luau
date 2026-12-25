-- Things that each reach some way around where they are, kept in boxes within boxes (eight in each), to find those that
-- reach a place without looking at every one. Each box knows the furthest that anything in it reaches, so one that is too
-- far away is passed over with all that is in it. Things don't move: take one out and put it in again.
local Octree = {}
Octree.__index = Octree

local FULL = 8 -- things in a box before it is divided
local LEAST = 2 -- studs from the middle of a box to its side: one this small isn't divided

type Entry = { item: any, at: Vector3, reach: number, box: Box, index: number }
type Box = {
	middle: Vector3,
	half: number, -- from its middle to its sides
	reach: number, -- the furthest anything in it reaches, or more: it isn't lowered until the box is empty
	count: number, -- things in it, and in the boxes within it
	entries: { Entry }, -- those that are in none of the boxes within it
	inner: { [number]: Box }?, -- by octant, once it is divided
	outer: Box?,
}
export type Octree = typeof(setmetatable({} :: { root: Box?, entries: { [any]: Entry } }, Octree))

local function newBox(middle: Vector3, half: number, outer: Box?): Box
	return { middle = middle, half = half, reach = 0, count = 0, entries = {}, inner = nil, outer = outer }
end

local function octant(box: Box, at: Vector3): number
	local middle = box.middle
	return (if at.X >= middle.X then 1 else 0) + (if at.Y >= middle.Y then 2 else 0) + (if at.Z >= middle.Z then 4 else 0)
end

local function innerBox(box: Box, inner: { [number]: Box }, which: number): Box
	local found = inner[which]
	if not found then
		local quarter = box.half / 2
		local way = Vector3.new(
			if bit32.btest(which, 1) then 1 else -1,
			if bit32.btest(which, 2) then 1 else -1,
			if bit32.btest(which, 4) then 1 else -1
		)
		found = newBox(box.middle + way * quarter, quarter, box)
		inner[which] = found
	end
	return found
end

local function holds(box: Box, at: Vector3): boolean
	local from = at - box.middle
	return math.max(math.abs(from.X), math.abs(from.Y), math.abs(from.Z)) < box.half
end

local function put(box: Box, entry: Entry)
	while true do
		box.count += 1
		box.reach = math.max(box.reach, entry.reach)
		local inner = box.inner
		if not inner then
			break
		end
		box = innerBox(box, inner, octant(box, entry.at))
	end
	table.insert(box.entries, entry)
	entry.box, entry.index = box, #box.entries
	if #box.entries > FULL and box.half > LEAST then
		local entries = box.entries
		local inner: { [number]: Box } = {}
		box.entries, box.inner = {}, inner
		for _, each in entries do
			put(innerBox(box, inner, octant(box, each.at)), each)
		end
	end
end

function Octree.new(): Octree
	return setmetatable({ root = nil :: Box?, entries = {} :: { [any]: Entry } }, Octree)
end

-- Puts `item` in, which reaches `reach` studs around `at`. (One that is in already is moved.)
function Octree.insert(self: Octree, item: any, at: Vector3, reach: number)
	if self.entries[item] then
		self:remove(item)
	end
	local root = self.root or newBox(at, 64)
	while not holds(root, at) do -- a box twice as big around it, on the side `at` is
		local way = Vector3.new(
			if at.X >= root.middle.X then 1 else -1,
			if at.Y >= root.middle.Y then 1 else -1,
			if at.Z >= root.middle.Z then 1 else -1
		)
		local bigger = newBox(root.middle + way * root.half, root.half * 2)
		if root.count > 0 then
			bigger.inner = { [octant(bigger, root.middle)] = root }
			bigger.count, bigger.reach = root.count, root.reach
			root.outer = bigger
		end
		root = bigger
	end
	self.root = root
	local entry: Entry = { item = item, at = at, reach = reach, box = root, index = 0 }
	self.entries[item] = entry
	put(root, entry)
end

function Octree.remove(self: Octree, item: any)
	local entry = self.entries[item]
	if not entry then
		return
	end
	self.entries[item] = nil
	local entries = entry.box.entries
	local last = entries[#entries]
	entries[entry.index] = last
	last.index = entry.index
	entries[#entries] = nil
	local box: Box? = entry.box
	while box do
		box.count -= 1
		if box.count == 0 then
			box.inner, box.reach = nil, 0
		end
		box = box.outer
	end
end

local function gather(box: Box, at: Vector3, into: { any })
	for _, entry in box.entries do
		if (entry.at - at).Magnitude <= entry.reach then
			table.insert(into, entry.item)
		end
	end
	local inner = box.inner
	if not inner then
		return
	end
	for _, each in inner do
		if each.count == 0 then
			continue
		end
		-- how far `at` is from the box's nearest side (0: in it)
		local from, half = at - each.middle, each.half
		local x, y, z = math.max(math.abs(from.X) - half, 0), math.max(math.abs(from.Y) - half, 0), math.max(math.abs(from.Z) - half, 0)
		if x * x + y * y + z * z <= each.reach * each.reach then
			gather(each, at, into)
		end
	end
end

-- Adds everything that reaches `at` to `into`, in no particular order, and returns that.
function Octree.reaching(self: Octree, at: Vector3, into: { any }): { any }
	local root = self.root
	if root and root.count > 0 then
		gather(root, at, into)
	end
	return into
end

return Octree
