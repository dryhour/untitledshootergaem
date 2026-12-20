-- The map in the top left, seen from above, with a dot for everyone our side can see and a square for the
-- bomb (MinimapService decides what that is). The picture is the server's copy of the map, in a viewport;
-- cover that has been blown up shows as what is left of it on this client (CoverController).
-- The map is turned round when our side starts at its top, so our side is always at the bottom. Teammates show
-- the way they look, in a cone like our own, and our side's drones, cameras and charges show as lettered
-- squares (the other side's, while one of us can see them).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script.Parent.Hud)
local MinimapSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MinimapSettings"))
local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

local FOV = 8 -- narrow and far away, so there is next to no perspective
local STALE = 1 -- seconds without news and the dots go
local MAP_TRANSPARENCY = 0.85 -- of the map picture, so the design shows through
local SCAN_TIME = 3 -- seconds for the scan line to go from the top to the bottom
local SCAN_PAUSE = 0.6 -- and the wait before it starts again
local GLIDE = 14 -- how fast the dots catch up with the news (per second; higher is snappier)
local MARK_ZOOM = 110 -- the picture width (studs) at which marks are their normal size; closer than that they grow
local OTHERS_CONE = 0.5 -- how big the cones of other players and bots are, next to ours

local player = Players.LocalPlayer

local Minimap = {}

local holder: Frame
local focus = Vector3.zero -- the middle of the picture: where we are, or the middle of the map
local ZOOM = 110 -- studs across the picture now
local mapMiddle = Vector3.zero -- the whole map, for the fixed view
local mapSpan = 300
local view: Camera? = nil
local heard = 0
local covers: { [string]: { BasePart } } = {} -- the picture's cover blocks, by where they are
local hidden: { [BasePart]: number } = {} -- picture blocks hidden for being broken, and how they looked
local remains: { [string]: { Instance } } = {} -- what is drawn instead of each
local broken: Model? = nil -- where those go
local early: { { any } } = {} -- breaks from before the picture was drawn

-- Where on the map picture a spot in the world is. North (-Z) is at the top, unless the map is turned round.
local flipped = false -- our side is at the top of the map, so the picture is turned round: our side is at the bottom
local function place(position: Vector3): UDim2
	local x, z = (position.X - focus.X) / ZOOM, (position.Z - focus.Z) / ZOOM
	if flipped then
		x, z = -x, -z
	end
	return UDim2.fromScale(0.5 + x, 0.5 + z)
end

type Mark = {
	frame: Frame,
	scale: UIScale,
	position: Vector3,
	target: Vector3,
	size: number,
	square: boolean,
	cone: GuiObject?, -- a teammate's view cone
	look: Vector3?, -- where it points now
	aim: Vector3?, -- where it is going to
}
local marks: { [string]: Mark } = {} -- what is drawn, by who it is (or "bomb"); they glide to each new spot
local cone: GuiObject -- our view cone, on our own dot
local sites: { { part: BasePart, label: TextLabel } } = {} -- a letter on each bomb site

local pings: { { frame: Frame, scale: UIScale, position: Vector3, expires: number } } = {} -- see Minimap.ping
local PING_COLOR = Color3.fromRGB(255, 225, 90)
local PING_SIZE = 16

-- The component's marker: copied for every character on the map.
local markerTemplate: GuiObject? = nil

-- Marks shrink with the picture: zoomed out (the fixed view) they are smaller, so they stay the right size on the map.
local function markScale(): number
	return math.clamp(MARK_ZOOM / ZOOM, 0.4, 2) -- ZOOM is the studs across the picture, in either view
end

local function scaled(frame: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Scale = markScale()
	scale.Parent = frame
	return scale
end

local function dot(character: boolean): Frame
	local template = markerTemplate
	if character and template then
		local copy = template:Clone() :: GuiObject
		copy.Name = "Marker"
		copy.Visible = false
		copy.ZIndex = 3
		for _, part in copy:GetDescendants() do
			if part:IsA("GuiObject") then
				part.ZIndex = 3
			end
		end
		copy.Parent = holder
		return copy :: any
	end
	local new = Instance.new("Frame")
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.BorderSizePixel = 0
	new.ZIndex = 3
	new.Visible = false
	new.Parent = holder
	UI.corner(new, 8)
	UI.stroke(new, Color3.new(0, 0, 0), 1)
	return new
end

-- A teammate's cone is a smaller copy of ours.
local function teammateCone(): GuiObject
	local made = cone:Clone()
	made.Name = "ViewCone"
	local smaller = Instance.new("UIScale")
	smaller.Scale = OTHERS_CONE
	smaller.Parent = made
	made.Visible = false
	made.Parent = holder
	return made
end

-- A ring on the map at `position` for `seconds`: somebody on our side pinged there.
function Minimap.ping(position: Vector3, seconds: number)
	if not holder then
		return
	end
	local ring = Instance.new("Frame")
	ring.Name = "Ping"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Size = UDim2.fromOffset(PING_SIZE, PING_SIZE)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 4
	ring.Visible = false
	ring.Parent = holder
	UI.corner(ring, PING_SIZE)
	UI.stroke(ring, PING_COLOR, 3)
	local core = Instance.new("Frame")
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(6, 6)
	core.BackgroundColor3 = PING_COLOR
	core.BorderSizePixel = 0
	core.ZIndex = 4
	core.Parent = ring
	UI.corner(core, 6)
	table.insert(pings, { frame = ring, scale = scaled(ring), position = position, expires = os.clock() + seconds })
end

-- A line on the map while an ability is aimed (AbilityAim: the Water Wall's), from `from` to `to` with a dot at
-- the far end, drawn again each frame as the map moves. It goes when it has not been asked for in a moment.
local previewLine: Frame? = nil
local previewEnd: Frame? = nil
local previewFrom, previewTo = Vector3.zero, Vector3.zero
local previewAsked = -math.huge

function Minimap.preview(from: Vector3, to: Vector3, color: Color3)
	if not holder then
		return
	end
	if not previewLine then
		local line = Instance.new("Frame")
		line.Name = "AbilityPreview"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.ZIndex = 4
		line.Parent = holder
		local tip = Instance.new("Frame")
		tip.Name = "AbilityPreviewEnd"
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Size = UDim2.fromOffset(7, 7)
		tip.BorderSizePixel = 0
		tip.ZIndex = 4
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = tip
		tip.Parent = holder
		previewLine, previewEnd = line, tip
	end
	(previewLine :: Frame).BackgroundColor3 = color;
	(previewEnd :: Frame).BackgroundColor3 = color
	previewFrom, previewTo, previewAsked = from, to, os.clock()
end

-- An outline on the map (the Scan's lane): four corners, joined in order. Shown while asked for each frame.
local boxLines: { Frame } = {}
local boxCorners: { Vector3 } = {}
local boxAsked = -math.huge

function Minimap.previewBox(corners: { Vector3 }, color: Color3)
	if not holder then
		return
	end
	for i = #boxLines + 1, 4 do
		local line = Instance.new("Frame")
		line.Name = "AbilityPreviewBox"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.ZIndex = 4
		line.Parent = holder
		boxLines[i] = line
	end
	for _, line in boxLines do
		line.BackgroundColor3 = color
	end
	boxCorners, boxAsked = corners, os.clock()
end

local function drawBox()
	local on = os.clock() - boxAsked < 0.15 and #boxCorners == 4
	for _, line in boxLines do
		line.Visible = on
	end
	if not on then
		return
	end
	local size = holder.AbsoluteSize
	local points = {}
	for i, corner in boxCorners do
		local at = place(corner)
		points[i] = Vector2.new(at.X.Scale * size.X, at.Y.Scale * size.Y)
	end
	for i, line in boxLines do
		local from, to = points[i], points[i % 4 + 1]
		local middle, span = (from + to) / 2, to - from
		line.Position = UDim2.fromOffset(middle.X, middle.Y)
		line.Size = UDim2.fromOffset(span.Magnitude + 2, 2)
		line.Rotation = math.deg(math.atan2(span.Y, span.X))
	end
end

-- The ability was put away: its line and outline go now, not when they stop being asked for.
function Minimap.clearPreview()
	previewAsked, boxAsked = -math.huge, -math.huge
	for _, line in boxLines do
		line.Visible = false
	end
	if previewLine and previewEnd then
		previewLine.Visible, previewEnd.Visible = false, false
	end
end

local function drawPreview()
	drawBox()
	local line, tip = previewLine, previewEnd
	if not line or not tip then
		return
	end
	local on = os.clock() - previewAsked < 0.15
	line.Visible, tip.Visible = on, on
	if not on then
		return
	end
	local size = holder.AbsoluteSize
	local a, b = place(previewFrom), place(previewTo)
	local from = Vector2.new(a.X.Scale * size.X, a.Y.Scale * size.Y)
	local to = Vector2.new(b.X.Scale * size.X, b.Y.Scale * size.Y)
	local middle, span = (from + to) / 2, to - from
	line.Position = UDim2.fromOffset(middle.X, middle.Y)
	line.Size = UDim2.fromOffset(span.Magnitude, 3)
	line.Rotation = math.deg(math.atan2(span.Y, span.X))
	tip.Position = UDim2.fromOffset(to.X, to.Y)
end

function Minimap.set(allies: { any }, enemies: { any }, bomb: Vector3?, abilities: { any }?)
	if not holder then
		return
	end
	heard = os.clock()
	local seen: { [string]: boolean } = {}
	local function add(key: string, position: Vector3, color: Color3, size: number, square: boolean?, letter: string?): Mark
		seen[key] = true
		local mark = marks[key]
		if not mark then
			local made = dot(square ~= true)
			mark = { frame = made, scale = scaled(made), position = position, target = position, size = size, square = square == true }
			marks[key] = mark
		end
		local made = mark :: Mark
		made.target = position
		made.size = size
		made.square = square == true
		local frame = made.frame
		local marker = frame:FindFirstChild("PlayerMarker") :: GuiObject?
		if marker then
			marker.BackgroundColor3 = color -- the design's own size and look
		else
			frame.Size = UDim2.fromOffset(size, size)
			frame.BackgroundColor3 = color
			frame.Rotation = if square and not letter then 45 else 0
			frame.ZIndex = if square then 2 else 3
			local corner = frame:FindFirstChildOfClass("UICorner") :: UICorner
			corner.CornerRadius = UDim.new(0, if square then 1 else 8)
			if letter then -- an ability: a small square with its letter
				frame.ZIndex = 4
				local words = frame:FindFirstChild("Letter") :: TextLabel?
				if not words then
					local label = Instance.new("TextLabel")
					label.Name = "Letter"
					label.Size = UDim2.fromScale(1, 1)
					label.BackgroundTransparency = 1
					label.Font = Enum.Font.GothamBlack
					label.TextScaled = true
					label.TextColor3 = Color3.new(1, 1, 1)
					label.ZIndex = 5
					label.Parent = frame
					words = label
				end
				(words :: TextLabel).Text = letter
			end
		end
		return made
	end
	for _, ally in allies do
		local made = add("a" .. ally.id, ally.position, if ally.id == player.UserId then UI.White else UI.Ours, if ally.id == player.UserId then 10 else 8)
		if ally.id ~= player.UserId and ally.look then
			-- where a teammate is looking: a cone like ours
			if not made.cone then
				made.cone = teammateCone()
			end
			made.aim = ally.look
			made.look = made.look or ally.look
		end
	end
	for _, enemy in enemies do
		add("e" .. enemy.id, enemy.position, UI.Theirs, 8)
	end
	for _, thing in abilities or {} do
		local letter = if thing.kind == "Dropcam" then "C" elseif thing.kind == "Drone" then "D" else "X"
		add("m" .. thing.id, thing.position, if thing.ally then UI.Ours else UI.Theirs, 11, true, letter)
	end
	if bomb then
		add("bomb", bomb, Color3.fromRGB(255, 200, 40), 9, true)
	end
	for key, mark in marks do
		if not seen[key] then
			mark.frame:Destroy()
			if mark.cone then
				mark.cone:Destroy()
			end
			marks[key] = nil
		end
	end
end

-- Each bomb site (a part in the map's Floor named ...Site) gets its letter on the map, as a label in the minimap's
-- own frame: a copy of the design's SiteLabel when it has one. Looked at again each second until there are some,
-- and when the map changes.
local sitesOf: Instance? = nil
local nextSites = 0

-- Which way up the map goes: our side at the bottom, so if our spawn is at the top (north), it is turned round.
local nextFlip = 0
local function updateFlip()
	if os.clock() < nextFlip then
		return
	end
	nextFlip = os.clock() + 0.5
	local map = CurrentMap.get()
	local spawns = map and map:FindFirstChild("Spawns")
	local team = player.Team
	if not spawns or not team then
		return
	end
	local attacking = team.Name == "Attackers"
	local own = spawns:FindFirstChild(if attacking then "AttackerSpawn" else "DefenderSpawn") :: BasePart?
	local other = spawns:FindFirstChild(if attacking then "DefenderSpawn" else "AttackerSpawn") :: BasePart?
	if own and other then
		flipped = own.Position.Z < other.Position.Z
	end
end

local function updateSites()
	if os.clock() < nextSites then
		return
	end
	nextSites = os.clock() + 1
	local map = CurrentMap.get()
	if not map or map == sitesOf then
		return
	end
	local floor = map:FindFirstChild("Floor")
	if not floor then
		return
	end
	for _, site in sites do
		site.label:Destroy()
	end
	table.clear(sites)
	local parts: { Instance } = floor:GetChildren()
	for _, part in parts do
		local letter = part.Name:match("^(.-)%s*Site$")
		if part:IsA("BasePart") and letter and letter ~= "" then
			local label = Instance.new("TextLabel")
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Size = UDim2.fromOffset(40, 40)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.GothamBlack
			label.TextSize = 22
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0.3
			label.Name = "SiteLabel"
			label.Text = letter:upper()
			label.ZIndex = 5
			label.Visible = false
			label.Parent = holder
			table.insert(sites, { part = part, label = label })
		end
	end
	-- the parts may not have streamed in yet: it looks again next second until there are some
	if #sites > 0 then
		sitesOf = map
	end
end

-- Every frame: the dots glide to where they were last said to be (we are always exactly where we are), and the
-- view cone follows where we look.
local function glide(dt: number)
	updateSites()
	updateFlip()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ours = "a" .. player.UserId
	local mine = marks[ours]
	local ease = 1 - math.exp(-dt * GLIDE)
	for key, mark in marks do
		if key == ours and root then
			mark.target = root.Position
			mark.position = root.Position
		else
			mark.position = mark.position:Lerp(mark.target, ease)
		end
		local at = place(mark.position)
		mark.frame.Position = at
		mark.scale.Scale = markScale()
		-- off the picture is out of sight
		mark.frame.Visible = at.X.Scale > 0.02 and at.X.Scale < 0.98 and at.Y.Scale > 0.02 and at.Y.Scale < 0.98
		local teammate = mark.cone
		if teammate and mark.aim then
			local look = (mark.look or mark.aim):Lerp(mark.aim, ease)
			mark.look = look
			teammate.Visible = mark.frame.Visible and Vector2.new(look.X, look.Z).Magnitude > 0.01
			if teammate.Visible then
				teammate.Position = at
				teammate.Rotation = math.deg(math.atan2(look.Z, look.X)) + (if flipped then 180 else 0)
			end
		end
	end
	for i = #pings, 1, -1 do
		local ping = pings[i]
		if os.clock() >= ping.expires then
			ping.frame:Destroy()
			table.remove(pings, i)
		else
			local at = place(ping.position)
			ping.frame.Position = at
			ping.scale.Scale = markScale()
			ping.frame.Visible = at.X.Scale > 0.02 and at.X.Scale < 0.98 and at.Y.Scale > 0.02 and at.Y.Scale < 0.98
		end
	end
	for _, site in sites do
		local at = place(site.part.Position)
		site.label.Position = at
		site.label.Visible = at.X.Scale > 0.02 and at.X.Scale < 0.98 and at.Y.Scale > 0.02 and at.Y.Scale < 0.98
		site.label.TextSize = math.round(22 * markScale() + 4)
	end
	local shown = cone
	if shown then
		local camera = workspace.CurrentCamera
		shown.Visible = mine ~= nil and mine.frame.Visible and camera ~= nil
		if shown.Visible and camera then
			shown.Position = mine.frame.Position
			local look = camera.CFrame.LookVector
			local flat = Vector2.new(look.X, look.Z)
			if flat.Magnitude > 0.01 then
				-- north (-Z) is up the picture, so the screen's y is the world's Z
				shown.Rotation = math.deg(math.atan2(flat.Y, flat.X)) + (if flipped then 180 else 0)
			end
		end
	end
end

local function keyOf(part: BasePart): string
	local p, s = part.Position, part.Size
	return string.format("%.1f %.1f %.1f %.1f %.1f %.1f", p.X, p.Y, p.Z, s.X, s.Y, s.Z)
end

-- Called by MinimapController for CoverController: `block` was broken and `standing` is what is left of it,
-- or with nil every block is whole again.
function Minimap.cover(block: BasePart?, standing: { BasePart }?)
	local into = broken
	if not into then
		table.insert(early, { block, standing })
		return
	end
	if not block then
		into:ClearAllChildren()
		table.clear(remains)
		for clone, transparency in hidden do
			clone.Transparency = transparency
		end
		table.clear(hidden)
		return
	end
	local key = keyOf(block)
	local clones = covers[key]
	if not clones then
		return
	end
	for _, clone in clones do
		if hidden[clone] == nil then
			hidden[clone] = clone.Transparency
		end
		clone.Transparency = 1
	end
	for _, old in remains[key] or {} do
		old:Destroy()
	end
	local drawn = {}
	for _, piece in standing or {} do
		if piece.Parent then
			local copy = piece:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.Parent = into
			table.insert(drawn, copy)
		end
	end
	remains[key] = drawn
end

local function draw(model: Model)
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = 2
	viewport.ImageTransparency = MAP_TRANSPARENCY
	viewport.ImageColor3 = Color3.fromRGB(40, 255, 140) -- the green of the drop camera's tint
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(190, 190, 190)
	viewport.LightColor = Color3.fromRGB(120, 120, 120)
	viewport.LightDirection = Vector3.new(-0.4, -1, -0.3)
	local copy = model:Clone()
	copy.Parent = viewport
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") and item:GetAttribute("Folder") == "Cover" then
			local key = keyOf(item)
			covers[key] = covers[key] or {}
			table.insert(covers[key], item)
		end
	end
	local made = Instance.new("Model")
	made.Name = "Broken"
	made.Parent = viewport
	broken = made
	for _, change in early do
		Minimap.cover(change[1], change[2])
	end
	table.clear(early)
	local cframe, size = model:GetBoundingBox()
	mapMiddle = cframe.Position
	mapSpan = math.max(size.X, size.Z) * 1.04
	focus = mapMiddle
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local height = ZOOM / 2 / math.tan(math.rad(FOV / 2))
	camera.CFrame = CFrame.lookAt(focus + Vector3.yAxis * height, focus, -Vector3.zAxis)
	camera.Parent = viewport
	view = camera
	viewport.CurrentCamera = camera
	viewport.Parent = holder
end

function Minimap.start(_self)
	local map = Hud.parts().minimap
	cone, markerTemplate = map.cone, map.marker
	holder = map.frame
	RunService.RenderStepped:Connect(glide)
	RunService.RenderStepped:Connect(drawPreview)
	local model = ReplicatedStorage:WaitForChild("MinimapMap", 30)
	if model then
		draw(model :: Model)
	end
	RunService.RenderStepped:Connect(function() -- the picture follows us
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = view
		if camera then
			-- zoomed: around us, as far as they set it; fixed: all of the map, held still
			if MinimapSettings.zoomed and root then
				ZOOM = MinimapSettings.zoom
				focus = Vector3.new(root.Position.X, mapMiddle.Y, root.Position.Z)
			else
				ZOOM = mapSpan
				focus = mapMiddle
			end
			local height = ZOOM / 2 / math.tan(math.rad(FOV / 2))
			camera.CFrame = CFrame.lookAt(focus + Vector3.yAxis * height, focus, if flipped then Vector3.zAxis else -Vector3.zAxis)
		end
	end)
	-- the scan line (a band with its line along the bottom) goes down the map, over and over
	local scan: Frame = map.scan
	local band = scan.Size.Y.Scale
	RunService.RenderStepped:Connect(function()
		local t = os.clock() % (SCAN_TIME + SCAN_PAUSE)
		-- the line is the band's bottom edge: from the top of the map (band above it) to the bottom
		local edge = math.min(t / SCAN_TIME, 1)
		scan.Position = UDim2.fromScale(0, edge - band)
		scan.Visible = holder.Visible and t <= SCAN_TIME
	end)
	while true do
		holder.Visible = os.clock() - heard < STALE and Hud.picked()
		task.wait(0.2)
	end
end

return Minimap
