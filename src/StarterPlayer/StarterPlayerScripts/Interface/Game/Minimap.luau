-- The map in the top left, seen from above, with a dot for everyone our side can see and a square for the
-- bomb (MinimapService decides what that is). The picture is a see-through floor plan drawn from the server's
-- copy of the map (see drawPlan), with the cover (crates and breakable walls) on it; cover that has been blown
-- up shows as what is left of it on this client (CoverController). Abilities that cover ground for a while
-- (smoke, mud, crackers, the Flame and Water Walls) show as a ring or a line (see zones).
-- The map is turned round when our side starts at its top, so our side is always at the bottom. Teammates show
-- the way they look, in a cone like our own, and our side's drones, cameras and charges show as lettered
-- squares (the other side's, while one of us can see them).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Hud = require(script.Parent.Hud)
local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local MinimapSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MinimapSettings"))
local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

local FOV = 8 -- narrow and far away, so there is next to no perspective
local STALE = 1 -- seconds without news and the dots go
-- The map is drawn as a floor plan you can see through, like a callout map: where you can walk is dark, with a
-- line round all of its edges, and there is nothing at all where the walls are or outside the map. The bomb sites
-- are khaki ("A Site" on them), and the spawns, the map's named areas (its Callouts) and signs are written on it.
local PLAN_STUDS = 1 -- studs to a pixel of the floor plan
local PLAN_MOST = 1024 -- pixels across it, at most
local GROUND = { 52, 53, 56, 0.72 } -- red, green, blue, and how solid
local SITE_GROUND = { 112, 108, 82, 0.85 }
-- Raised ground (catwalks, ramps, anything in Ramps) is a darker grey the higher it is: RAISED_LOW just above
-- the ground, down to RAISED_HIGH at RAISED_SPAN studs or more. Slopes go from one to the other.
local RAISED_LOW = { 44, 45, 48, 0.8 }
local RAISED_HIGH = { 24, 25, 28, 0.88 }
local RAISED_SPAN = 12
local EDGE = { 235, 235, 235, 1 }
local LINE = { 45, 150, 255, 1 } -- the ziplines
-- A wall part only stands in the way where it starts at most WALL_FROM studs above the ground under it (else it is
-- a roof, and the path under it shows) and rises more than STEP_UP above it (else it is under a catwalk).
local WALL_FROM = 5
local STEP_UP = 2
-- How far up a player can get from where they stand (a 4 stud jump, or a hop up off a crate). A "wall" no taller
-- than this over the ground is somewhere to stand, and ground that can't be got to from a spawn this way (a step
-- up of at most LEDGE at a time, any drop down) is left off the map.
local LEDGE = 6.5
-- Cover (crates and breakable walls), drawn on the plan: a line round it like the walls' (EDGE), light grey inside.
local COVER_EDGE = { 118, 119, 124, 0.9 }
local COVER_INSIDE = { 80, 81, 86, 0.9 }
local COVER = Color3.fromRGB(80, 81, 86) -- without a floor plan: crates; breakable walls are HALF_COVER
local HALF_COVER = Color3.fromRGB(80, 81, 86)
-- Without a floor plan (an EditableImage could not be had) the parts are drawn instead, by folder.
local SHADES = {
	Floor = Color3.fromRGB(52, 53, 56),
	Spawns = Color3.fromRGB(52, 53, 56),
	Ramps = Color3.fromRGB(66, 67, 70),
	Walls = Color3.fromRGB(200, 200, 200),
}
local SITE = Color3.fromRGB(112, 108, 82)
-- Every name on the map (sites, spawns, named areas, signs) is written the same way: light grey with a dark edge so
-- it reads over any floor, NAME_HEIGHT of the whole map's height: they are part of the map, so they grow as it is zoomed in.
local NAME_COLOR = Color3.fromRGB(190, 191, 195)
local NAME_HEIGHT = 0.032
-- on the small minimap, the least and the most of its height: zoomed far out they can still be read, and zoomed far in they don't fill it
local NAME_LEAST, NAME_MOST = 0.036, 0.13
local NAME_WIDE = 4 -- how wide a name's box is, in minimaps: more than any needs, so only its height sizes it
local NAME_FADE = 0.1
local NAME_EDGE = 0.45 -- how see-through the dark edge round each letter is
local SCAN_TIME = 3 -- seconds for the scan line to go from the top to the bottom
local SCAN_PAUSE = 0.6 -- and the wait before it starts again
local GLIDE = 14 -- how fast teammates' cones turn to where they were last said to look (per second)
-- The dots go in a straight line from where they are drawn to where they were last said to be, taking as long as
-- the news takes to come (newsGap, about MinimapService.EVERY), so they keep moving between news rather than
-- rushing there and stopping. Further than SNAP studs is a jump, made at once.
local SNAP = 40
local newsGap = 0.15
local MARK_ZOOM = 110 -- the picture width (studs) at which marks are their normal size; closer than that they grow
local BELOW_TOP_BAR = 10 -- pixels the corner minimap keeps under Roblox's top bar (its buttons)
local OWN_Z = 4 -- our own dot is drawn over everybody else's (3)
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
type Grid = { width: number, height: number, origin: Vector2, step: number }
-- The floor plan's pixels without the cover, and the cover to draw on them again whenever some of it breaks.
local planCover: {
	editable: EditableImage,
	grid: Grid,
	kinds: buffer,
	tops: buffer, -- how high the floor you can walk on is, at each pixel
	-- 1 where sight stops: walls and off the map (`walls`), and cover you can't see over (crates; not the low
	-- breakable walls). One byte to read per step of a sight ray.
	blocks: buffer,
	walls: buffer,
	base: buffer,
	pixels: buffer,
	parts: { [string]: BasePart }, -- the map's cover, by where it is (keyOf)
	remains: { [string]: { { cframe: CFrame, size: Vector3 } } }, -- what is left of the broken ones
}? = nil
local paintCover: () -> () -- draws it (below)
-- Cover breaks come in bursts (a grenade breaks several blocks at once): each marks the plan to be drawn again,
-- and it is drawn once, on the next frame, however many there were.
local coverChanged = false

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
	from: Vector3, -- where it was when the news of `target` came
	since: number, -- and when (os.clock)
	size: number,
	square: boolean,
	cone: GuiObject?, -- a teammate's view cone
	look: Vector3?, -- where it points now
	aim: Vector3?, -- where it is going to
}
local marks: { [string]: Mark } = {} -- what is drawn, by who it is (or "bomb"); they glide to each new spot
local cone: GuiObject -- our view cone, on our own dot
local conesShown = true -- the cones, until the sight is drawn instead (see drawSight)

local pings: { { frame: Frame, scale: UIScale, position: Vector3, expires: number } } = {} -- see Minimap.ping
-- Where people died: a cross, red for theirs and blue for ours, by the server's number for that death. Drawn under
-- the dots and pings (2: over the floor plan, which was there first, and under them at 3 and 4).
local crosses: { [string]: { frame: Frame, scale: UIScale, position: Vector3 } } = {}
local CROSS_SIZE = 10
local CROSS_OURS = Color3.fromRGB(70, 150, 255)
local CROSS_THEIRS = Color3.fromRGB(235, 60, 60)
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

