-- What is left of broken cover, for whoever the server moves or checks: the same cut each client makes for itself
-- (CoverController), from the same pattern (CoverBreak.sites), so a hole you can see is one you can walk through.
-- The pieces are kept in the server's Camera, which no client is sent (Modules/Spawner). The blocks themselves are
-- left as they are, since turning them off here would turn them off on every client too: whoever moves people
-- ignores the ones listed here instead. Bullets and grenades don't meet the pieces; they go by CoverBreak's holes.
local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterCollider = require(Shared.CharacterCollider)
local CoverBreak = require(Shared.CoverBreak)

local Spawner = require(script.Parent.Spawner)

local ServerCover = {
	version = 0, -- goes up whenever forBots() changes
}

local left: { [BasePart]: { BasePart } } = {} -- what is left of each block that has been cut
local cutting: { [BasePart]: number } = {} -- cuts still to come, by block
local failed: { [BasePart]: boolean } = {} -- couldn't be cut here, though clients may have managed it
local jobs: { () -> () } = {}
local working = false
local round = 0 -- a cut that was started in an earlier one is thrown away

local folder: Folder? = nil
local function pieces(): Folder
	local made = folder
	if not made or not made.Parent then
		made = Instance.new("Folder")
		made.Name = "CutCover"
		made.Parent = Spawner.folder()
		folder = made
	end
	return made :: Folder
end

-- One blast at a time, in order, as the clients do: a later one cuts what the earlier left.
local function queue(job: () -> ())
	table.insert(jobs, job)
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #jobs > 0 do
			local current = table.remove(jobs, 1) :: () -> ()
			local ok, problem = pcall(current)
			if not ok then
				warn(`ServerCover: {problem}`)
			end
		end
		working = false
	end)
end

local function cutBlock(block: BasePart, id: number, position: Vector3, radius: number?)
	local started = round
	local keep: { BasePart } = {}
	local spent: { BasePart } = {}
	local changed = false
	local now: { BasePart } = left[block] or { block }
	for _, piece in now do
		local sites = if CoverBreak.touches(piece, position, radius) then CoverBreak.sites(piece, position, id, radius) else nil
		if not sites then
			table.insert(keep, piece)
			continue
		end
		local ok, results = pcall(function()
			return GeometryService:FragmentAsync(piece, sites :: any, {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			})
		end)
		if not ok or #results == 0 then
			if not ok then
				warn(`ServerCover: couldn't cut {block.Name}: {results}`)
				if started == round then
					failed[block] = true
				end
			end
			table.insert(keep, piece)
			continue
		end
		changed = true
		table.insert(spent, piece)
		-- a first site that is a list holds everything outside the blast; the rest went flying
		local hasRest = typeof(sites[1]) == "table"
		for _, result in results do
			local part = result.Instance :: BasePart
			local volume = part.Size.X * part.Size.Y * part.Size.Z
			if hasRest and result.Index == 1 and volume > CoverBreak.SmallestRest then
				part.Name = block.Name
				part.Anchored = true
				part.CanCollide = true
				part.CanTouch = false
				part.CollisionGroup = CharacterCollider.CutCoverGroup
				table.insert(keep, part)
			else
				part:Destroy()
			end
		end
	end
	if started ~= round then -- the cover was put back meanwhile
		for _, piece in keep do
			if piece ~= block then
				piece:Destroy()
			end
		end
		return
	end
	if changed then
		for _, piece in keep do
			piece.Parent = pieces()
		end
		for _, piece in spent do
			if piece ~= block then
				piece:Destroy()
			end
		end
		left[block] = keep
		ServerCover.version += 1
	end
end

-- A blast went through these blocks: the same `id`, position and radius that clients are told.
function ServerCover.blast(blocks: { BasePart }, id: number, position: Vector3, radius: number?)
	local started = round
	for _, block in blocks do
		cutting[block] = (cutting[block] or 0) + 1
	end
	queue(function()
		if started ~= round then
			return
		end
		-- all at once, so several take no longer than the slowest of them
		local waiting = #blocks
		for _, block in blocks do
			task.spawn(function()
				local ok, problem = pcall(cutBlock, block, id, position, radius)
				if not ok then
					warn(`ServerCover: {problem}`)
				end
				if started == round then
					local more = (cutting[block] or 1) - 1
					cutting[block] = if more > 0 then more else nil
				end
				waiting -= 1
			end)
		end
		while waiting > 0 do
			task.wait()
		end
	end)
end

-- Every block is whole again.
function ServerCover.reset()
	round += 1
	table.clear(left)
	table.clear(cutting)
	table.clear(failed)
	pieces():ClearAllChildren()
	ServerCover.version += 1
end

-- What a bot goes through: the blocks whose pieces stand in for them. (Until a cut is done, the block is whole.)
function ServerCover.forBots(): { Instance }
	local list: { Instance } = {}
	for block in left do
		table.insert(list, block)
	end
	return list
end

-- What a player may go through. Their own client may have made the hole before we have, so a block being cut, and
-- what was left of it, is no wall until that is done.
function ServerCover.forPlayers(): { Instance }
	local list = ServerCover.forBots()
	for _, blocks in { cutting, failed } :: { { [BasePart]: any } } do
		for block in blocks do
			table.insert(list, block)
			local rest: { BasePart } = left[block] or {}
			for _, piece in rest do
				table.insert(list, piece)
			end
		end
	end
	return list
end

-- The folder the pieces are in, beside the bodies in Spawner.folder().
function ServerCover.folder(): Folder
	return pieces()
end

return ServerCover
