-- A glowing outline around everywhere the bomb can be planted, with the site's letter over it. Only on our own
-- screen, and only while we hold the bomb (BombController says when). It follows Bomb.plantSpot: the parts in
-- Map.Floor with names ending in "Site", less what the map's walls stand on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

local WIDTH = 0.3 -- studs, of the line
local LIFT = 0.08 -- how far above the ground it lies
local GLOW_HEIGHT = 1.2 -- of the light that stands on the line
local GLOW, PULSE = 0.14, 0.05 -- how strong that light is, and how much it swells
local LINE, DIM = 0.7, 0.45 -- how solid the line is, and how much darker than the letter (bright neon blooms)
local WALL_HEIGHT = 11 -- a wall lower than this above the site can be stood on, so planted on
local STEP = 0.25 -- how finely the edges are followed
local LETTER_HEIGHT, LETTER_SIZE = 10, 5
local FADE_TIME = 0.18
local COLORS = { -- by the site's letter
	A = Color3.fromRGB(255, 150, 60),
	B = Color3.fromRGB(70, 165, 255),
}
local OTHER = Color3.fromRGB(255, 80, 80)

type Shape = { Vector2 } -- convex, all the way around in one direction
type Outline = { cframe: CFrame, size: Vector3, walls: number, folder: Folder, lines: { BasePart }, glows: { Beam }, label: TextLabel }

local outlines: { [BasePart]: Outline } = {}
local shown = 0 -- 0 hidden .. 1 fully there

local SiteOutline = {}

