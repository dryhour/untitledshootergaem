-- Breaks cover on this client alone: cuts our own copies of the blocks a grenade hits, hides the real
-- ones, and throws the chunks. Nothing is sent but where each blast was, and CoverBreak makes the same
-- cut of it for everyone. GrenadeController passes on what GrenadeService says.
-- Cuts take a moment, so a blast is prepared just ahead of time, and blasts are done one by one.
local Debris = game:GetService("Debris")
local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("GrenadeConfig"))
local CoverBreak = require(Shared:WaitForChild("CoverBreak"))
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local byInstance = require(Shared:WaitForChild("Utils"):WaitForChild("byInstance"))

local CLEAR_TIME = 0.2 -- a chunk passes through things for this long as it leaves

type Cut = { piece: BasePart, block: BasePart, sites: { any }, results: { any } }
type Blast = { id: number, position: Vector3, silent: boolean?, radius: number?, spared: { Vector3 }? } -- spared: where the reinforced blocks are that it doesn't break
type Loose = { piece: BasePart, out: Vector3, volume: number }

local rng = Random.new()
local map = CurrentMap.wait()
local cover = map:WaitForChild("Cover")
local standing = Instance.new("Folder") -- what our cuts left standing, inside Cover so it counts as cover
standing.Name = "Standing"

-- These go by the server's own block.
local left: { [Instance]: { BasePart } } = {} -- what is left of it, once broken
local originals: { [Instance]: BasePart } = byInstance() -- a copy from before it was hidden
local applied: { [Instance]: { [number]: boolean } } = byInstance() -- blasts done to it

local blockOf: { [Instance]: BasePart } = byInstance() -- for a standing piece
local blasts: { Blast } = {} -- every one so far, for blocks that stream in later
local prepared: { [number]: { position: Vector3, cuts: { Cut }, done: boolean } } = {}
local jobs: { () -> () } = {}
local working = false
local ready = false -- whether we have heard of the blasts from before we joined
local shrinking: { { piece: BasePart, size: Vector3, cframe: CFrame, middle: Vector3, age: number } } = {}
local listeners: { (BasePart?, { BasePart }?) -> () } = {}

local CoverController = {}

-- Runs `job` after the ones before it.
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
				warn(`Breaking cover failed: {problem}`)
			end
		end
		working = false
	end)
end

---------------------------------------------------------------------
-- Cutting
---------------------------------------------------------------------
local function piecesNear(position: Vector3, radius: number?): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { cover }
	return workspace:GetPartBoundsInRadius(position, radius or Config.BreakRadius, params) -- hidden blocks don't show up
end

-- Whether a block was reinforced when this went off (GrenadeService), so that it is still whole.
local function isSpared(block: BasePart, blast: Blast): boolean
	for _, position in blast.spared or {} do
		if (block.Position - position).Magnitude < 0.05 then
			return true
		end
	end
	return false
end

-- Cuts a piece without changing it yet.
local function cut(piece: BasePart, blast: Blast): Cut?
	local block = blockOf[piece] or piece
	local source = piece
	if piece == block then
		-- only parts made on this client can be cut
		source = originals[block]
		if not source then
			source = block:Clone()
			originals[block] = source
		end
	end
	local sites = CoverBreak.sites(source, blast.position, blast.id, blast.radius)
	if not sites then
		return nil
	end
	local ok, results = pcall(function()
		return GeometryService:FragmentAsync(source, sites, {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition, -- so you can shoot through the hole
		})
	end)
	if not ok then
		warn(`Couldn't break {block.Name}: {results}`)
		return nil
	end
	return if #results > 0 then { piece = piece, block = block, sites = sites, results = results } else nil
end

