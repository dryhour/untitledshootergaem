-- The steel around reinforced cover (Graverobber): ribbed plates over its sides and top, angle irons up its corners and along
-- its top, and a cap on each top corner, from Assets.Models.Gadgets. Each kind stands out a different amount, so no two
-- faces are ever in the same place. ReinforceController has it put up: the first plate is shoved against the cover, the rest
-- fold out of it on their hinges, and the irons and caps slam on over them.
-- It is only for looks: the cover itself is what is shot at and stood on.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local ReinforcePose = require(Shared:WaitForChild("ReinforcePose"))

-- How big each is made, and where its middle is from the spot it is placed by. That spot is on the cover: the middle of a
-- plate's back, the line of an iron's corner, a cap's corner. The cover is behind (+Z), and for irons and caps to the left
-- (-X) too, and for caps below.
local PLATE = { size = Vector3.new(3.11, 2.97, 0.193), middle = Vector3.new(-0.003, 0, -0.097), pitch = 2.968 }
local ANGLE = { size = Vector3.new(0.713, 3, 0.713), middle = Vector3.new(-0.083, 0, 0.083), pitch = 3 }
local CAP = { size = Vector3.new(0.954, 0.964, 0.954), middle = Vector3.new(-0.143, -0.138, 0.143) }
local CAP_REACH = 0.62 -- studs it covers of each edge
local TILE, MOST = 3.2, 64 -- studs a plate is made to cover, about, and how many there are at most (then they are bigger)
local PUSHES = { 0, 0.014, 0.028, 0.042 } -- how much further out all of it is, by where the cover is: for two side by side
local FOLDED = math.rad(168)

-- when, in seconds since the key went down (the hands' times are ReinforcePose's)
local LANDS = 0.22 -- the first plate
local FOLD, FOLD_LASTS, FOLD_FOR = 0.2, 0.42, 0.24 -- the others begin, the last of them after, how long each takes
local IRON, IRON_LASTS, IRON_FOR = 0.76, 0.12, 0.12
local CAPS, CAPS_FOR = 1, 0.12
local DONE = ReinforcePose.Done
local BACK = 3.5 -- how many times as fast it comes off again when they let go

local FALLING, SOLID = 1.9, 12 -- seconds the pieces lie about when it breaks, and how many of them bounce

local ReinforceFx = {}

type Piece = {
	part: BasePart,
	at: CFrame, -- in the world, in place
	middle: Vector3,
	start: number,
	lasts: number,
	edge: Vector3?, -- a plate's hinge, from `at`
	axis: Vector3?,
	from: CFrame?, -- the first plate's: where it is shoved from
	drop: Vector3?, -- an iron or cap's: how far off it starts
	shown: boolean,
}
export type Look = {
	block: BasePart,
	folder: Folder,
	pieces: { Piece },
	first: BasePart,
	spots: { Vector3 }, -- the bolts being driven, from `first`
	sparks: ParticleEmitter?,
	time: number,
	posed: number,
	heard: number,
}

-- The cover's middle with its height along Y, and its size that way round.
local function upright(block: BasePart): (CFrame, Vector3)
	local up, most = Vector3.yAxis, 0
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local y = block.CFrame:VectorToWorldSpace(axis).Y
		if math.abs(y) > most then
			up, most = axis * math.sign(y), math.abs(y)
		end
	end
	local across = if math.abs(up.X) > 0.5 then Vector3.zAxis else Vector3.xAxis
	local turn = CFrame.fromMatrix(Vector3.zero, across, up)
	local size = turn:VectorToObjectSpace(block.Size):Abs()
	return block.CFrame * turn, size
end

type Tile = { at: CFrame, w: number, h: number, depth: number?, dir: Vector2? }

