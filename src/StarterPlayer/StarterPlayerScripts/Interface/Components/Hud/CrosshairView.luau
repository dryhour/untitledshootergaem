-- A crosshair drawn from its settings (Shared/CrosshairSettings): the gun HUD's, and the editor's preview.
--   local view = CrosshairView.new()
--   view.frame.Parent = ...  -- no size: it is drawn around its place
--   view:update(look, aim, round, scoped, sight)  -- every frame
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrosshairSettings = require(Shared:WaitForChild("CrosshairSettings"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local GunSpread = require(Shared:WaitForChild("GunSpread"))
local New = require(script.Parent.Parent.New)

local FOLLOW = 30 -- how quickly the lines go where they should, when they aren't put there at once (Aim.exact)
local WAYS = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } -- the first is the top one

-- How far off bullets can go, in pixels from the middle.
export type Aim = {
	still: number, -- standing still
	loose: number, -- how much of that is more than most guns have (an unscoped sniper), which opens the lines too
	move: number, -- more, from moving
	fire: number, -- more, from firing
	heat: number, -- how far firing has taken it, 0 to 1
	all: number, -- in all, with a shotgun's pellets
	aiming: number, -- how far into aiming down the sights, 0 to 1
	exact: boolean?, -- it is our own, right now: shown as it is, not eased toward
}

local CrosshairView = {}
CrosshairView.__index = CrosshairView

-- How far `spread` (degrees) is on screen, in pixels from the middle.
local function pixels(spread: number): number
	local camera = workspace.CurrentCamera
	return math.tan(math.rad(spread)) / math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.Y / 2
end

-- An Aim from what GunSpread.parts says. `pellets`: how wide a shotgun's fan out, in degrees.
function CrosshairView.aim(spread: GunSpread.Parts, aiming: number, pellets: number): Aim
	local still = pixels(spread.still)
	return {
		still = still,
		loose = math.max(still - pixels(GunConfig.Base.HipSpread), 0),
		move = math.max(pixels(spread.moving) - still, 0),
		fire = pixels(spread.fire),
		heat = spread.heat,
		all = pixels(spread.all + pellets),
		aiming = aiming,
	}
end

local function bar(name: string): Frame
	return New "Frame" {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		New "UIStroke" { Color = Color3.new(0, 0, 0), LineJoinMode = Enum.LineJoinMode.Miter },
	}
end

local function set(piece: Frame, width: number, height: number, look: CrosshairSettings.Look, opacity: number)
	piece.Visible = width > 0 and height > 0 and opacity > 0.004
	if not piece.Visible then
		return
	end
	piece.Size = UDim2.fromOffset(width, height)
	piece.BackgroundColor3 = CrosshairSettings.color(look.Color)
	piece.BackgroundTransparency = 1 - opacity
	local stroke = piece:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Enabled = look.Outlines and look.OutlineOpacity > 0
	stroke.Thickness = look.OutlineThickness
	stroke.Transparency = 1 - look.OutlineOpacity * opacity
end

function CrosshairView.new(): any
	local frame = New "Frame" { Name = "Crosshair", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0) }
	-- the lines of the primary crosshair, then of the one for aiming: { inner four, outer four }
	local sets: { { { Frame } } } = {}
	for index, name in { "Primary", "Aim" } do
		sets[index] = {}
		for ring, kind in { "Inner", "Outer" } do
			local lines = {}
			for way = 1, 4 do
				lines[way] = bar(name .. kind .. way)
				lines[way].Parent = frame
			end
			sets[index][ring] = lines
		end
	end
	local dot = bar("Dot")
	dot.ZIndex = 2
	dot.Parent = frame

	-- shotguns have a circle instead, as wide as the pellets spread, with a dot in the middle
	local circle = New "Frame" {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
	}
	local strokes = {}
	for index = 1, 2 do -- the outline, and the line on it
		local stroke = New "UIStroke" { BorderStrokePosition = Enum.BorderStrokePosition.Center }
		New "Frame" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = index,
			New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
			stroke,
		}.Parent = circle
		strokes[index] = stroke
	end
	strokes[1].Color = Color3.new(0, 0, 0)
	circle.Parent = frame

	return setmetatable({ frame = frame, sets = sets, dot = dot, circle = circle, strokes = strokes, at = 0, move = 0, fire = 0, firing = 0 }, CrosshairView)