-- Cuts them all at once, so several take no longer than the slowest of them.
local function cutAll(pieces: { BasePart }, blast: Blast): { Cut }
	local cuts = {}
	local waiting = #pieces
	for _, piece in pieces do
		task.spawn(function()
			local ok, made = pcall(cut, piece, blast)
			if ok and made then
				table.insert(cuts, made)
			end
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
	return cuts
end

local function discard(cuts: { Cut })
	for _, made in cuts do
		for _, result in made.results do
			result.Instance:Destroy()
		end
	end
end

-- Whether cuts made ahead of time are still of what is there now.
local function fits(cuts: { Cut }, pieces: { BasePart }): boolean
	for _, made in cuts do
		if not table.find(pieces, made.piece) then
			return false
		end
	end
	return true
end

-- How hidden blocks were, to put them back.
local shown: { [BasePart]: { Transparency: number, CanCollide: boolean, CanQuery: boolean, CanTouch: boolean, decals: { [Decal]: number } } } = byInstance()

local function hide(block: BasePart)
	if not shown[block] then
		local decals = {}
		for _, item in block:GetDescendants() do
			if item:IsA("Decal") then
				decals[item] = item.Transparency
			end
		end
		shown[block] = { Transparency = block.Transparency, CanCollide = block.CanCollide, CanQuery = block.CanQuery, CanTouch = block.CanTouch, decals = decals }
	end
	block.Transparency = 1
	block.CanCollide = false
	block.AudioCanCollide = false
	block.CanQuery = false
	block.CanTouch = false
	for _, item in block:GetDescendants() do
		if item:IsA("Decal") then
			item.Transparency = 1
		end
	end
end

-- Which way the side of a piece that the blast is on faces: the way its chunks get launched.
local function outward(piece: BasePart, position: Vector3): Vector3
	local half = piece.Size / 2
	local at = piece.CFrame:PointToObjectSpace(position)
	local nearest = piece.CFrame:PointToWorldSpace(at:Max(-half):Min(half))
	local out = position - nearest
	if out.Magnitude < 0.1 then -- the grenade is inside its box
		out = position - piece.Position
	end
	return if out.Magnitude > 1e-3 then out.Unit else Vector3.yAxis
end

-- Swaps a piece for its cut: what is outside the blast stays standing, and can be broken again; the
-- rest is added to `loose`.
local function swap(made: Cut, blast: Blast, loose: { Loose })
	local block = made.block
	if not made.piece:IsDescendantOf(cover) or not block:IsDescendantOf(cover) then
		discard({ made }) -- streamed out meanwhile
		return
	end
	local out = outward(made.piece, blast.position)
	local rest = left[block]
	if not rest then
		rest = {}
		left[block] = rest
	end
	if made.piece == block then
		hide(block)
	else
		local i = table.find(rest, made.piece)
		if i then
			table.remove(rest, i)
		end
		made.piece:Destroy()
	end
	-- a first site that is a list holds everything outside the blast
	local hasRest = typeof(made.sites[1]) == "table"
	for _, result in made.results do
		local piece = result.Instance
		local volume = piece.Size.X * piece.Size.Y * piece.Size.Z
		if hasRest and result.Index == 1 and volume > CoverBreak.SmallestRest then
			piece.Name = block.Name
			piece.Anchored = true
			piece:SetAttribute(CoverBreak.Piece, true)
			blockOf[piece] = block
			table.insert(rest, piece)
			piece.Parent = standing
		else
			table.insert(loose, { piece = piece, out = out, volume = volume })
		end
	end
end

local function markApplied(pieces: { BasePart }, blast: Blast)
	for _, piece in pieces do
		local block = blockOf[piece] or piece
		local done = applied[block]
		if not done then
			done = {}
			applied[block] = done
		end
		done[blast.id] = true
	end
end

---------------------------------------------------------------------
-- Chunks
---------------------------------------------------------------------
-- Launches a chunk out of the hole, tumbling.
local function fling(piece: BasePart, position: Vector3, out: Vector3)
	piece.Anchored = false
	piece.CollisionGroup = "Debris" -- not with people or bullets
	piece.CanCollide = false -- until it is clear of the hole, or it wedges in what is left of the block
	piece.CanQuery = false
	piece.CanTouch = false -- follow() turns it back on for every chunk, to settle it when it lands
	-- stone: heavy, grippy and hardly bouncy, so it thuds and skids rather than skipping like a ball
	piece.CustomPhysicalProperties = PhysicalProperties.new(2.4, 0.8, 0.12, 1, 1)
	piece.CastShadow = false
	piece.Parent = workspace

	local spread = piece.AssemblyCenterOfMass - position
	spread -= out * spread:Dot(out) -- only sideways from the way out
	spread = if spread.Magnitude > 1e-3 then spread.Unit else Vector3.zero
	local direction = (out + spread * 0.7 + Vector3.yAxis * 0.8 + rng:NextUnitVector() * 0.25).Unit
	-- small chunks are thrown further and spin faster; big slabs lumber out and barely turn
	local size = piece.Size
	local bulk = math.clamp((size.X * size.Y * size.Z) ^ (1 / 3) / Config.PieceSize, 0.15, 1.5)
	local lightness = 1.35 - math.min(bulk, 1) * 0.6 -- 1.35 for the tiniest, 0.75 for the biggest
	piece.AssemblyLinearVelocity = direction * Config.PieceSpeed * rng:NextNumber(0.6, 1.1) * lightness
	piece.AssemblyAngularVelocity = rng:NextUnitVector() * rng:NextNumber(3, 14) * (1.6 - math.min(bulk, 1) * 1.1)

	task.delay(CLEAR_TIME, function()
		piece.CanCollide = true
	end)
	Debris:AddItem(piece, Config.PieceLifetime)
end

-- Whether a part is the ground, for the sound of a chunk landing.
local function isGround(part: BasePart): boolean
	for _, name in { "Floor", "Ramps" } do
		local folder = map:FindFirstChild(name)
		if folder and part:IsDescendantOf(folder) then
			return true
		end
	end
	return false
end

-- Plays the sound of chunks landing (only the first few, so it isn't a wall of noise), and has them
-- shrink away when their time is nearly up.
local function follow(pieces: { BasePart }, silent: boolean?)
	local launched = os.clock()
	for i, piece in pieces do
		piece.CanTouch = true
		local sounds = not silent and i <= Config.HitSounds -- the biggest come first
		local landing: RBXScriptConnection
		landing = piece.Touched:Connect(function(other)
			if os.clock() - launched < CLEAR_TIME or not isGround(other) then
				return
			end
			landing:Disconnect()
			-- the first hit takes the energy out of it: it skids and rolls to a stop instead of sliding on
			local velocity = piece.AssemblyLinearVelocity
			piece.AssemblyLinearVelocity = Vector3.new(velocity.X * 0.55, velocity.Y, velocity.Z * 0.55)
			piece.AssemblyAngularVelocity *= 0.45
			if sounds then
				Audio.play("CoverHit", piece.AssemblyCenterOfMass)
			end
		end)
	end

	task.delay(Config.PieceLifetime - Config.ShrinkTime, function()
		for _, piece in pieces do
			if piece.Parent then
				-- resizing a chunk drags it toward its origin (the old block's middle), so where its
				-- own middle sits is remembered and held still
				local middle = piece.CFrame:PointToObjectSpace(piece.AssemblyCenterOfMass)
				piece.Anchored = true
				piece.CanCollide = false
				table.insert(shrinking, { piece = piece, size = piece.Size, cframe = piece.CFrame, middle = middle, age = 0 })
			end
		end
	end)
end

-- Throws the biggest chunks, up to MaxPieces, and drops the rest; all of them if not `show`.
local function scatter(loose: { Loose }, position: Vector3, show: boolean, silent: boolean?)
	table.sort(loose, function(a, b)
		return a.volume > b.volume
	end)
	local pieces = {}
	for i, chunk in loose do
		if show and i <= Config.MaxPieces then
			fling(chunk.piece, position, chunk.out)
			table.insert(pieces, chunk.piece)
		else
			chunk.piece:Destroy()
		end
	end
	if #pieces > 0 then
		follow(pieces, silent)
	end
end

local function shrinkChunks(dt: number)
	for i = #shrinking, 1, -1 do
		local chunk = shrinking[i]
		chunk.age += dt
		local progress = chunk.age / Config.ShrinkTime
		if progress >= 1 or not chunk.piece.Parent then
			chunk.piece.LocalTransparencyModifier = 1
			table.remove(shrinking, i)
			continue
		end
		local scale = math.max(1 - progress * progress, 0.05) -- slowly at first, then gone
		chunk.piece.Size = chunk.size * scale
		chunk.piece.CFrame = chunk.cframe + chunk.cframe:VectorToWorldSpace(chunk.middle * (1 - scale))
	end
end

-- Tells the listeners what is left of each block these cuts broke, or with no cuts that every block is whole.
local function report(cuts: { Cut }?)
	local blocks = {}
	for _, made in cuts or {} do
		if shown[made.block] then -- cut, not given up on
			blocks[made.block] = true
		end
	end
	for _, listener in listeners do
		if not cuts then
			task.spawn(listener, nil, nil)
		end
		for block in blocks do
			task.spawn(listener, block, table.clone(left[block] or {}))
		end
	end
end

---------------------------------------------------------------------
-- Blasts
---------------------------------------------------------------------
local function doBlast(blast: Blast, show: boolean)
	table.insert(blasts, blast)
	local ahead = prepared[blast.id]
	prepared[blast.id] = nil
	while ahead and not ahead.done do
		task.wait()
	end
	local pieces = piecesNear(blast.position, blast.radius)
	for i = #pieces, 1, -1 do
		if isSpared(blockOf[pieces[i]] or pieces[i], blast) then
			table.remove(pieces, i)
		end
	end
	local cuts
	if ahead and #ahead.cuts > 0 and ahead.position == blast.position and fits(ahead.cuts, pieces) then
		cuts = ahead.cuts
	else
		if ahead then
			discard(ahead.cuts)
		end
		cuts = cutAll(pieces, blast)
	end
	markApplied(pieces, blast)
	if #cuts == 0 then
		return
	end
	local loose = {}
	for _, made in cuts do
		swap(made, blast, loose)
	end
	report(cuts)
	if show and not blast.silent then
		task.delay(Config.BreakLead, Audio.play, "CoverBreak", blast.position)
	end
	local near = (workspace.CurrentCamera.CFrame.Position - blast.position).Magnitude < Config.PieceDistance
	scatter(loose, blast.position, show and near, blast.silent)
end

-- A grenade is about to go off at `position`, as far as anyone can tell yet.
-- While a kill cam plays the cover stays as it was. What broke meanwhile is gone once it is over, with nothing flying.
local held: { Blast }? = nil
function CoverController.hold(_self, on: boolean)
	local waiting = held
	held = if on then waiting or {} else nil
	if not on then
		for _, blast in waiting or {} do
			queue(function()
				doBlast(blast, false)
			end)
		end
	end
end

function CoverController.prepare(_self, id: number, position: Vector3)
	if not ready then
		return
	end
	local before = prepared[id]
	local ahead = { position = position, cuts = {} :: { Cut }, done = false }
	prepared[id] = ahead
	ahead.cuts = cutAll(piecesNear(position), { id = id, position = position })
	ahead.done = true
	if before and before.done then -- expected somewhere else until now
		discard(before.cuts)
	end
	task.delay(5, function()
		if prepared[id] == ahead then -- it went off somewhere else, away from cover
			prepared[id] = nil
			discard(ahead.cuts)
		end
	end)
end

-- The cover near `position` has been blown out.
function CoverController.blast(_self, id: number, position: Vector3, silent: boolean?, radius: number?, spared: { Vector3 }?)
	if held and ready then
		table.insert(held, { id = id, position = position, silent = silent, radius = radius, spared = spared })
		return
	end
	if ready then -- or it is in the list that is on its way
		queue(function()
			doBlast({ id = id, position = position, silent = silent, radius = radius, spared = spared }, true)
		end)
	end
end

-- Every blast from before we joined, in order.
function CoverController.catchUp(_self, earlier: { Blast })
	if ready then
		return
	end
	ready = true
	for _, blast in earlier do
		queue(function()
			doBlast(blast, false)
		end)
	end
end

-- A block has streamed in, perhaps not for the first time: do to it what happened while it was away.
local function streamedIn(block: Instance)
	if not block:IsA("BasePart") or block:IsDescendantOf(standing) then
		return
	end
	queue(function()
		for _, blast in table.clone(blasts) do
			local done = applied[block]
			if (done and done[blast.id]) or not CoverBreak.touches(block, blast.position, blast.radius) or isSpared(block, blast) then
				continue
			end
			if not block:IsDescendantOf(cover) then
				return
			end
			local pieces = {}
			for _, piece in (left[block] or { block }) :: { BasePart } do
				if CoverBreak.touches(piece, blast.position, blast.radius) then
					table.insert(pieces, piece)
				end
			end
			local cuts = cutAll(pieces, blast)
			markApplied({ block }, blast)
			local loose = {}
			for _, made in cuts do
				swap(made, blast, loose)
			end
			report(cuts)
			scatter(loose, blast.position, false)
		end
	end)
end

local function streamedOut(block: Instance)
	if blockOf[block] then
		return -- one of our own pieces
	end
	applied[block] = nil
	local pieces = left[block]
	if pieces then
		left[block] = nil
		for _, piece in pieces do
			piece:Destroy()
		end
	end
end

-- A new round: every block is whole again.
function CoverController.reset(_self)
	if held then
		table.clear(held)
	end
	queue(function()
		for block, was in shown do
			block.Transparency, block.CanCollide = was.Transparency, was.CanCollide
			block.AudioCanCollide = was.CanCollide
			block.CanQuery, block.CanTouch = was.CanQuery, was.CanTouch
			for decal, transparency in was.decals do
				decal.Transparency = transparency
			end
		end
		table.clear(shown)
		for _, ahead in prepared do
			discard(ahead.cuts)
		end
		table.clear(prepared)
		table.clear(left)
		table.clear(applied)
		table.clear(blasts)
		standing:ClearAllChildren()
		CoverBreak.reset()
		report(nil)
	end)
end

-- Calls `listener(block, left)` when a block of cover has been broken, with what is left standing of it
-- (perhaps nothing), and `listener(nil)` when every block is whole again. For the Minimap.
function CoverController.onChanged(_self, listener: (BasePart?, { BasePart }?) -> ())
	table.insert(listeners, listener)
end

-- The parts you can see of one of the server's blocks: itself while whole, or what our cuts left standing of it
-- (the block itself is hidden from then on).
function CoverController.visibleParts(_self, block: BasePart): { BasePart }
	return if shown[block] then left[block] or {} else { block }
end

function CoverController.init(_self)
	standing.Parent = cover
	cover.DescendantAdded:Connect(streamedIn)
	cover.DescendantRemoving:Connect(streamedOut)
	RunService.PreRender:Connect(shrinkChunks)
end

return CoverController