-- A cross where somebody died.
local function cross(ally: boolean): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Death"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(CROSS_SIZE, CROSS_SIZE)
	frame.BackgroundTransparency = 1
	frame.ZIndex = 2
	for _, turn in { 45, -45 } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.new(1.3, 0, 0, 3)
		bar.Rotation = turn
		bar.BackgroundColor3 = if ally then CROSS_OURS else CROSS_THEIRS
		bar.BorderSizePixel = 0
		bar.ZIndex = 2
		bar.Parent = frame
	end
	frame.Parent = holder
	return frame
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

-- The open map (M, MinimapController): the minimap made big in the middle of the screen, showing all of the map,
-- where a point can be pinged (Z, PingController). It is moved into a screen of its own, over every other one, with
-- the rest of the screen dimmed behind it.
local OPEN_SIZE = 2 / 3 -- of the screen's height
local OPEN_ORDER = 100 -- over every other screen (the highest of the rest is 40)
local DIM = 0.45 -- how see-through the dark over the rest of the screen is
local opened = false
local overlay: ScreenGui? = nil
local closedLook: { any } = {}
local openListeners: { (boolean) -> () } = {}

function Minimap.isOpen(): boolean
	return opened
end

-- Whether the map can be opened: it is showing (in a match, with news from the server).
function Minimap.canOpen(): boolean
	return holder ~= nil and holder.Visible
end

function Minimap.setOpen(open: boolean)
	if not holder or opened == open then
		return
	end
	opened = open
	if open then
		local screen = overlay
		if not screen then
			local made = Instance.new("ScreenGui")
			made.Name = "OpenMap"
			made.DisplayOrder = OPEN_ORDER
			made.IgnoreGuiInset = true
			made.ResetOnSpawn = false
			made.ZIndexBehavior = Enum.ZIndexBehavior.Global
			local dim = Instance.new("Frame")
			dim.Name = "Dim"
			dim.Size = UDim2.fromScale(1, 1)
			dim.BackgroundColor3 = Color3.new(0, 0, 0)
			dim.BackgroundTransparency = DIM
			dim.BorderSizePixel = 0
			dim.Active = true -- clicks stop here, not on what is behind
			dim.ZIndex = 0
			dim.Parent = made
			made.Parent = player:WaitForChild("PlayerGui")
			overlay = made
			screen = made
		end
		closedLook = { holder.AnchorPoint, holder.Position, holder.Size, holder.Parent }
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(OPEN_SIZE, OPEN_SIZE)
		holder.Parent = screen
		screen.Enabled = true
	else
		holder.AnchorPoint, holder.Position, holder.Size = closedLook[1], closedLook[2], closedLook[3]
		holder.Parent = closedLook[4]
		local screen = overlay
		if screen then
			screen.Enabled = false
		end
	end
	for _, listener in openListeners do
		task.spawn(listener, open)
	end
end

-- Calls `listener(open)` whenever the map is opened or closed.
function Minimap.onOpenChanged(listener: (boolean) -> ())
	table.insert(openListeners, listener)
end

-- Calls `listener` when the map is clicked (or tapped): the open map, or the minimap in the corner with the mouse
-- free. Where, is Minimap.pointed().
local clickListeners: { () -> () } = {}
local tappedAt: Vector2? = nil -- where it was last touched
function Minimap.onClicked(listener: () -> ())
	table.insert(clickListeners, listener)
end

-- Where in the world the mouse is pointing on the map (open, or the one in the corner): on the floor you can walk on
-- there (under any roof), or nil when the mouse is off it.
function Minimap.pointed(): Vector3?
	if not holder or not holder.Visible then
		return nil
	end
	local size = holder.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return nil
	end
	-- the mouse is measured from the top of the screen, the map from under Roblox's bar at the top
	local mouse = if tappedAt and Keybinds.device() == "Touch" then tappedAt else UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	local at = (mouse - holder.AbsolutePosition) / size - Vector2.new(0.5, 0.5)
	if math.abs(at.X) > 0.5 or math.abs(at.Y) > 0.5 then
		return nil
	end
	if flipped then
		at = -at
	end
	local x, z = focus.X + at.X * ZOOM, focus.Z + at.Y * ZOOM
	local y = mapMiddle.Y
	local state = planCover
	if state then
		local grid = state.grid
		local i, j = math.floor((x - grid.origin.X) / grid.step), math.floor((z - grid.origin.Y) / grid.step)
		if i < 0 or j < 0 or i >= grid.width or j >= grid.height then
			return nil
		end
		local spot = j * grid.width + i
		if buffer.readu8(state.kinds, spot) == 0 then
			return nil -- a wall, or off the map
		end
		y = buffer.readf32(state.tops, spot * 4)
	end
	return Vector3.new(x, y, z)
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

-- A ring on the map: how far what is being placed will reach round `center`. Shown while asked for each frame.
local previewRound = { frame = nil :: Frame?, center = Vector3.zero, radius = 0, asked = -math.huge }
function Minimap.previewRing(center: Vector3, radius: number, color: Color3)
	if not holder then
		return
	end
	local ring = previewRound.frame
	if not ring then
		local new = Instance.new("Frame")
		new.Name = "AbilityPreviewRing"
		new.AnchorPoint = Vector2.new(0.5, 0.5)
		new.BackgroundTransparency = 0.85
		new.BorderSizePixel = 0
		new.ZIndex = 4
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = new
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Parent = new
		new.Parent = holder
		previewRound.frame = new
		ring = new
	end
	(ring :: Frame).BackgroundColor3 = color;
	((ring :: Frame):FindFirstChildOfClass("UIStroke") :: UIStroke).Color = color
	previewRound.center, previewRound.radius, previewRound.asked = center, radius, os.clock()
end

local function drawRing()
	local ring = previewRound.frame
	if not ring then
		return
	end
	ring.Visible = os.clock() - previewRound.asked < 0.15
	if ring.Visible then
		local size = holder.AbsoluteSize
		local at, side = place(previewRound.center), place(previewRound.center + Vector3.xAxis * previewRound.radius)
		local across = Vector2.new((side.X.Scale - at.X.Scale) * size.X, (side.Y.Scale - at.Y.Scale) * size.Y).Magnitude * 2
		ring.Position, ring.Size = at, UDim2.fromOffset(across, across)
	end
end

-- The ability was put away: its line and outline go now, not when they stop being asked for.
function Minimap.clearPreview()
	previewAsked, boxAsked = -math.huge, -math.huge
	previewRound.asked = -math.huge
	if previewRound.frame then
		previewRound.frame.Visible = false
	end
	for _, line in boxLines do
		line.Visible = false
	end
	if previewLine and previewEnd then
		previewLine.Visible, previewEnd.Visible = false, false
	end
end

local function drawPreview()
	drawBox()
	drawRing()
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

-- Abilities that cover ground for a while (MinimapService): a ring for a zone (smoke, mud, crackers) and a line
-- for a wall (the Flame and Water Walls), in the ability's colour, kept where they are each frame as the map
-- moves. A zone's ring is our side's colour or theirs (smoke: its own).
local ZONE_LOOKS = { -- colour, and how see-through
	Smoke = { Color3.fromRGB(215, 218, 224), 0.35 },
	Mud = { Color3.fromRGB(150, 112, 74), 0.45 },
	Fog = { Color3.fromRGB(235, 238, 242), 0.5 },
	FogPink = { Color3.fromRGB(255, 96, 178), 0.35 },
	Crackers = { Color3.fromRGB(255, 125, 60), 0.55 },
	Airstrike = { Color3.fromRGB(255, 60, 50), 0.45 },
	Eye = { Color3.fromRGB(235, 242, 250), 0.85 },
	FlameWall = { Color3.fromRGB(255, 125, 40), 0 },
	WaterWall = { Color3.fromRGB(70, 165, 255), 0 },
	Coffin = { Color3.fromRGB(214, 168, 110), 0 },
	WaterWallDown = { Color3.fromRGB(70, 165, 255), 0.6 },
}
type Zone = { ring: Frame?, lines: { Frame }, color: Color3, fade: number, position: Vector3, shown: Vector3, radius: number?, points: { Vector3 }? }
local zones: { [string]: Zone } = {}