-- Every plate, from the middle of the cover.
local function tilesOf(size: Vector3, push: number): { Tile }
	local tile = TILE
	local x, y, z
	repeat
		x, y, z = math.max(math.round(size.X / tile), 1), math.max(math.round(size.Y / tile), 1), math.max(math.round(size.Z / tile), 1)
		tile *= 1.12
	until 2 * y * (x + z) + x * z <= MOST or tile > 12
	local tiles: { Tile } = {}
	local function face(at: CFrame, wide: number, high: number, columns: number, rows: number)
		local w, h = wide / columns, high / rows
		for column = 1, columns do
			for row = 1, rows do
				table.insert(tiles, { at = at * CFrame.new((column - 0.5) * w - wide / 2, (row - 0.5) * h - high / 2, -push), w = w, h = h })
			end
		end
	end
	for side = 0, 3 do
		local odd = side % 2 == 1
		local out, wide = if odd then size.X else size.Z, if odd then size.Z else size.X
		face(CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(0, 0, -out / 2), wide, size.Y, if odd then z else x, y)
	end
	face(CFrame.new(0, size.Y / 2, 0) * CFrame.Angles(math.pi / 2, 0, 0), size.X, size.Z, x, z)
	return tiles
end

local SIDES = { Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, 1), Vector2.new(0, -1) }

-- Which plate each one folds out of (`dir`: toward it), from the one nearest `near`, and how many that is from it. Returns
-- that one and the most.
local function chain(tiles: { Tile }, near: Vector3, push: number): (Tile, number)
	local first, least = tiles[1], math.huge
	local edges: { [string]: { Tile } } = {}
	local function key(tile: Tile, side: Vector2): string
		local at = tile.at * Vector3.new(side.X * tile.w / 2, side.Y * tile.h / 2, push)
		return `{math.round(at.X * 8)} {math.round(at.Y * 8)} {math.round(at.Z * 8)}`
	end
	for _, tile in tiles do
		local far = (tile.at.Position - near).Magnitude
		if far < least then
			first, least = tile, far
		end
		for _, side in SIDES do
			local at = key(tile, side)
			edges[at] = edges[at] or {}
			table.insert(edges[at], tile)
		end
	end
	first.depth = 0
	local line, index, most = { first }, 1, 0
	while line[index] do
		local tile = line[index]
		index += 1
		for _, side in SIDES do
			for _, other in edges[key(tile, side)] do
				if other.depth then
					continue
				end
				other.depth = (tile.depth :: number) + 1
				most = math.max(most, other.depth :: number)
				for _, back in SIDES do
					if key(other, back) == key(tile, side) then
						other.dir = back
					end
				end
				table.insert(line, other)
			end
		end
	end
	return first, most
end

local function template(name: string): MeshPart?
	local part = GadgetLooks.model(name)
	if part then
		part.Anchored = true
		part.CastShadow = false
		part.AudioCanCollide = false
	end
	return part
end