---------------------------------------------------------------------
-- Where it goes
---------------------------------------------------------------------
local function cross(a: Vector2, b: Vector2, c: Vector2): number
	return (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
end

-- The part's outline seen from above, in the site's own space.
local function footprint(part: BasePart, site: CFrame): Shape
	local points: { Vector2 } = {}
	local half = part.Size / 2
	local wedge = part:IsA("WedgePart") or (part:IsA("Part") and part.Shape == Enum.PartType.Wedge)
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				if not (wedge and y == 1 and z == -1) then -- the edge a wedge doesn't have
					local at = site:PointToObjectSpace(part.CFrame:PointToWorldSpace(half * Vector3.new(x, y, z)))
					table.insert(points, Vector2.new(at.X, at.Z))
				end
			end
		end
	end
	table.sort(points, function(a, b)
		return if math.abs(a.X - b.X) > 1e-3 then a.X < b.X else a.Y < b.Y
	end)
	local shape: Shape = {}
	local function side(from: number, to: number, by: number, keep: number)
		for i = from, to, by do
			while #shape > keep and cross(shape[#shape - 1], shape[#shape], points[i]) <= 1e-3 do
				table.remove(shape)
			end
			table.insert(shape, points[i])
		end
	end
	side(1, #points, 1, 1)
	side(#points - 1, 1, -1, #shape)
	table.remove(shape) -- the first again
	return shape
end

local function within(shape: Shape, point: Vector2): boolean
	for i, corner in shape do
		if cross(corner, shape[i % #shape + 1], point) < 0 then
			return false
		end
	end
	return true
end

-- The lines around the open floor of a site, in its own space, and the roomiest spot on it.
local function trace(site: BasePart, walls: { BasePart }): ({ { Vector2 } }, Vector2)
	local halfX, halfZ = site.Size.X / 2, site.Size.Z / 2
	local border: Shape = { Vector2.new(-halfX, -halfZ), Vector2.new(halfX, -halfZ), Vector2.new(halfX, halfZ), Vector2.new(-halfX, halfZ) }
	local shapes: { Shape } = {}
	for _, wall in walls do
		table.insert(shapes, footprint(wall, site.CFrame))
	end
	local function walled(point: Vector2): boolean
		for _, shape in shapes do
			if within(shape, point) then
				return true
			end
		end
		return false
	end
	local function open(point: Vector2): boolean
		return within(border, point) and not walled(point)
	end

	local lines: { { Vector2 } } = {}
	-- `side`: which way the open floor is from the edge, 1 for into the shape
	local function follow(shape: Shape, side: number)
		for i, from in shape do
			local to = shape[i % #shape + 1]
			local along = to - from
			local length = along.Magnitude
			local unit = along.Unit
			local inward = Vector2.new(-unit.Y, unit.X) * side
			local count = math.max(math.round(length / STEP), 1)
			local start: number? = nil
			for step = 0, count do
				local at = from + unit * ((step + 0.5) * length / count)
				local there = step < count and open(at + inward * (WIDTH / 2 + 0.05))
				if there and shape == border and walled(at - inward * 0.1) then
					there = false -- a wall stands right along it, and has a line of its own
				end
				if there and not start then
					start = step
				elseif not there and start then
					local a, b = start * length / count, step * length / count
					if b - a > WIDTH * 2 then
						table.insert(lines, { from + unit * a + inward * (WIDTH / 2 + 0.03), from + unit * b + inward * (WIDTH / 2 + 0.03) })
					end
					start = nil
				end
			end
		end
	end
	follow(border, 1)
	for _, shape in shapes do
		follow(shape, -1)
	end

	local best, room = Vector2.zero, -1
	for x = -halfX + 1, halfX - 1, 2 do
		for z = -halfZ + 1, halfZ - 1, 2 do
			local point = Vector2.new(x, z)
			if open(point) then
				local nearest = math.huge
				for _, line in lines do
					local along = line[2] - line[1]
					local t = math.clamp((point - line[1]):Dot(along) / along:Dot(along), 0, 1)
					nearest = math.min(nearest, (line[1] + along * t - point).Magnitude)
				end
				if nearest > room then
					best, room = point, nearest
				end
			end
		end
	end
	return lines, best
end

-- The map's walls that stand on a site (streaming may not have brought them all yet).
local function wallsOn(site: BasePart, map: Instance): { BasePart }
	local found: { BasePart } = {}
	local folder = map:FindFirstChild("Walls")
	local top = site.Position.Y + site.Size.Y / 2
	local reach = Vector2.new(site.Size.X, site.Size.Z).Magnitude / 2
	for _, wall in if folder then folder:GetChildren() else {} do
		if wall:IsA("BasePart") then
			local x, y, z = wall.CFrame.XVector * wall.Size.X, wall.CFrame.YVector * wall.Size.Y, wall.CFrame.ZVector * wall.Size.Z
			local half = (x:Abs() + y:Abs() + z:Abs()) / 2 -- of the box around it, however it is turned
			local offset = wall.Position - site.Position
			if
				wall.Position.Y + half.Y > top + WALL_HEIGHT
				and wall.Position.Y - half.Y < top + 1
				and Vector2.new(offset.X, offset.Z).Magnitude < reach + Vector2.new(half.X, half.Z).Magnitude
			then
				table.insert(found, wall)
			end
		end
	end
	return found
end

---------------------------------------------------------------------
-- What it looks like
---------------------------------------------------------------------
local function part(parent: Instance, name: string, size: Vector3, at: CFrame): Part
	local new = Instance.new("Part")
	new.Name = name
	new.Size = size
	new.CFrame = at
	new.Anchored = true
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.CastShadow = false
	new.Parent = parent
	return new
end

local function build(site: BasePart, letter: string, walls: { BasePart }): Outline
	local color = COLORS[letter] or OTHER
	local folder = Instance.new("Folder")
	folder.Name = `{letter}SiteOutline`
	local top = site.CFrame * CFrame.new(0, site.Size.Y / 2 + LIFT, 0)
	local lines, glows = {}, {}
	local traced, middle = trace(site, walls)
	for _, ends in traced do
		local along = ends[2] - ends[1]
		local center = (ends[1] + ends[2]) / 2
		local length = along.Magnitude
		local at = top * CFrame.new(center.X, 0, center.Y) * CFrame.Angles(0, -math.atan2(along.Y, along.X), 0)
		local line = part(folder, "Line", Vector3.new(length, 0.06, WIDTH), at)
		line.Material = Enum.Material.Neon
		line.Color = color:Lerp(Color3.new(), DIM)
		table.insert(lines, line)
		-- a sheet of light that fades out upwards
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.CFrame = CFrame.Angles(0, 0, math.pi / 2)
		high.CFrame = CFrame.new(0, GLOW_HEIGHT, 0) * CFrame.Angles(0, 0, math.pi / 2)
		low.Parent, high.Parent = line, line
		local glow = Instance.new("Beam")
		glow.Attachment0, glow.Attachment1 = low, high
		glow.Width0, glow.Width1 = length, length
		glow.Segments = 1
		glow.CurveSize0, glow.CurveSize1 = 0, 0
		glow.LightEmission, glow.LightInfluence = 0.6, 0
		glow.Color = ColorSequence.new(color)
		glow.Parent = line
		table.insert(glows, glow)
	end
	local post = part(folder, "Letter", Vector3.one * 0.1, top * CFrame.new(middle.X, LETTER_HEIGHT, middle.Y))
	post.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(LETTER_SIZE, LETTER_SIZE)
	gui.LightInfluence = 0
	gui.Brightness = 1
	gui.Parent = post
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = letter
	label.TextColor3 = color
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.Parent = gui
	folder.Parent = workspace
	return { cframe = site.CFrame, size = site.Size, walls = #walls, folder = folder, lines = lines, glows = glows, label = label }
end

local function clear()
	for site, outline in outlines do
		outline.folder:Destroy()
		outlines[site] = nil
	end
end

local nextLook = 0

-- Makes the outlines that are missing, and makes them again when streaming or the map changes what is there.
local function refresh()
	local map = CurrentMap.get()
	local floor = map and map:FindFirstChild("Floor")
	for site, outline in outlines do
		if not floor or site.Parent ~= floor or site.CFrame ~= outline.cframe or site.Size ~= outline.size then
			outline.folder:Destroy()
			outlines[site] = nil
		end
	end
	if not map or not floor then
		return
	end
	for _, site in floor:GetChildren() do
		local letter = site:IsA("BasePart") and site.Name:match("^(%w+)Site$")
		if letter then
			local walls = wallsOn(site :: BasePart, map)
			local outline = outlines[site :: BasePart]
			if not outline or outline.walls ~= #walls then
				if outline then
					outline.folder:Destroy()
				end
				outlines[site :: BasePart] = build(site :: BasePart, letter:upper(), walls)
			end
		end
	end
end

-- Every frame: whether we hold the bomb.
function SiteOutline.update(dt: number, holding: boolean)
	shown = math.clamp(shown + (if holding then dt else -dt) / FADE_TIME, 0, 1)
	if shown == 0 then
		nextLook = 0
		if next(outlines) then
			clear()
		end
		return
	end
	local time = os.clock()
	if time >= nextLook then
		nextLook = time + 0.5
		refresh()
	end
	local pulse = 0.5 + 0.5 * math.sin(time * 3.2)
	local glow = NumberSequence.new(1 - shown * (GLOW + PULSE * pulse), 1)
	for _, outline in outlines do
		for _, line in outline.lines do
			line.Transparency = 1 - shown * LINE
		end
		for _, beam in outline.glows do
			beam.Transparency = glow
		end
		outline.label.TextTransparency = 1 - shown * 0.8
	end
end

return SiteOutline
