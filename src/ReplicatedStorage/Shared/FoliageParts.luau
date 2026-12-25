-- Client: takes the foliage of a map apart into its plants, so that each can move by itself (WindController). In a map all the
-- leaves of a piece of ground are one mesh; the plants in it are found here by the gaps between them. Where meshes can't be
-- edited (the game has no leave for that, "Allow Mesh / Image APIs", or the mesh isn't its own) they stay as they are.
local AssetService = game:GetService("AssetService")

local FoliageParts = {}

export type Slice = { low: Vector3, high: Vector3 } -- a layer of a plant, from the middle of its part
export type Plant = {
	part: MeshPart, -- to be cloned
	at: Vector3, -- its middle, from the middle of the mesh it was in
	size: Vector3,
	heart: Vector3, -- where most of its leaves are, from its middle: for a palm's crown, about the top of the trunk
	slices: { [number]: Slice }, -- by layer from the bottom up, of SLICE studs each; one without leaves is left out
}

local GAP = 1.5 -- studs: leaves further apart than about this are of different plants
local LOW = 6 -- studs: of plants less high than this, those that grow close together are told apart by their roots
local ROOT_GAP = 0.8 -- studs: roots further apart than about this are of different plants
local SMALLEST = 0.4 -- studs: anything less is a leftover of the modelling
local SLICE = 3
local BUDGET = 0.002 -- seconds of a frame this may take

FoliageParts.Slice = SLICE

local FAR = Vector3.one * 1e9

local made: { [string]: { Plant } | false } = {} -- by mesh and size; false: it can't be done, or is being done

local began = 0
local function breathe()
	if os.clock() - began > BUDGET then
		task.wait()
		began = os.clock()
	end
end

-- The faces of each plant.
local function sort(mesh: EditableMesh, places: { [number]: Vector3 }, rooted: (Vector3) -> boolean): { { number } }
	-- first the loose pieces (a leaf, a stem), which stay whole: corners in the same place are one
	local first: { [string]: number } = {}
	local same: { [number]: number } = {}
	local parent: { [any]: any } = {}
	local function find(item: any): any
		while parent[item] ~= item do
			parent[item] = parent[parent[item]]
			item = parent[item]
		end
		return item
	end
	local function join(a: any, b: any)
		local from, to = find(a), find(b)
		if from ~= to then
			parent[from] = to
		end
	end
	for vertex, place in places do
		local key = string.format("%.2f,%.2f,%.2f", place.X, place.Y, place.Z)
		if not first[key] then
			first[key] = vertex
			parent[vertex] = vertex
		end
		same[vertex] = first[key]
		breathe()
	end
	local faces = mesh:GetFaces()
	for _, face in faces do
		local corners = mesh:GetFaceVertices(face)
		join(same[corners[1]], same[corners[2]])
		join(same[corners[1]], same[corners[3]])
		breathe()
	end
	-- then the places close to each other, by cubes; the crown of a palm is so apart from the grass at its foot
	local cubes: { [Vector3]: { number } } = {}
	for vertex, place in places do
		local cube = place // GAP
		if not cubes[cube] then
			cubes[cube] = {}
		end
		table.insert(cubes[cube], vertex)
		breathe()
	end
	local group: { [number]: number } = {} -- of each corner
	local count: { [number]: number } = {} -- how many corners are in it
	for start, vertices in cubes do
		if group[vertices[1]] then
			continue
		end
		local id = #count + 1
		count[id] = 0
		local open = { start }
		group[vertices[1]] = id
		while #open > 0 do
			local cube = table.remove(open) :: Vector3
			for _, vertex in cubes[cube] do
				group[vertex] = id
				count[id] += 1
			end
			for x = -1, 1 do
				for y = -1, 1 do
					for z = -1, 1 do
						local beside = cube + Vector3.new(x, y, z)
						if cubes[beside] and not group[cubes[beside][1]] then
							group[cubes[beside][1]] = id
							table.insert(open, beside)
						end
					end
				end
			end
			breathe()
		end
	end
	-- a loose piece goes, whole, with the biggest group it reaches into: the tips of long leaves are on their own
	local owner: { number } = {} -- the piece of each face
	for index, face in faces do
		owner[index] = find(same[mesh:GetFaceVertices(face)[1]])
		breathe()
	end
	local home: { [number]: number } = {}
	for vertex in places do
		local root, id = find(same[vertex]), group[vertex]
		if not home[root] or count[id] > count[home[root]] then
			home[root] = id
		end
		breathe()
	end
	-- low plants that grow into each other: apart by where their leaves come out of the ground
	local bottom: { [number]: number }, top: { [number]: number } = {}, {} -- of each group
	local lowest: { [number]: number } = {} -- the lowest corner of each piece
	for vertex, place in places do
		local root = find(same[vertex])
		local id = home[root]
		bottom[id], top[id] = math.min(bottom[id] or math.huge, place.Y), math.max(top[id] or -math.huge, place.Y)
		if not lowest[root] or place.Y < places[lowest[root]].Y then
			lowest[root] = vertex
		end
		breathe()
	end
	local whole: { [number]: boolean } = {} -- a high one, and one that doesn't grow out of the ground (a crown, a net)
	for root, vertex in lowest do
		local id = home[root]
		if whole[id] == nil and places[vertex].Y == bottom[id] then
			whole[id] = top[id] - bottom[id] > LOW or not rooted(places[vertex])
		end
	end
	local roots: { [string]: string } = {}
	parent = {}
	local spot: { [number]: string } = {}
	for root, vertex in lowest do
		local id, place = home[root], places[vertex]
		local x, z = place.X // ROOT_GAP, place.Z // ROOT_GAP
		if whole[id] then
			x, z = 0, 0
		end
		local key = `{id} {x} {z}`
		spot[root] = key
		if not roots[key] then
			roots[key] = key
			parent[key] = key
			for besideX = -1, 1 do
				for besideZ = -1, 1 do
					local beside = `{id} {x + besideX} {z + besideZ}`
					if roots[beside] then
						join(key, beside)
					end
				end
			end
		end
		breathe()
	end
	local pieces: { [number]: string } = {}
	for root, key in spot do
		pieces[root] = find(key)
	end
	local plants: { [string]: { number } } = {}
	local list = {}
	for index, face in faces do
		local id = pieces[owner[index]]
		if not plants[id] then
			plants[id] = {}
			table.insert(list, plants[id])
		end
		table.insert(plants[id], face)
		breathe()
	end
	return list
end

-- A plant of its own out of those faces, or nil if there is next to nothing to it.
local function plantOf(source: MeshPart, mesh: EditableMesh, places: { [number]: Vector3 }, faces: { number }): Plant?
	local low, high = FAR, -FAR
	for _, face in faces do
		for _, corner in mesh:GetFaceVertices(face) do
			low, high = low:Min(places[corner]), high:Max(places[corner])
		end
	end
	local size, middle = high - low, (low + high) / 2
	if size.Magnitude < SMALLEST then
		return nil
	end
	local own = assert(AssetService:CreateEditableMesh(), "no memory left")
	local slices: { [number]: Slice } = {}
	local xs: { number }, ys: { number }, zs: { number } = {}, {}, {}
	local ok, problem = pcall(function()
		local vertices: { [number]: number }, normals: { [number]: number }, uvs: { [number]: number } = {}, {}, {}
		for _, face in faces do
			local corners, faceNormals, faceUVs = {}, {}, {}
			for index, corner in mesh:GetFaceVertices(face) do
				if not vertices[corner] then
					local place = places[corner] - middle
					vertices[corner] = own:AddVertex(place)
					table.insert(xs, place.X)
					table.insert(ys, place.Y)
					table.insert(zs, place.Z)
					local layer = (places[corner].Y - low.Y) // SLICE
					local slice = slices[layer] or { low = FAR, high = -FAR }
					slices[layer] = slice
					slice.low, slice.high = slice.low:Min(place), slice.high:Max(place)
				end
				corners[index] = vertices[corner]
			end
			for index, normal in mesh:GetFaceNormals(face) do
				normals[normal] = normals[normal] or own:AddNormal(mesh:GetNormal(normal) :: Vector3)
				faceNormals[index] = normals[normal]
			end
			for index, uv in mesh:GetFaceUVs(face) do
				uvs[uv] = uvs[uv] or own:AddUV(mesh:GetUV(uv) :: Vector2)
				faceUVs[index] = uvs[uv]
			end
			local new = own:AddTriangle(corners[1], corners[2], corners[3])
			if #faceNormals == 3 then
				own:SetFaceNormals(new, faceNormals)
			end
			if #faceUVs == 3 then
				own:SetFaceUVs(new, faceUVs)
			end
			breathe()
		end
	end)
	if not ok then
		own:Destroy()
		error(problem, 0)
	end
	table.sort(xs)
	table.sort(ys)
	table.sort(zs)
	local half = (#xs + 1) // 2
	local heart = Vector3.new(xs[half], ys[half], zs[half])
	-- kept as something that can't be edited any more, which takes far less memory
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(own))
	own:Destroy()
	assert(result == Enum.CreateContentResult.Success, `{result}`)
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name = source.Name
	part.Color, part.Material, part.MaterialVariant = source.Color, source.Material, source.MaterialVariant
	part.Reflectance, part.TextureID = source.Reflectance, source.TextureID
	part.DoubleSided, part.CastShadow = source.DoubleSided, source.CastShadow
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	local surface = source:FindFirstChildOfClass("SurfaceAppearance")
	if surface then
		surface:Clone().Parent = part
	end
	return { part = part, at = middle, size = size, heart = heart, slices = slices }
end

local function split(source: MeshPart, rooted: (Vector3) -> boolean): { Plant }
	local mesh = assert(AssetService:CreateEditableMeshAsync(source.MeshContent), "no memory left")
	local plants: { Plant } = {}
	local ok, problem = pcall(function()
		began = os.clock()
		local scale = source.Size / source.MeshSize
		local places: { [number]: Vector3 } = {}
		local low, high = FAR, -FAR
		for _, vertex in mesh:GetVertices() do
			local place = mesh:GetPosition(vertex) * scale
			places[vertex] = place
			low, high = low:Min(place), high:Max(place)
			breathe()
		end
		local middle = (low + high) / 2
		for vertex, place in places do
			places[vertex] = place - middle
		end
		for _, faces in sort(mesh, places, rooted) do
			local plant = plantOf(source, mesh, places, faces)
			if plant then
				table.insert(plants, plant)
			end
			breathe()
		end
	end)
	mesh:Destroy()
	if not ok then
		error(problem, 0)
	end
	return plants
end

-- The plants in this mesh, or nil if it can't be taken apart. Takes a while the first time, a little every frame; to be
-- asked for one mesh at a time. `rooted` says whether something with its lowest leaf there (from the middle of the mesh)
-- grows out of the ground.
function FoliageParts.of(source: MeshPart, rooted: (Vector3) -> boolean): { Plant }?
	local key = `{source.MeshId} {source.Size}`
	if made[key] == nil then
		made[key] = false
		local ok, result = pcall(split, source, rooted)
		if ok then
			made[key] = result
		else
			warn(`FoliageParts: {source.Name} stays in one piece, and still: {result}`)
		end
	end
	return made[key] or nil
end

return FoliageParts
