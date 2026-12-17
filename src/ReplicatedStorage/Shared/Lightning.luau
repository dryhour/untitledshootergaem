-- Jagged lightning out of thin neon parts: a white core inside a colored glow, with side branches.
-- The server's bolts are seen by everyone; a client can draw its own (aiming arcs) the same way.
local Lightning = {}

local rng = Random.new()

export type Options = {
	color: Color3?, -- the glow
	core: Color3?, -- the middle
	width: number?,
	life: number?, -- seconds until it goes; nil keeps it
	pieces: number?,
	jag: number?, -- how far the middle of it strays from a straight line
	branches: number?,
}

local function segment(parent: Instance, a: Vector3, b: Vector3, color: Color3, width: number, transparency: number): Part
	local new = Instance.new("Part")
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Material = Enum.Material.Neon
	new.Color = color
	new.Transparency = transparency
	Lightning.place(new, a, b, width)
	new.Parent = parent
	return new
end

-- Lays a segment from a to b.
function Lightning.place(piece: BasePart, a: Vector3, b: Vector3, width: number?)
	local size = width or piece.Size.X
	local length = (b - a).Magnitude
	piece.Size = Vector3.new(size, size, math.max(length, 0.05))
	piece.CFrame = if length > 1e-3 then CFrame.lookAt((a + b) / 2, b) else CFrame.new(a)
end

-- Points along a jagged line from a to b; the ends stay put.
function Lightning.path(a: Vector3, b: Vector3, pieces: number, jag: number): { Vector3 }
	local points = { a }
	local line = b - a
	if line.Magnitude < 1e-3 then
		return { a, b }
	end
	local frame = CFrame.lookAt(a, b)
	for i = 1, pieces - 1 do
		local along = i / pieces
		local off = frame.RightVector * rng:NextNumber(-1, 1) + frame.UpVector * rng:NextNumber(-1, 1)
		table.insert(points, a + line * along + off * jag * math.sin(along * math.pi))
	end
	table.insert(points, b)
	return points
end

-- A bolt from a to b. Returns its parts.
function Lightning.bolt(parent: Instance, a: Vector3, b: Vector3, options: Options?): { BasePart }
	local o = options or {}
	local color = o.color or Color3.fromRGB(0, 217, 255)
	local core = o.core or Color3.new(1, 1, 1)
	local width = o.width or 0.12
	local length = (b - a).Magnitude
	local pieces = o.pieces or math.clamp(math.floor(length / 2.5), 3, 14)
	local jag = o.jag or math.min(length * 0.08, 2.5)
	local parts = {}
	local points = Lightning.path(a, b, pieces, jag)
	for i = 1, #points - 1 do
		table.insert(parts, segment(parent, points[i], points[i + 1], color, width * 2.4, 0.55))
		table.insert(parts, segment(parent, points[i], points[i + 1], core, width, 0))
	end
	for _ = 1, o.branches or 0 do
		if #points < 3 then
			break
		end
		local from = points[rng:NextInteger(2, #points - 1)]
		local away = (b - a).Unit + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		local to = from + away.Unit * length * rng:NextNumber(0.15, 0.3)
		local twig = Lightning.path(from, to, 3, jag * 0.5)
		for i = 1, #twig - 1 do
			table.insert(parts, segment(parent, twig[i], twig[i + 1], color, width * 0.8, 0.2))
		end
	end
	if o.life then
		task.delay(o.life, function()
			for _, piece in parts do
				piece:Destroy()
			end
		end)
	end
	return parts
end

return Lightning
