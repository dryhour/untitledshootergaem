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

local SIZE = 220 -- pixels across
local FOV = 8 -- narrow and far away, so there is next to no perspective
local STALE = 1 -- seconds without news and the dots go
local MAP_TRANSPARENCY = 0.85 -- of the map picture, so the design shows through
local TEXTURE_TRANSPARENCY = 0.9 -- of the design's Texture behind it
local SCAN_TIME = 3 -- seconds for the scan line to go from the top to the bottom
local SCAN_PAUSE = 0.6 -- and the wait before it starts again
local GLIDE = 14 -- how fast the dots catch up with the news (per second; higher is snappier)
local MARK_ZOOM = 110 -- the picture width (studs) at which marks are their normal size; closer than that they grow
local CONE_ANGLE = 70 -- degrees our view cone spans
local CONE_RAYS = 25 -- rays it is drawn with
local CONE_LENGTH = 0.3 -- of the map's width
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
local cone: GuiObject? = nil -- our view cone, on our own dot: the design's ViewConeHolder, or one built here
local coneDesigned = false
local sites: { { part: BasePart, label: TextLabel } } = {} -- a letter on each bomb site

local pings: { { frame: Frame, scale: UIScale, position: Vector3, expires: number } } = {} -- see Minimap.ping
local PING_COLOR = Color3.fromRGB(255, 225, 90)
local PING_SIZE = 16

-- The design's PlayerMarkerHolder (with its PlayerMarker): copied for every character on the map.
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

-- A cone is a fan of thin rays from a dot, fading out with distance.
local function coneFrame(color: Color3, length: number, strength: number): Frame
	local made = Instance.new("Frame")
	made.Name = "ViewCone"
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Size = UDim2.fromOffset(0, 0)
	made.BackgroundTransparency = 1
	made.ZIndex = 2
	made.Visible = false
	made.Parent = holder
	for i = 0, CONE_RAYS - 1 do
		local along = i / (CONE_RAYS - 1)
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5) -- every ray starts at the dot, in the middle of the cone's frame
		ray.Size = UDim2.new(length, 0, 0, 4)
		ray.Rotation = (along - 0.5) * CONE_ANGLE
		ray.BackgroundColor3 = color
		ray.BorderSizePixel = 0
		ray.ZIndex = 2
		ray.Parent = made
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, strength),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = ray
	end
	return made
end

local function buildCone()
	cone = coneFrame(Color3.new(1, 1, 1), CONE_LENGTH, 0.35)
end

-- A teammate's cone is made the same way as ours: a copy of the design's ViewConeHolder, or the one built here.
local function teammateCone(): GuiObject
	local made: GuiObject
	if coneDesigned and cone then
		made = cone:Clone()
		made.Name = "ViewCone"
		local smaller = Instance.new("UIScale")
		smaller.Scale = OTHERS_CONE
		smaller.Parent = made
		made.Parent = holder
	else
		made = coneFrame(Color3.new(1, 1, 1), CONE_LENGTH, 0.35)
	end
	made.Visible = false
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
local siteTemplate: TextLabel? = nil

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
			local label: TextLabel
			if siteTemplate then
				label = siteTemplate:Clone()
			else
				label = Instance.new("TextLabel")
				label.AnchorPoint = Vector2.new(0.5, 0.5)
				label.Size = UDim2.fromOffset(40, 40)
				label.BackgroundTransparency = 1
				label.Font = Enum.Font.GothamBlack
				label.TextSize = 22
				label.TextColor3 = Color3.new(1, 1, 1)
				label.TextStrokeTransparency = 0.3
			end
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
				if not coneDesigned then
					teammate.Size = UDim2.fromOffset(holder.AbsoluteSize.X * OTHERS_CONE, 0)
				end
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
				if not coneDesigned then
					shown.Size = UDim2.fromOffset(holder.AbsoluteSize.X, 0)
				end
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
	-- MainHud.Minimap (see Hud), or a plain panel when the design has none
	local designed = Hud.find("Minimap")
	if designed and designed:IsA("Frame") then
		holder = designed
		-- PlayerMarkerHolder is the template for the characters' marks (the view cone is the design's own ViewConeHolder)
		local sample = holder:FindFirstChild("PlayerMarkerHolder") :: GuiObject?
		if sample then
			sample.Visible = false
			markerTemplate = sample
		end
		local texture = holder:FindFirstChild("Texture") :: ImageLabel?
		if texture then
			texture.ImageTransparency = TEXTURE_TRANSPARENCY
		end
		holder.ClipsDescendants = true
		local designedSite = holder:FindFirstChild("SiteLabel")
		if designedSite and designedSite:IsA("TextLabel") then
			designedSite.Visible = false
			siteTemplate = designedSite
		end
		local trim = holder:FindFirstChild("Trim") :: GuiObject?
		if trim then
			trim.ZIndex = 4 -- over the map
		end
	else
		holder = UI.panel(Hud.gui(), { Position = UDim2.fromOffset(16, 64), Size = UDim2.fromOffset(SIZE, SIZE) })
		holder.BackgroundColor3 = Color3.fromRGB(25, 28, 34)
		holder.BackgroundTransparency = 0.2
	end
	holder.Visible = false
	local designedCone = holder:FindFirstChild("ViewConeHolder")
	if designedCone and designedCone:IsA("GuiObject") then
		designedCone.Visible = false
		designedCone.ZIndex = 2
		cone = designedCone
		coneDesigned = true
	else
		buildCone()
	end
	RunService.RenderStepped:Connect(glide)
	local model = ReplicatedStorage:WaitForChild("MinimapMap", 30)
	if model then
		draw(model :: Model)
	end
	-- the scan line (MainHud.Minimap.ScanLine, a band with its line along the bottom) goes down the map, over and over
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
	local scan = holder:FindFirstChild("ScanLine") :: GuiObject?
	if scan then
		local band = scan.Size.Y.Scale
		scan.ZIndex = 3
		RunService.RenderStepped:Connect(function()
			local t = os.clock() % (SCAN_TIME + SCAN_PAUSE)
			-- the line is the band's bottom edge: from the top of the map (band above it) to the bottom
			local edge = math.min(t / SCAN_TIME, 1)
			scan.Position = UDim2.fromScale(0, edge - band)
			scan.Visible = holder.Visible and t <= SCAN_TIME
		end)
	end
	while true do
		holder.Visible = os.clock() - heard < STALE and Hud.picked()
		task.wait(0.2)
	end
end

return Minimap