end

-- One crosshair's lines, `opacity` of them.
local function drawLines(self: any, rings: { { Frame } }, lines: { CrosshairSettings.Lines }, look: CrosshairSettings.Look, aim: Aim, opacity: number)
	for ring, four in rings do
		local mine = lines[ring]
		local offset = mine.Offset
		if mine.Move or mine.Fire then
			offset += aim.loose
		end
		if mine.Move then
			offset += self.move * mine.MoveScale
		end
		if mine.Fire then
			-- firing opens them from where the bullets really go, unless that is overridden
			local from = if look.FiringOffset then offset else math.max(offset, aim.still)
			offset += (from - offset) * self.firing + self.fire * mine.FireScale
		end
		offset = math.round(offset)
		local shown = if mine.Show then mine.Opacity * opacity else 0
		for index, way in WAYS do
			local across = way.X ~= 0
			local length = if across or not mine.Split then mine.Length else mine.Vertical
			local seen = if index == 1 and look.Fade then shown * (1 - aim.heat) else shown
			set(four[index], if across then length else mine.Thickness, if across then mine.Thickness else length, look, seen)
			four[index].Position = UDim2.fromOffset(way.X * (offset + length / 2), way.Y * (offset + length / 2))
		end
	end
end

-- `round`: the gun has a shotgun's round crosshair. `scoped`: looking through a scope, which has its own dot. `sight`: the gun has a
-- holosight, whose reticle is never there together with this (CrosshairSettings.overSight).
function CrosshairView.update(self: any, look: CrosshairSettings.Look, aim: Aim, round: boolean, scoped: boolean, sight: boolean?)
	local now = os.clock()
	local dt = math.clamp(now - self.at, 0, 0.1)
	self.at = now
	local follow = 1 - math.exp(-FOLLOW * dt)
	local firing = if aim.heat > 0 then 1 else 0
	self.move += (aim.move - self.move) * (if aim.exact then 1 else follow)
	-- a shot opens them at once; they ease back when the spray is over
	self.fire += (aim.fire - self.fire) * (if aim.exact and aim.fire > self.fire then 1 else follow)
	self.firing += (firing - self.firing) * (if aim.exact and firing > self.firing then 1 else follow)

	local on = if look.Hidden or scoped then 0 else 1
	round = round and not look.ForAll
	-- the primary one gives way to the one for aiming, unless it is for that too
	local primary = if look.ForAll then on else on * (1 - aim.aiming)
	local aimed = if look.ForAll or not look.Aims then 0 else on * aim.aiming
	if sight and not CrosshairSettings.overSight(look) then
		primary, aimed = on * math.clamp(1 - aim.aiming / CrosshairSettings.SightAt, 0, 1), 0
	end
	drawLines(self, self.sets[1], look.Primary, look, aim, if round then 0 else primary)
	drawLines(self, self.sets[2], look.Aim, look, aim, aimed)

	-- aiming keeps the dot only if there is a crosshair for it; the guns' own sights have the middle otherwise
	local dot = math.max(primary, aimed)
	local size = look.DotThickness
	set(self.dot, size, size, look, if look.Dot or round then look.DotOpacity * (if look.Dot then dot else primary) else 0)

	self.circle.Visible = round and primary > 0
	if self.circle.Visible then
		self.circle.Size = UDim2.fromOffset(aim.all * 2, aim.all * 2)
		self.strokes[1].Enabled = look.Outlines
		self.strokes[1].Thickness = 2 + look.OutlineThickness * 2
		self.strokes[1].Transparency = 1 - look.OutlineOpacity * primary
		self.strokes[2].Color = CrosshairSettings.color(look.Color)
		self.strokes[2].Thickness = 2
		self.strokes[2].Transparency = 1 - primary
	end
end

return CrosshairView