local function zoneFor(key: string, thing: any)
	local look = ZONE_LOOKS[thing.kind] or { Color3.new(1, 1, 1), 0.5 }
	local zone = zones[key]
	if not zone then
		zone = { lines = {}, color = look[1], fade = look[2], position = thing.position, shown = thing.position }
		zones[key] = zone
	end
	local made = zone :: Zone
	made.color, made.fade = look[1], look[2]
	made.position, made.radius, made.points = thing.position, thing.radius, thing.points
	if thing.radius and not made.ring then
		local ring = Instance.new("Frame")
		ring.Name = "AbilityZone"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BorderSizePixel = 0
		ring.ZIndex = 3
		ring.Parent = holder
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 1.5
		stroke.Parent = ring
		made.ring = ring
	end
	local ring = made.ring
	if ring then
		ring.BackgroundColor3 = made.color
		ring.BackgroundTransparency = math.max(made.fade, 0.35)
		local stroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke
		stroke.Color = if thing.ally == nil then made.color elseif thing.ally then UI.Ours else UI.Theirs
	end
end

local function dropZone(zone: Zone)
	if zone.ring then
		zone.ring:Destroy()
	end
	for _, line in zone.lines do
		line:Destroy()
	end
end

local function drawZones()
	local size = holder.AbsoluteSize
	for _, zone in zones do
		local ring = zone.ring
		if ring and zone.radius then
			zone.shown = zone.shown:Lerp(zone.position, 0.2) -- (the Eye's moves)
			ring.Position = place(zone.shown)
			ring.Size = UDim2.fromScale(zone.radius * 2 / ZOOM, zone.radius * 2 / ZOOM)
		end
		local points = zone.points or {}
		for i = #zone.lines + 1, #points - 1 do
			local line = Instance.new("Frame")
			line.Name = "AbilityWall"
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.BorderSizePixel = 0
			line.ZIndex = 3
			line.Parent = holder
			zone.lines[i] = line
		end
		for i, line in zone.lines do
			local a, b = points[i], points[i + 1]
			line.Visible = a ~= nil and b ~= nil
			if a and b then
				local pa, pb = place(a), place(b)
				local from = Vector2.new(pa.X.Scale * size.X, pa.Y.Scale * size.Y)
				local to = Vector2.new(pb.X.Scale * size.X, pb.Y.Scale * size.Y)
				local middle, span = (from + to) / 2, to - from
				line.Position = UDim2.fromOffset(middle.X, middle.Y)
				line.Size = UDim2.fromOffset(span.Magnitude + 3, 3)
				line.Rotation = math.deg(math.atan2(span.Y, span.X))
				line.BackgroundColor3 = zone.color
				line.BackgroundTransparency = zone.fade
			end
		end
	end
end

function Minimap.set(allies: { any }, enemies: { any }, bomb: Vector3?, abilities: { any }?, deaths: { any }?)
	if not holder then
		return
	end
	local now = os.clock()
	if now - heard < 1 then -- (not the first news after a gap)
		newsGap = math.clamp(newsGap + (now - heard - newsGap) * 0.25, 0.05, 0.5)
	end
	heard = now
	local dead: { [string]: boolean } = {}
	for _, death in deaths or {} do
		local key = tostring(death.id)
		dead[key] = true
		if not crosses[key] then
			local frame = cross(death.ally == true)
			crosses[key] = { frame = frame, scale = scaled(frame), position = death.position }
		end
	end
	for key, made in crosses do
		if not dead[key] then
			made.frame:Destroy()
			crosses[key] = nil
		end
	end
	local seen: { [string]: boolean } = {}
	local function add(key: string, position: Vector3, color: Color3, size: number, square: boolean?, letter: string?): Mark
		seen[key] = true
		local mark = marks[key]
		if not mark then
			local made = dot(square ~= true)
			mark = { frame = made, scale = scaled(made), position = position, target = position, from = position, since = now, size = size, square = square == true }
			marks[key] = mark
		end
		local made = mark :: Mark
		-- from where it is drawn now to the new spot, over the time until the next news; a jump (a respawn) is made
		-- at once
		made.from = if (position - made.position).Magnitude > SNAP then position else made.position
		made.since = now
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
		if ally.id == player.UserId and made.frame.ZIndex ~= OWN_Z then
			-- our own dot over our teammates' (theirs are at 3)
			made.frame.ZIndex = OWN_Z
			for _, part in made.frame:GetDescendants() do
				if part:IsA("GuiObject") then
					part.ZIndex = OWN_Z
				end
			end
		end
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
	local zoned: { [string]: boolean } = {}
	for _, thing in abilities or {} do
		if thing.radius or thing.points then
			zoned["z" .. thing.id] = true
			zoneFor("z" .. thing.id, thing)
		end
		if thing.kind == "Eye" or not (thing.radius or thing.points) then
			local letter = if thing.kind == "Dropcam" then "C" elseif thing.kind == "Drone" then "D" elseif thing.kind == "Rift" then "R" elseif thing.kind == "BearTrap" then "T" elseif thing.kind == "FogCanister" then "F" elseif thing.kind == "Ghost" then "G" elseif thing.kind == "Eye" then "E" else "X"
			add("m" .. thing.id, thing.position, if thing.ally then UI.Ours else UI.Theirs, 11, true, letter)
		end
	end
	for key, zone in zones do
		if not zoned[key] then
			dropZone(zone)
			zones[key] = nil
		end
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

-- Our own ghost, while we are out as one (AbilityConfig.Experience).
local function ourGhost(): BasePart?
	for _, ghost in game:GetService("CollectionService"):GetTagged("GhostWalk") do
		if ghost:IsA("BasePart") and ghost:GetAttribute("DroneOwner") == player.UserId and ghost:IsDescendantOf(workspace) then
			return ghost
		end
	end
	return nil
end

-- Every frame: the dots glide to where they were last said to be (we are always exactly where we are), and the
-- view cone follows where we look.
local function glide(dt: number)
	updateFlip()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ours = "a" .. player.UserId
	local mine = marks[ours]
	local ghost, ghostKey = ourGhost(), `m{player.UserId}Ghost`
	local eyesAt = if ghost then marks[ghostKey] or mine else mine -- our view cone goes with our eyes
	local ease = 1 - math.exp(-dt * GLIDE)
	local now = os.clock()
	local scale = markScale()
	for key, mark in marks do
		if key == ours and root then
			mark.target = root.Position
			mark.position = root.Position
		elseif key == ghostKey and ghost then
			mark.target = ghost.Position
			mark.position = ghost.Position
		else
			mark.position = mark.from:Lerp(mark.target, math.min((now - mark.since) / newsGap, 1))
		end
		local at = place(mark.position)
		mark.frame.Position = at
		mark.scale.Scale = scale
		-- off the picture is out of sight
		mark.frame.Visible = at.X.Scale > 0.02 and at.X.Scale < 0.98 and at.Y.Scale > 0.02 and at.Y.Scale < 0.98
		local teammate = mark.cone
		if teammate and mark.aim then
			local look = (mark.look or mark.aim):Lerp(mark.aim, ease)
			mark.look = look
			teammate.Visible = conesShown and mark.frame.Visible and Vector2.new(look.X, look.Z).Magnitude > 0.01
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
			ping.scale.Scale = scale
			ping.frame.Visible = at.X.Scale > 0.02 and at.X.Scale < 0.98 and at.Y.Scale > 0.02 and at.Y.Scale < 0.98
		end
	end
	local shown = cone
	if shown then
		local camera = workspace.CurrentCamera
		shown.Visible = conesShown and eyesAt ~= nil and eyesAt.frame.Visible and camera ~= nil
		if shown.Visible and camera then
			shown.Position = eyesAt.frame.Position
			local look = camera.CFrame.LookVector
			local flat = Vector2.new(look.X, look.Z)
			if flat.Magnitude > 0.01 then
				-- north (-Z) is up the picture, so the screen's y is the world's Z
				shown.Rotation = math.deg(math.atan2(flat.Y, flat.X)) + (if flipped then 180 else 0)
			end
		end
	end
end

-- Draws a part of the picture flat, in the shade for its kind, so its shape reads from above.
local function paint(part: BasePart, kind: string?)
	if kind == "Floor" and string.match(part.Name, "Site$") then
		part.Color = SITE
	elseif kind == "Cover" then
		part.Color = if string.find(part.Name, "Half") then HALF_COVER else COVER
	else
		part.Color = SHADES[kind or ""] or COVER
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0
	part.CastShadow = false
end

local function keyOf(part: BasePart): string
	local p, s = part.Position, part.Size
	return string.format("%.1f %.1f %.1f %.1f %.1f %.1f", p.X, p.Y, p.Z, s.X, s.Y, s.Z)
end

-- Called by MinimapController for CoverController: `block` was broken and `standing` is what is left of it,
-- or with nil every block is whole again.
function Minimap.cover(block: BasePart?, standing: { BasePart }?)
	local state = planCover
	if state then -- drawn on the floor plan
		if not block then
			table.clear(state.remains)
		elseif state.parts[keyOf(block)] then
			local pieces = {}
			for _, piece in standing or {} do
				if piece.Parent then
					table.insert(pieces, { cframe = piece.CFrame, size = piece.Size })
				end
			end
			state.remains[keyOf(block)] = pieces
		end
		coverChanged = true
		return
	end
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
			paint(copy, "Cover")
			copy.Parent = into
			table.insert(drawn, copy)
		end
	end
	remains[key] = drawn
end

-- The names written on the map (see NAME_COLOR), and where in the world each goes.
local names: { { label: TextLabel, position: Vector3, site: boolean } } = {}

-- Where to write each name, near where it was put, so that in the whole-map view it lies on the map (not over its
-- lines or off its edge) and not on another name: the nearest spot within 60 studs that does best at both.
local NAME_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local function fitNames(list: { { text: string, at: Vector3, site: boolean } }): { Vector3 }
	local state = planCover
	local spots: { Vector3 } = {}
	if not state then
		for k, item in list do
			spots[k] = item.at
		end
		return spots
	end
	local grid, kinds, base, pixels = state.grid, state.kinds, state.base, state.pixels
	local tall = NAME_HEIGHT * mapSpan -- studs, in the whole-map view
	-- open floor: walkable, and no cover drawn there (where the painted pixels differ from the plan without cover)
	local function onGround(x: number, z: number): boolean
		local i, j = math.floor((x - grid.origin.X) / grid.step), math.floor((z - grid.origin.Y) / grid.step)
		if i < 0 or j < 0 or i >= grid.width or j >= grid.height then
			return false
		end
		local at = j * grid.width + i
		return buffer.readu8(kinds, at) ~= 0 and buffer.readu32(pixels, at * 4) == buffer.readu32(base, at * 4)
	end
	local params = Instance.new("GetTextBoundsParams")
	params.Font = NAME_FONT
	params.Size = 100
	params.Width = 100000
	local taken: { { x: number, z: number, w: number, h: number } } = {}
	-- the sites first, as they always show, then the longest: they have the fewest places to go
	local order = {}
	for k in list do
		table.insert(order, k)
	end
	table.sort(order, function(a, b)
		if list[a].site ~= list[b].site then
			return list[a].site
		end
		return #list[a].text > #list[b].text
	end)
	for _, k in order do
		local item = list[k]
		params.Text = item.text
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		local wide = (if ok then bounds.X / 100 else #item.text * 0.62) * tall + 2 * grid.step
		local high = tall + 2 * grid.step
		local function score(x: number, z: number): number
			local count = 0
			for across = -4, 4 do
				for down = -1, 1 do
					if onGround(x + across / 4 * wide / 2, z + down * high / 2) then
						count += 1
					end
				end
			end
			for _, box in taken do
				if math.abs(x - box.x) * 2 < wide + box.w and math.abs(z - box.z) * 2 < high + box.h then
					count -= 30
				end
			end
			-- every pixel under the name, for cover: a thin breakable wall slips between the samples above
			local i0, i1 = math.floor((x - wide / 2 - grid.origin.X) / grid.step), math.floor((x + wide / 2 - grid.origin.X) / grid.step)
			local j0, j1 = math.floor((z - high / 2 - grid.origin.Y) / grid.step), math.floor((z + high / 2 - grid.origin.Y) / grid.step)
			for j = math.max(j0, 0), math.min(j1, grid.height - 1) do
				for i = math.max(i0, 0), math.min(i1, grid.width - 1) do
					local at = j * grid.width + i
					if buffer.readu32(pixels, at * 4) ~= buffer.readu32(base, at * 4) then
						return count - 30
					end
				end
			end
			return count
		end
		local best, most = item.at, score(item.at.X, item.at.Z)
		for reach = 3, 60, 3 do
			if most == 27 then
				break
			end
			for turn = 0, 23 do
				local angle = turn / 24 * 2 * math.pi
				local x, z = item.at.X + math.cos(angle) * reach, item.at.Z + math.sin(angle) * reach
				local count = score(x, z)
				if count > most then
					best, most = Vector3.new(x, item.at.Y, z), count
				end
			end
		end
		spots[k] = best
		table.insert(taken, { x = best.X, z = best.Z, w = wide, h = high })
	end
	return spots
end

local function writeNames(model: Model)
	local folder = model:FindFirstChild("Labels")
	local list = {}
	for _, value in if folder then folder:GetChildren() else {} do
		if value:IsA("Vector3Value") then
			table.insert(list, { text = value.Name, at = value.Value, site = value:GetAttribute("Kind") == "Site" })
		end
	end
	local spots = fitNames(list)
	for k, item in list do
		local label = Instance.new("TextLabel")
		label.Name = "Name"
		label:SetAttribute("NoGlitch", true) -- it is moved and sized each frame, so Glitch must not wrap it
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromScale(NAME_WIDE, NAME_HEIGHT)
		label.ZIndex = 2 -- under the dots
		label.Text = item.text
		label.TextScaled = true
		label.TextColor3 = NAME_COLOR
		label.TextTransparency = NAME_FADE
		label.TextStrokeColor3 = Color3.new(0, 0, 0)
		label.TextStrokeTransparency = NAME_EDGE
		label.FontFace = NAME_FONT
		label.Parent = holder
		table.insert(names, { label = label, position = spots[k], site = item.site })
	end
end

-- The floor plan, and the middle and size (studs) of the ground it covers.
local plan: ImageLabel? = nil
local planMiddle = Vector3.zero
local planSize = Vector2.zero
local walkMiddle: Vector3? = nil -- the middle and size (studs, the longer way) of where you can walk on it
local walkSpan = 0

-- Calls `each(i, j, spot)` for every pixel of the plan the box covers seen from above, `spot` being the middle of
-- that pixel in the box's own space (at the box's height).
local function footprint(cframe: CFrame, size: Vector3, grid: Grid, each: (number, number, Vector3) -> ())
	local half = size / 2 + Vector3.one * 0.05 -- (a little over, so that a pixel right on the edge between two parts is in both)
	local right, up, look = cframe.RightVector, cframe.UpVector, cframe.LookVector
	local reachX = math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z
	local reachZ = math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
	local x, z, step, origin = cframe.Position.X, cframe.Position.Z, grid.step, grid.origin
	local fromI = math.max(0, math.floor((x - reachX - origin.X) / step))
	local toI = math.min(grid.width - 1, math.floor((x + reachX - origin.X) / step))
	local fromJ = math.max(0, math.floor((z - reachZ - origin.Y) / step))
	local toJ = math.min(grid.height - 1, math.floor((z + reachZ - origin.Y) / step))
	for j = fromJ, toJ do
		for i = fromI, toI do
			local spot = cframe:PointToObjectSpace(Vector3.new(origin.X + (i + 0.5) * step, cframe.Position.Y, origin.Y + (j + 0.5) * step))
			if math.abs(spot.X) <= half.X and math.abs(spot.Z) <= half.Z then
				each(i, j, spot)
			end
		end
	end
end

local function write(pixels: buffer, at: number, look: { number })
	buffer.writeu8(pixels, at, look[1])
	buffer.writeu8(pixels, at + 1, look[2])
	buffer.writeu8(pixels, at + 2, look[3])
	buffer.writeu8(pixels, at + 3, math.round(look[4] * 255))
end

-- Draws the cover on the plan again, from the plain floor: whole blocks, and what is left of broken ones.
function paintCover()
	local state = planCover
	if not state then
		return
	end
	coverChanged = false
	local grid, pixels, kinds = state.grid, state.pixels, state.kinds
	buffer.copy(pixels, 0, state.base, 0)
	local blocks = state.blocks
	buffer.copy(blocks, 0, state.walls, 0)
	for key, part in state.parts do
		local boxes = state.remains[key] or { { cframe = part.CFrame, size = part.Size } }
		local tall = not string.find(part.Name, "Half")
		for _, box in boxes do
			local half = box.size / 2
			footprint(box.cframe, box.size, grid, function(i, j, spot)
				local at = j * grid.width + i
				if tall then
					buffer.writeu8(blocks, at, 1)
				end
				if buffer.readu8(kinds, at) ~= 0 then
					local rim = math.abs(spot.X) > half.X - grid.step or math.abs(spot.Z) > half.Z - grid.step
					write(pixels, at * 4, if rim then COVER_EDGE else COVER_INSIDE)
				end
			end)
		end
	end
	state.editable:WritePixelsBuffer(Vector2.zero, Vector2.new(grid.width, grid.height), pixels)
end

-- How far `part` goes along the world's own axes, whichever way it is turned (ExtentsSize goes along the part's).
local function span(part: BasePart): Vector3
	local size = part.Size
	local right, up, look = part.CFrame.RightVector:Abs(), part.CFrame.UpVector:Abs(), part.CFrame.LookVector:Abs()
	return right * size.X + up * size.Y + look * size.Z
