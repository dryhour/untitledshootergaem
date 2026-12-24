-- Client: takes the pin and the lever off a grenade, flashbang or smoke, so that they can be moved by themselves in our
-- hands (GrenadeController). Each model is one mesh with those as loose pieces in it, found here by their shape. Where
-- meshes can't be edited (the game has no leave for that, or the model isn't its own) it stays in one piece.
local AssetService = game:GetService("AssetService")

local GrenadeParts = {}

type Piece = { part: MeshPart, size: Vector3, at: Vector3 } -- both as shares of the whole model's size
local made: { [string]: { [string]: Piece } | false } = {} -- by mesh; false: it can't be done
local HEIGHT = 1.1 -- studs, how high the model is where the sizes below are measured

-- Which piece something of the mesh belongs to, by the box it is in (from the middle of the model).
local function kindOf(low: Vector3, high: Vector3): string
	local size, middle = high - low, (low + high) / 2
	if low.Y > 0.3 and (size.Y < 0.045 or middle.X < -0.1) then
		return "Pin" -- the ring, what it hangs from and the pin itself
	end
	return if size.Y > 0.6 and size.Z < 0.15 then "Lever" else "Body"
end

local FAR = Vector3.one * 1e9

local function split(source: MeshPart): { [string]: Piece }
	local mesh = assert(AssetService:CreateEditableMeshAsync(source.MeshContent), "no memory left")
	local low, high = FAR, -FAR
	local first: { [string]: number } = {}
	local same: { [number]: number } = {} -- corners in the same place are one
	local parent: { [number]: number } = {}
	local function find(vertex: number): number
		while parent[vertex] ~= vertex do
			parent[vertex] = parent[parent[vertex]]
			vertex = parent[vertex]
		end
		return vertex
	end
	for _, vertex in mesh:GetVertices() do
		local place = mesh:GetPosition(vertex)
		low, high = low:Min(place), high:Max(place)
		local key = string.format("%.4f,%.4f,%.4f", place.X, place.Y, place.Z)
		if not first[key] then
			first[key] = vertex
			parent[vertex] = vertex
		end
		same[vertex] = first[key]
	end
	task.wait() -- a little at a time, not to hold up a frame
	local faces = mesh:GetFaces()
	for _, face in faces do
		local corners = mesh:GetFaceVertices(face)
		local root = find(same[corners[1]])
		for index = 2, 3 do
			local other = find(same[corners[index]])
			if other ~= root then
				parent[other] = root
			end
		end
	end
	task.wait()
	local size, middle = high - low, (low + high) / 2
	local studs = HEIGHT / size.Y
	local boxes: { [number]: { Vector3 } } = {}
	local rootOf: { [number]: number } = {}
	for _, face in faces do
		local corners = mesh:GetFaceVertices(face)
		local root = find(same[corners[1]])
		rootOf[face] = root
		local box = boxes[root] or { FAR, -FAR }
		boxes[root] = box
		for _, corner in corners do
			local place = (mesh:GetPosition(corner) - middle) * studs
			box[1], box[2] = box[1]:Min(place), box[2]:Max(place)
		end
	end
	mesh:Destroy()
	local kinds: { [number]: string } = {}
	for root, box in boxes do
		kinds[root] = kindOf(box[1], box[2])
	end

	local pieces: { [string]: Piece } = {}
	for _, kind in { "Body", "Pin", "Lever" } do
		task.wait()
		-- a mesh whose faces can be taken out takes up far more memory than one of a fixed size, too much for all of these:
		-- so the corners of everything else are put in one point, and those faces can't be seen
		local own = assert(AssetService:CreateEditableMeshAsync(source.MeshContent), "no memory left")
		local from, to = FAR, -FAR
		local mine: { [number]: boolean } = {}
		for _, face in own:GetFaces() do
			if kinds[rootOf[face]] ~= kind then
				continue
			end
			for _, corner in own:GetFaceVertices(face) do
				local place = own:GetPosition(corner)
				from, to = from:Min(place), to:Max(place)
				mine[corner] = true
			end
		end
		assert(from.X <= to.X, `no {kind}`)
		local center = (from + to) / 2 -- a part's mesh isn't put in its middle by itself
		for _, vertex in own:GetVertices() do
			own:SetPosition(vertex, if mine[vertex] then own:GetPosition(vertex) - center else Vector3.zero)
		end
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(own))
		part.Name = kind
		part.Color, part.Material, part.Reflectance = source.Color, source.Material, source.Reflectance
		part.TextureID = source.TextureID
		local surface = source:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			surface:Clone().Parent = part
		end
		pieces[kind] = { part = part, size = (to - from) / size, at = ((from + to) / 2 - middle) / size }
	end
	return pieces
end

-- Gets the pieces of a model ready, which takes a moment, for `build`.
function GrenadeParts.prepare(source: Instance)
	if not source:IsA("MeshPart") or made[source.MeshId] ~= nil then
		return
	end
	made[source.MeshId] = false
	local ok, result = pcall(split, source)
	if ok then
		made[source.MeshId] = result
	else
		warn(`GrenadeParts: {source.Name} stays in one piece: {result}`)
	end
end

-- The grenade whose body is `handle`, as a model of its "Handle" (unseen, where it was), "Body", "Pin" and "Lever"; nil
-- when it is only there in one piece.
function GrenadeParts.build(handle: BasePart): Model?
	local pieces = if handle:IsA("MeshPart") then made[handle.MeshId] else nil
	if not pieces then
		return nil
	end
	local model = Instance.new("Model")
	local middle = Instance.new("Part")
	middle.Name = "Handle"
	middle.Size = handle.Size
	middle.Transparency = 1
	middle.CFrame = handle.CFrame
	middle.Parent = model
	for _, piece in pieces do
		local part = piece.part:Clone()
		part.Size = piece.size * handle.Size
		part.CFrame = handle.CFrame * CFrame.new(piece.at * handle.Size)
		part.Parent = model
	end
	return model
end

return GrenadeParts