local function pose(look: Look, time: number)
	local parts: { BasePart }, places: { CFrame } = {}, {}
	for _, piece in look.pieces do
		local x = (time - piece.start) / piece.lasts
		local shown = x > 0
		if shown ~= piece.shown then
			piece.shown = shown
			piece.part.Transparency = if shown then 0 else 1
		end
		local before = (look.posed - piece.start) / piece.lasts
		if not shown or (x >= 1 and before >= 1) then
			continue -- (where it is already)
		end
		x = math.min(x, 1)
		local at = piece.at
		if piece.from then
			at = piece.from:Lerp(at, x * x)
		elseif piece.edge and piece.axis then
			local edge = CFrame.new(piece.edge)
			at *= edge * CFrame.fromAxisAngle(piece.axis, FOLDED * (1 - x ^ 1.7)) * edge:Inverse()
		elseif piece.drop then
			at += piece.drop * (1 - x * x)
		end
		table.insert(parts, piece.part)
		table.insert(places, at * CFrame.new(piece.middle))
	end
	look.posed = time
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Steel for `block`, not there yet (see `step`). `near`: the spot on it that the first plate goes to; `hands`: where that comes
-- from. Without them it is just there.
function ReinforceFx.new(block: BasePart, near: Vector3?, hands: Vector3?): Look?
	local plate, angle, cap = template("ReinforcePlate"), template("ReinforceAngle"), template("ReinforceCap")
	if not plate or not angle or not cap then
		return nil
	end
	local frame, size = upright(block)
	local spot = block.Position
	local push = PUSHES[(math.round(spot.X * 1.7) + math.round(spot.Y * 2.3) + math.round(spot.Z * 3.1)) % #PUSHES + 1]
	local start = frame:PointToObjectSpace(near or spot)
	local tiles = tilesOf(size, push)
	local first, most = chain(tiles, start, push)
	local far = size.Magnitude

	local folder = Instance.new("Folder")
	folder.Name = "Reinforcement"
	local pieces: { Piece } = {}
	local function add(source: BasePart, made: Vector3, at: CFrame, middle: Vector3, from: number, lasts: number): Piece
		local part = source:Clone()
		part.Size = made
		part.Transparency = 1
		part.CFrame = frame * at * CFrame.new(middle)
		part.Parent = folder
		local piece: Piece = { part = part, at = frame * at, middle = middle, start = from, lasts = lasts, shown = false }
		table.insert(pieces, piece)
		return piece
	end

	local lead: Piece? = nil
	for _, tile in tiles do
		local scale = Vector3.new(tile.w / PLATE.pitch, tile.h / PLATE.pitch, 1)
		local piece = add(plate, PLATE.size * scale, tile.at, PLATE.middle * scale, 0, 1)
		local dir = tile.dir
		if dir then
			piece.start, piece.lasts = FOLD + ((tile.depth :: number) - 1) / math.max(most - 1, 1) * FOLD_LASTS * math.min(most / 3, 1), FOLD_FOR
			piece.edge = Vector3.new(dir.X * tile.w / 2, dir.Y * tile.h / 2, -0.1)
			piece.axis = Vector3.new(dir.Y, -dir.X, 0) -- (so that it swings out, away from the cover)
		else
			lead = piece
			piece.start, piece.lasts = 0.03, LANDS - 0.03
			local out = hands or piece.at * Vector3.new(0, 0, -3)
			piece.from = piece.at.Rotation * CFrame.Angles(math.rad(-22), 0, math.rad(9)) + out
		end
	end

	-- the irons: along the edge, from its middle; `p` and `q` into the cover
	local function iron(middle: Vector3, along: Vector3, p: Vector3, q: Vector3, length: number)
		if length < 0.35 then
			return
		end
		local count = math.max(math.round(length / ANGLE.pitch), 1)
		local long = length / count
		local out = -(p + q) * push
		local turn = CFrame.fromMatrix(Vector3.zero, -p, p:Cross(q), q)
		for i = 1, count do
			local at = turn + middle + out + along * ((i - 0.5) * long - length / 2)
			local late = (at.Position - start).Magnitude / far
			local piece = add(angle, Vector3.new(ANGLE.size.X, long, ANGLE.size.Z), at, ANGLE.middle, IRON + late * IRON_LASTS, IRON_FOR)
			piece.drop = frame:VectorToWorldSpace(-(p + q).Unit * 1.1)
		end
	end
	local half = size / 2
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local corner = Vector3.new(x * half.X, half.Y, z * half.Z)
			-- in this order, up is p:Cross(q)
			local p, q = Vector3.new(-x, 0, 0), Vector3.new(0, 0, -z)
			if p:Cross(q).Y < 0 then
				p, q = q, p
			end
			iron(corner * Vector3.new(1, 0, 1) - Vector3.yAxis * CAP_REACH / 2, Vector3.yAxis, p, q, size.Y - CAP_REACH)
			local at = CFrame.fromMatrix(corner - (p + q - Vector3.yAxis) * push, -p, Vector3.yAxis, q)
			add(cap, CAP.size, at, CAP.middle, CAPS, CAPS_FOR).drop = frame:VectorToWorldSpace((Vector3.yAxis - p - q).Unit * 1.3)
		end
	end
	for side = -1, 1, 2 do
		iron(Vector3.new(0, half.Y, side * half.Z), Vector3.xAxis, Vector3.new(0, 0, -side), -Vector3.yAxis, size.X - CAP_REACH * 2)
		iron(Vector3.new(side * half.X, half.Y, 0), Vector3.zAxis, Vector3.new(-side, 0, 0), -Vector3.yAxis, size.Z - CAP_REACH * 2)
	end

	local w, h = first.w * 0.44, first.h * 0.44
	local look: Look = {
		block = block,
		folder = folder,
		pieces = pieces,
		first = (lead :: Piece).part,
		spots = { Vector3.new(w, h, -0.12), Vector3.new(-w, h, -0.12), Vector3.new(w, -h, -0.12) },
		time = 0,
		posed = 0,
		heard = 0,
	}
	if not near then
		look.time, look.heard = DONE + 1, math.huge
		pose(look, look.time)
	end
	folder.Parent = workspace
	return look
end

-- The bolt being driven at `time`, in the world.
function ReinforceFx.bolt(look: Look, time: number): Vector3
	local index = 1
	for i, drill in ReinforcePose.Drills do
		index = if time > drill[2] + 0.02 then math.min(i + 1, #ReinforcePose.Drills) else index
	end
	return look.first.CFrame * look.spots[index]
end

local function sparksOf(look: Look): ParticleEmitter
	local made = look.sparks
	if made then
		return made
	end
	local spot = Instance.new("Attachment")
	spot.Name = "Bolt"
	spot.Parent = look.first
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 226, 170), Color3.fromRGB(255, 130, 40))
	sparks.LightEmission = 1
	sparks.Brightness = 4
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.09), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.12, 0.3)
	sparks.Speed = NumberRange.new(6, 15)
	sparks.Drag = 3
	sparks.Acceleration = Vector3.new(0, -45, 0)
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = NumberSequence.new(1.6)
	sparks.Enabled = false
	sparks.Parent = spot
	look.sparks = sparks
	return sparks