end

-- How high the top of `part` is over the plan's pixel at `spot` (in its own space): a wedge slopes up to its back.
local function topAt(part: BasePart, spot: Vector3): number
	local half = part.Size / 2
	if part:IsA("WedgePart") then
		local y = -half.Y + part.Size.Y * (spot.Z + half.Z) / part.Size.Z
		return part.CFrame:PointToWorldSpace(Vector3.new(spot.X, y, spot.Z)).Y
	end
	return part.Position.Y + span(part).Y / 2
end

-- Calls `each(i, j, top)` for every pixel of the plan the part covers seen from above, with how high its top is
-- there. Upright blocks and wedges are worked out from their shape; anything else (unions, meshes: Heaven's catwalk, a
-- wall with a window; stairs on a slope, and a slanted wall, which is a wedge on its side) by a ray down onto a copy
-- of it at the middle of each pixel, in `probe`.
local function traceTops(part: BasePart, grid: Grid, probe: WorldModel, each: (number, number, number) -> ())
	local upright = part.CFrame.UpVector.Y > 0.999
	if upright and (part:IsA("WedgePart") or (part:IsA("Part") and part.Shape == Enum.PartType.Block)) then
		footprint(part.CFrame, part.Size, grid, function(i, j, spot)
			each(i, j, topAt(part, spot))
		end)
		return
	end
	local copy = part:Clone()
	copy.CanQuery = true
	copy.Parent = probe
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { copy }
	local middle, extent, step, origin = part.Position, span(part), grid.step, grid.origin
	local above, down = middle.Y + extent.Y / 2 + 1, Vector3.new(0, -(extent.Y + 2), 0)
	local fromI = math.max(0, math.floor((middle.X - extent.X / 2 - origin.X) / step))
	local toI = math.min(grid.width - 1, math.floor((middle.X + extent.X / 2 - origin.X) / step))
	local fromJ = math.max(0, math.floor((middle.Z - extent.Z / 2 - origin.Y) / step))
	local toJ = math.min(grid.height - 1, math.floor((middle.Z + extent.Z / 2 - origin.Y) / step))
	for j = fromJ, toJ do
		for i = fromI, toI do
			local hit = probe:Raycast(Vector3.new(origin.X + (i + 0.5) * step, above, origin.Y + (j + 0.5) * step), down, params)
			if hit then
				each(i, j, hit.Position.Y)
			end
		end
	end
	copy:Destroy()
end

-- Draws the floor plan of the server's copy of the map (MinimapService): ground where there is floor or a spawn,
-- raised ground (Ramps) over it, shaded by its height, and walls taken out of both. A wall is only a wall where it
-- stands on the ground under it: roofs, high up, don't count, so the paths under them show, nor do walls under a
-- catwalk. The edge line only goes where the map stops (a wall, or the outside), so it is all one map, and the
-- cover is drawn on it (paintCover). Nil if it can't be drawn.
local function drawPlan(model: Model): ImageLabel?
	local cframe, size = model:GetBoundingBox()
	local step = math.max(PLAN_STUDS, math.max(size.X, size.Z) / (PLAN_MOST - 4))
	local width, height = math.ceil(size.X / step) + 4, math.ceil(size.Z / step) + 4 -- room for the edge line
	local origin = Vector2.new(cframe.Position.X - size.X / 2 - 2 * step, cframe.Position.Z - size.Z / 2 - 2 * step)
	local grid: Grid = { width = width, height = height, origin = origin, step = step }
	local ok, editable = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not ok or not editable then
		return nil
	end
	local kinds = buffer.create(width * height) -- 0 nothing, 1 ground, 2 a bomb site, 3 raised
	local tops = buffer.create(width * height * 4) -- how high the ground is there
	buffer.fill(tops, 0, 0) -- (written before it is read: every pixel with a kind has its height)
	-- the ground's height is that of the biggest floor: higher than that is raised
	local ground, most = 0, -1
	local floors, sites, walls, raised, cover = {}, {}, {}, {}, {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local folder = part:GetAttribute("Folder")
			if folder == "Floor" and string.match(part.Name, "Site$") then
				table.insert(sites, part)
			elseif folder == "Floor" or folder == "Spawns" then
				table.insert(floors, part)
				if folder == "Floor" and part.Size.X * part.Size.Z > most then
					ground, most = part.Position.Y + span(part).Y / 2, part.Size.X * part.Size.Z
				end
			elseif folder == "Walls" then
				table.insert(walls, part)
			elseif folder == "Ramps" then
				table.insert(raised, part)
			elseif folder == "Cover" then
				table.insert(cover, part)
			end
		end
	end
	-- what isn't a block is traced with rays (see traceTops), in a world of its own for the moment
	local probe = Instance.new("WorldModel")
	probe.Name = "MinimapProbe"
	probe.Parent = ReplicatedStorage
	local function lay(part: BasePart, kind: number, higherOnly: boolean)
		traceTops(part, grid, probe, function(i, j, top)
			local at = j * width + i
			if not higherOnly or buffer.readu8(kinds, at) == 0 or top > buffer.readf32(tops, at * 4) then
				buffer.writeu8(kinds, at, kind)
				buffer.writef32(tops, at * 4, top)
			end
		end)
	end
	for _, part in floors do
		lay(part, 1, false)
	end
	for _, part in sites do
		lay(part, 2, false)
	end
	-- walls low enough to stand on (LEDGE) are raised ground; the rest stand in the way. A map can say which a low wall is
	-- with the attribute Plan: "Wall" (nobody gets on it: the rail along the sea) or "Path" (a sill one climbs through).
	local standing = {}
	for i = #walls, 1, -1 do
		local part = walls[i]
		local said = part:GetAttribute("Plan")
		if said == "Path" or (said ~= "Wall" and part.Position.Y + span(part).Y / 2 <= ground + LEDGE) then
			table.insert(standing, table.remove(walls, i))
		end
	end
	for _, part in raised do
		lay(part, 3, true)
	end
	for _, part in standing do
		lay(part, 3, true)
	end
	for _, part in walls do
		local bottom, top = part.Position.Y - span(part).Y / 2, part.Position.Y + span(part).Y / 2
		traceTops(part, grid, probe, function(i, j)
			local at = j * width + i
			if buffer.readu8(kinds, at) ~= 0 then
				local under = buffer.readf32(tops, at * 4)
				if bottom <= under + WALL_FROM and top > under + STEP_UP then
					buffer.writeu8(kinds, at, 0)
				end
			end
		end)
	end
	probe:Destroy()
	-- only what can be got to from a spawn stays: out from them a pixel at a time, up at most LEDGE, down any way
	local reached = buffer.create(width * height)
	local queue = {}
	for _, part in floors do
		if part:GetAttribute("Folder") == "Spawns" then
			footprint(part.CFrame, part.Size, grid, function(i, j)
				local at = j * width + i
				if buffer.readu8(kinds, at) ~= 0 and buffer.readu8(reached, at) == 0 then
					buffer.writeu8(reached, at, 1)
					table.insert(queue, at)
				end
			end)
		end
	end
	if #queue > 0 then
		local head, count, last = 1, #queue, width * height - 1
		-- (each neighbour in turn, without a table for them: this runs for every pixel of the map)
		local function try(next: number, top: number)
			if next >= 0 and next <= last and buffer.readu8(reached, next) == 0 and buffer.readu8(kinds, next) ~= 0 then
				if buffer.readf32(tops, next * 4) - top <= LEDGE then
					buffer.writeu8(reached, next, 1)
					count += 1
					queue[count] = next
				end
			end
		end
		while head <= count do
			local at = queue[head]
			head += 1
			local i = at % width
			local top = buffer.readf32(tops, at * 4)
			if i > 0 then
				try(at - 1, top)
			end
			if i < width - 1 then
				try(at + 1, top)
			end
			try(at - width, top)
			try(at + width, top)
		end
		for at = 0, width * height - 1 do
			if buffer.readu8(reached, at) == 0 then
				buffer.writeu8(kinds, at, 0)
			end
		end
	end
	local pixels = buffer.create(width * height * 4)
	local function kindAt(i: number, j: number): number
		if i < 0 or j < 0 or i >= width or j >= height then
			return 0
		end
		return buffer.readu8(kinds, j * width + i)
	end
	local shade = { 0, 0, 0, 0 }
	local minI, maxI, minJ, maxJ = math.huge, -math.huge, math.huge, -math.huge
	for j = 0, height - 1 do
		for i = 0, width - 1 do
			local kind = kindAt(i, j)
			if kind ~= 0 then
				minI, maxI, minJ, maxJ = math.min(minI, i), math.max(maxI, i), math.min(minJ, j), math.max(maxJ, j)
				local look = if kind == 2 then SITE_GROUND else GROUND
				local up = buffer.readf32(tops, (j * width + i) * 4) - ground
				if kind ~= 2 and up > 0.75 then
					local t = math.clamp(up / RAISED_SPAN, 0, 1)
					for n = 1, 4 do
						shade[n] = RAISED_LOW[n] + (RAISED_HIGH[n] - RAISED_LOW[n]) * t
					end
					shade[1], shade[2], shade[3] = math.round(shade[1]), math.round(shade[2]), math.round(shade[3])
					look = shade
				end
				for dj = -1, 1 do
					for di = -1, 1 do
						if kindAt(i + di, j + dj) == 0 then
							look = EDGE
						end
					end
				end
				write(pixels, (j * width + i) * 4, look)
			end
		end
	end
	-- the ziplines (Lines: from one Vector3 to the other): a blue line under everything else, so only where there is no floor
	local lines = model:FindFirstChild("Lines")
	for _, line in if lines then lines:GetChildren() else {} do
		local from, to = line:GetAttribute("From"), line:GetAttribute("To")
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
			local long = math.ceil((to - from).Magnitude / step)
			for n = 0, long do
				local spot = from:Lerp(to, n / long)
				local i, j = math.floor((spot.X - origin.X) / step), math.floor((spot.Z - origin.Y) / step)
				for wide = 0, 1 do -- two pixels across
					if i >= 0 and j >= 0 and i < width and j + wide < height and kindAt(i, j + wide) == 0 then
						write(pixels, ((j + wide) * width + i) * 4, LINE)
					end
				end
			end
		end
	end
	local parts = {}
	for _, part in cover do
		parts[keyOf(part)] = part
	end
	local wallMask = buffer.create(width * height) -- where sight stops whatever the cover: no floor there
	for at = 0, width * height - 1 do
		if buffer.readu8(kinds, at) == 0 then
			buffer.writeu8(wallMask, at, 1)
		end
	end
	planCover = {
		editable = editable,
		grid = grid,
		kinds = kinds,
		tops = tops,
		blocks = buffer.create(width * height),
		walls = wallMask,
		base = pixels,
		pixels = buffer.create(width * height * 4),
		parts = parts,
		remains = {},
	}
	paintCover()
	planMiddle = Vector3.new(origin.X + width * step / 2, 0, origin.Y + height * step / 2)
	if maxI >= minI then
		walkMiddle = Vector3.new(origin.X + (minI + maxI + 1) * step / 2, 0, origin.Y + (minJ + maxJ + 1) * step / 2)
		walkSpan = math.max(maxI - minI + 1, maxJ - minJ + 1) * step
	end
	planSize = Vector2.new(width * step, height * step)
	local image = Instance.new("ImageLabel")
	image.Name = "FloorPlan"
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.ZIndex = 1 -- with the grid (made after it, so over it), under the crosses (2)
	image.ImageContent = Content.fromObject(editable)
	return image
end

-- What we and our teammates can see: from each, a wedge SIGHT_ANGLE wide the way they look, out to the first wall
-- or crate (low breakable walls are seen over), up to SIGHT_REACH. Painted, a little see-through, on a picture of
-- its own over the floor plan (SIGHT_STEP of its pixels to one of these), every SIGHT_EVERY seconds.
-- Each viewer's wedge is a fan of rays (see march), kept between drawings: ours is worked out again for each
-- drawing, and our teammates' one a frame, in turn, so no frame has all of them to do. The fan is filled in a
-- row at a time (see fillFan).
local SIGHT_ANGLE = 110 -- degrees: what MinimapService counts as in view
local SIGHT_REACH = 320 -- studs, as MinimapService
local SIGHT_RAYS = 120
local SIGHT_STEP = 2
local SIGHT_EVERY = 0.1
local SIGHT_COLOR = { 225, 235, 255, 72 } -- red, green, blue, how solid (of 255)
local sight: {
	editable: EditableImage,
	image: ImageLabel,
	width: number,
	height: number,
	pixels: buffer,
	row: buffer, -- one row of the picture all in SIGHT_COLOR, copied from to fill
	crossings: { { number } }, -- for each row of the picture, where the edges of the fan being filled cross it
}? = nil
local nextSight = 0

-- A viewer's fan: where they were (in plan pixels) and where each ray stopped, as x1, y1, x2, y2...
type Fan = { x: number, y: number, ends: { number } }
local fans: { [string]: Fan } = {}
local fanTurn = 0 -- which teammate's fan is worked out next
local OWN_FAN = "self"

local function makeSight()
	local state = planCover
	if sight or not state or not holder then
		return
	end
	local grid = state.grid
	local width, height = math.ceil(grid.width / SIGHT_STEP), math.ceil(grid.height / SIGHT_STEP)
	local ok, editable = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not ok or not editable then
		return
	end
	local image = Instance.new("ImageLabel")
	image.Name = "Sight"
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.ZIndex = 1 -- over the floor plan (made after it), under the crosses
	image.ImageContent = Content.fromObject(editable)
	image.ResampleMode = Enum.ResamplerMode.Default
	image.Parent = holder
	local color = SIGHT_COLOR[1] + SIGHT_COLOR[2] * 256 + SIGHT_COLOR[3] * 65536 + SIGHT_COLOR[4] * 16777216
	local row = buffer.create(width * 4)
	for c = 0, width - 1 do
		buffer.writeu32(row, c * 4, color)
	end
	local crossings = table.create(height)
	for r = 1, height do
		crossings[r] = {}
	end
	sight = {
		editable = editable,
		image = image,
		width = width,
		height = height,
		pixels = buffer.create(width * height * 4),
		row = row,
		crossings = crossings,
	}
	conesShown = false
end

-- Works out `key`'s fan, from `position` looking along `look`: each ray goes a pixel of the plan at a time until
-- sight stops (state.blocks). Nil (and no fan) when they look straight up or down.
@native
local function march(key: string, position: Vector3, look: Vector3)
	local state = planCover
	if not state or Vector2.new(look.X, look.Z).Magnitude < 0.01 then
		fans[key] = nil
		return
	end
	local grid, blocks = state.grid, state.blocks
	local width, height = grid.width, grid.height
	local fan = fans[key]
	if not fan then
		fan = { x = 0, y = 0, ends = table.create(SIGHT_RAYS * 2, 0) }
		fans[key] = fan
	end
	local made = fan :: Fan
	local ox, oy = (position.X - grid.origin.X) / grid.step, (position.Z - grid.origin.Y) / grid.step
	made.x, made.y = ox, oy
	local ends = made.ends
	local facing = math.atan2(look.Z, look.X)
	local half = math.rad(SIGHT_ANGLE) / 2
	local reach = SIGHT_REACH / grid.step
	for k = 1, SIGHT_RAYS do
		local angle = facing - half + (k - 1) / (SIGHT_RAYS - 1) * half * 2
		local dx, dy = math.cos(angle), math.sin(angle)
		local x, y, d = ox, oy, 0
		while d < reach do
			if x < 0 or y < 0 or x >= width or y >= height then
				break
			end
			-- (not the first step or two: standing right by a wall or crate, we still see past it)
			if d > 1.5 and buffer.readu8(blocks, (y // 1) * width + x // 1) == 1 then
				break
			end
			x += dx
			y += dy
			d += 1
		end
		ends[k * 2 - 1], ends[k * 2] = ox + dx * d, oy + dy * d
	end
end

-- Paints a fan onto the sight picture: the shape from the viewer round every ray's end, a row at a time (each
-- cell whose middle is inside it). The shape's edges are listed by the rows they cross, then each row is filled
-- between pairs of crossings with one copy from the coloured row.
@native
local function fillFan(fan: Fan)
	local made = sight
	if not made then
		return
	end
	local width, height, pixels, row, crossings = made.width, made.height, made.pixels, made.row, made.crossings
	local ends = fan.ends
	local count = SIGHT_RAYS + 1 -- the viewer, then the ends of the rays
	local lowest, highest = height, -1
	for a = 1, count do
		local b = if a == count then 1 else a + 1
		local ax = if a == 1 then fan.x else ends[(a - 1) * 2 - 1]
		local ay = if a == 1 then fan.y else ends[(a - 1) * 2]
		local bx = if b == 1 then fan.x else ends[(b - 1) * 2 - 1]
		local by = if b == 1 then fan.y else ends[(b - 1) * 2]
		ax, ay, bx, by = ax / SIGHT_STEP, ay / SIGHT_STEP, bx / SIGHT_STEP, by / SIGHT_STEP
		if ay ~= by then
			if ay > by then
				ax, ay, bx, by = bx, by, ax, ay
			end
			local r0 = math.max(0, math.ceil(ay - 0.5))
			local r1 = math.min(height - 1, math.ceil(by - 0.5) - 1)
			local slope = (bx - ax) / (by - ay)
			for r = r0, r1 do
				local list = crossings[r + 1]
				list[#list + 1] = ax + (r + 0.5 - ay) * slope
			end
			if r0 < lowest then
				lowest = r0
			end
			if r1 > highest then
				highest = r1
			end
		end
	end
	for r = lowest, highest do
		local list = crossings[r + 1]
		local n = #list
		if n > 1 then
			table.sort(list)
			for p = 1, n - 1, 2 do
				local c0 = math.max(0, math.ceil(list[p] - 0.5))
				local c1 = math.min(width, math.ceil(list[p + 1] - 0.5))
				if c1 > c0 then
					buffer.copy(pixels, (r * width + c0) * 4, row, 0, (c1 - c0) * 4)
				end
			end
		end
		table.clear(list)
	end
end

-- Our teammates who show a cone: by their mark's key, where they are and where they look.
local function teammates(): { { any } }
	local list = {}
	for key, mark in marks do
		if mark.cone and mark.look and string.sub(key, 1, 1) == "a" then
			table.insert(list, { key, mark.position, mark.look })
		end
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	return list
end

-- Every frame: one teammate's fan, in turn.
local function marchNext()
	if not sight then
		return
	end
	local list = teammates()
	if #list == 0 then
		return
	end
	fanTurn = fanTurn % #list + 1
	local next = list[fanTurn]
	march(next[1], next[2], next[3])
end

local function drawSight()
	local made = sight
	if not planCover or not made then
		return
	end
	-- ours, fresh: it moves with the camera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if root and camera then
		march(OWN_FAN, (ourGhost() or root).Position, camera.CFrame.LookVector)
	else
		fans[OWN_FAN] = nil
	end
	-- only the fans of teammates still here
	local here: { [string]: boolean } = { [OWN_FAN] = true }
	for _, mate in teammates() do
		here[mate[1]] = true
	end
	buffer.fill(made.pixels, 0, 0)
	for key, fan in fans do
		if here[key] then
			fillFan(fan)
		else
			fans[key] = nil
		end
	end
	made.editable:WritePixelsBuffer(Vector2.zero, Vector2.new(made.width, made.height), made.pixels)
end

local function placeNames()
	for _, made in crosses do
		made.frame.Position = place(made.position)
		made.scale.Scale = markScale()
	end
	local tall = NAME_HEIGHT * mapSpan / ZOOM -- as big on the map at any zoom
	if not opened then
		tall = math.clamp(tall, NAME_LEAST, NAME_MOST)
	end
	local callouts = MinimapSettings.callouts
	for _, name in names do
		name.label.Visible = name.site or callouts
		name.label.Position = place(name.position)
		name.label.Size = UDim2.fromScale(NAME_WIDE, tall)
	end
	local image = plan
	if image then
		image.Position = place(planMiddle)
		image.Size = UDim2.fromScale(planSize.X / ZOOM, planSize.Y / ZOOM)
		image.Rotation = if flipped then 180 else 0
	end
	local seen = sight
	local state = planCover
	if seen and state then
		-- its cells cover a little more than the plan when the plan's size isn't a multiple of SIGHT_STEP
		local grid = state.grid
		local wide, high = seen.width * SIGHT_STEP * grid.step, seen.height * SIGHT_STEP * grid.step
		local middle = Vector3.new(grid.origin.X + wide / 2, 0, grid.origin.Y + high / 2)
		seen.image.Position = place(middle)
		seen.image.Size = UDim2.fromScale(wide / ZOOM, high / ZOOM)
		seen.image.Rotation = if flipped then 180 else 0
	end
end

local function draw(model: Model)
	local image = drawPlan(model)
	if image then
		image.Parent = holder
		plan = image
		makeSight()
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.new(1, 1, 1) -- lit all over, so every part is just its colour
	viewport.LightColor = Color3.new(0, 0, 0)
	viewport.LightDirection = Vector3.new(-0.4, -1, -0.3)
	local copy = model:Clone()
	copy.Parent = viewport
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") and image then
			item:Destroy() -- the floor plan has it, cover and all
		elseif item:IsA("BasePart") then
			paint(item, item:GetAttribute("Folder"))
		end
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
	-- the whole-map view frames where you can walk (from the floor plan), else all of the map's parts
	local cframe, size = model:GetBoundingBox()
	local walk = walkMiddle
	if walk then
		mapMiddle = Vector3.new(walk.X, cframe.Position.Y, walk.Z)
		mapSpan = walkSpan * 1.04
	else
		mapMiddle = cframe.Position
		mapSpan = math.max(size.X, size.Z) * 1.04
	end
	focus = mapMiddle
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local height = ZOOM / 2 / math.tan(math.rad(FOV / 2))
	camera.CFrame = CFrame.lookAt(focus + Vector3.yAxis * height, focus, -Vector3.zAxis)
	camera.Parent = viewport
	view = camera
	viewport.CurrentCamera = camera
	viewport.Parent = holder
	writeNames(model)
	placeNames()
end

function Minimap.start(_self)
	local map = Hud.parts().minimap
	cone, markerTemplate = map.cone, map.marker
	holder = map.frame
	local designed = holder.Size -- the corner minimap at size 1 (MinimapSettings.size)
	local designedAt = holder.Position
	-- clicks on the map: a button over all of it, which sees nothing (a GUI click, so it can't be missed)
	local clicks = Instance.new("TextButton")
	clicks.Name = "ClickToPing"
	clicks.BackgroundTransparency = 1
	clicks.Text = ""
	clicks.AutoButtonColor = false
	clicks.Size = UDim2.fromScale(1, 1)
	clicks.ZIndex = 6 -- over everything drawn on it
	clicks.Parent = holder
	clicks.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			tappedAt = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	clicks.Activated:Connect(function()
		for _, listener in clickListeners do
			task.spawn(listener)
		end
	end)
	local pushed = 0 -- pixels it is moved down by, to be below Roblox's own buttons at the top
	RunService.RenderStepped:Connect(glide)
	RunService.RenderStepped:Connect(drawPreview)
	RunService.RenderStepped:Connect(drawZones)
	local model = ReplicatedStorage:WaitForChild("MinimapMap", 30)
	if model then
		draw(model :: Model)
	end
	RunService.RenderStepped:Connect(function() -- the picture follows us
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = view
		if camera then
			-- zoomed: around us, as far as they set it; fixed: all of the map, held still
			if MinimapSettings.zoomed and root and not opened then
				ZOOM = MinimapSettings.zoom
				local at = (ourGhost() or root).Position
				focus = Vector3.new(at.X, mapMiddle.Y, at.Z)
			else
				ZOOM = mapSpan
				focus = mapMiddle
			end
			local height = ZOOM / 2 / math.tan(math.rad(FOV / 2))
			camera.CFrame = CFrame.lookAt(focus + Vector3.yAxis * height, focus, if flipped then Vector3.zAxis else -Vector3.zAxis)
			if not opened then
				local size = MinimapSettings.size
				holder.Size = UDim2.new(designed.X.Scale * size, designed.X.Offset * size, designed.Y.Scale * size, designed.Y.Offset * size)
				-- (where things are is counted from under Roblox's top bar: 0 is its bottom edge)
				local top = holder.AbsolutePosition.Y - pushed
				pushed = math.max(0, math.ceil(BELOW_TOP_BAR - top))
				holder.Position = designedAt + UDim2.fromOffset(0, pushed)
			end
			if coverChanged then
				paintCover()
			end
			if holder.Visible then
				if os.clock() >= nextSight then
					nextSight = os.clock() + SIGHT_EVERY
					drawSight()
				else
					marchNext() -- (not on the frames that draw: they have ours to do)
				end
			end
			placeNames()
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
			-- (the tutorial's own server is on the map this shows; a copy of it elsewhere isn't)
			and (not game:GetService("Players").LocalPlayer:GetAttribute("InTutorial") or FLAGS.MODE == "tutorial")
		if opened and not holder.Visible then
			Minimap.setOpen(false)
		end
		task.wait(0.2)
	end
end

return Minimap