end

-- when, what, how loud
local HEARD: { { any } } = { { LANDS, "ReinforcePlate", 1 }, { 0.44, "ReinforcePlate", 0.55 }, { 0.62, "ReinforcePlate", 0.55 }, { 0.86, "ReinforceIron", 1 }, { DONE - 0.04, "ReinforceDone", 1 } }

-- Goes on to where it is `dt` later: put up, or with `off` coming off again. Returns false once it is gone.
function ReinforceFx.step(look: Look, dt: number, off: boolean?): boolean
	if off then
		look.time = math.min(look.time, DONE) - dt * BACK
		look.heard = math.min(look.heard, math.max(look.time, 0))
		if look.time <= 0 then
			ReinforceFx.remove(look)
			return false
		end
		pose(look, look.time)
		return true
	end
	if look.posed > DONE then
		return true -- all of it is where it stays
	end
	look.time += dt
	pose(look, look.time)
	local from, at = look.heard, look.time
	if at > from then
		look.heard = at
		for _, sound in HEARD do
			local when = sound[1]
			if from < when and when <= at and at - when < 0.3 then
				Audio.play(sound[2], look.first.Position, { Volume = sound[3] })
			end
		end
		for i, drill in ReinforcePose.Drills do
			if from < drill[1] and drill[1] <= at and at - drill[1] < 0.15 then
				Audio.play("ReinforceDrill", look.first.Position)
			end
			if at > drill[1] and at < drill[2] then
				local sparks = sparksOf(look);
				(sparks.Parent :: Attachment).Position = look.spots[i]
				sparks:Emit(if math.random() < dt * 90 then 2 else 1)
			end
		end
	end
	return true
end

function ReinforceFx.remove(look: Look)
	look.folder:Destroy()
end

-- Shot or blown off: it all comes away from the cover and falls.
function ReinforceFx.shatter(look: Look)
	Audio.play("ReinforceOff", look.block.Position)
	local solid = 0
	for index, piece in look.pieces do
		local part = piece.part
		if not piece.shown then
			part:Destroy()
			continue
		end
		if part.Size.X > 1.5 and solid < SOLID and index % 2 == 0 then
			solid += 1
			part.CollisionGroup = "Debris" -- not with people or bullets
			part.CanCollide = true
		end
		part.Anchored = false
		local out = -piece.at.ZVector
		part.AssemblyLinearVelocity = out * math.random(9, 22) + Vector3.new(math.random(-6, 6), math.random(2, 14), math.random(-6, 6))
		part.AssemblyAngularVelocity = Vector3.new(math.random(-9, 9), math.random(-9, 9), math.random(-9, 9))
	end
	Debris:AddItem(look.folder, FALLING)
end

return ReinforceFx
