-- The gun HUD: crosshair, hitmarker and ammo counter.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)
local CrosshairSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrosshairSettings"))

local camera = workspace.CurrentCamera
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 80, 70)
local HEAD = Color3.fromRGB(255, 215, 80)

local gui, ammoLabel, statusLabel, scope
local crossLines = {}
local crossDot: Frame? -- the dot in the middle, when they want one
local markerLines = {} -- the hitmarker: a small X around the middle
local ring, ringStrokes, ringDot -- the shotguns' round crosshair
local round = false -- whether the gun in hand uses it

local GunHud = {}

-- The loadout sways and clips what is inside it, so the ammo text (the design may have it in the loadout's frames)
-- moves out to the HUD itself, where it was on the screen, so the sway can't push it outside a frame and cut it off.
local function freeOfFrames(ammo: TextLabel)
	local top = Hud.gui()
	local part: GuiObject = ammo
	local parent = part.Parent
	if parent and parent:IsA("GuiObject") and parent.Name == part.Name .. "Wrap" then
		part = parent
	end
	if part.Parent == top then
		return
	end
	local room = top.AbsoluteSize
	if room.X <= 0 or room.Y <= 0 then
		return -- not laid out yet: it stays where it is rather than land at the corner
	end
	local size = part.AbsoluteSize
	local at = part.AbsolutePosition + size * part.AnchorPoint - top.AbsolutePosition
	part.Parent = top
	part.Position = UDim2.fromScale(at.X / room.X, at.Y / room.Y) -- by scale, so it keeps its place on any screen
	part.Size = UDim2.fromOffset(size.X, size.Y)
end


local function bar(parent, width, height, color)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, height)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.5
	stroke.Parent = f
	return f
end

local function centered(name)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(0, 0)
	f.Parent = gui
	return f
end

local function label(name, textSize, offsetY)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(1, 1)
	l.Position = UDim2.new(1, -48, 1, offsetY)
	l.Size = UDim2.fromOffset(320, textSize + 8)
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize
	l.TextColor3 = WHITE
	l.TextStrokeTransparency = 0.5
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.Text = ""
	l.Parent = gui
	return l
end

-- The view through a scope: a clear circle in a black screen, with a fine cross and a red dot.
local function buildScope()
	local black = Color3.new(0, 0, 0)
	local f = Instance.new("Frame")
	f.Name = "Scope"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 0
	f.Visible = false
	f.Parent = gui

	local lens = Instance.new("Frame")
	lens.Name = "Lens"
	lens.BackgroundTransparency = 1
	lens.AnchorPoint = Vector2.new(0.5, 0.5)
	lens.Position = UDim2.fromScale(0.5, 0.5)
	lens.Size = UDim2.fromScale(0.94, 0.94)
	lens.SizeConstraint = Enum.SizeConstraint.RelativeYY
	lens.Parent = f
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = lens
	local rim = Instance.new("UIStroke") -- thick enough to black out the rest of the screen
	rim.Color = black
	rim.Thickness = 2000
	rim.Parent = lens

	local function line(size: UDim2, position: UDim2, color: Color3)
		local l = Instance.new("Frame")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size = size
		l.Position = position
		l.BackgroundColor3 = color
		l.BorderSizePixel = 0
		l.Parent = lens
	end
	local middle = UDim2.fromScale(0.5, 0.5)
	line(UDim2.new(1, 0, 0, 1), middle, black)
	line(UDim2.new(0, 1, 1, 0), middle, black)
	-- heavier posts coming in from the edge
	line(UDim2.new(0.3, 0, 0, 4), UDim2.fromScale(0.15, 0.5), black)
	line(UDim2.new(0.3, 0, 0, 4), UDim2.fromScale(0.85, 0.5), black)
	line(UDim2.new(0, 4, 0.3, 0), UDim2.fromScale(0.5, 0.85), black)
	line(UDim2.fromOffset(3, 3), middle, RED)
	return f
end

function GunHud.init(_self)
	gui = Instance.new("ScreenGui")
	gui.Name = "ShooterHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	scope = buildScope()

	-- Crosshair: four lines that open up with the current spread.
	local crosshair = centered("Crosshair")
	crossLines = {
		{ bar(crosshair, 2, 8, WHITE), Vector2.new(0, -1) },
		{ bar(crosshair, 2, 8, WHITE), Vector2.new(0, 1) },
		{ bar(crosshair, 8, 2, WHITE), Vector2.new(-1, 0) },
		{ bar(crosshair, 8, 2, WHITE), Vector2.new(1, 0) },
	}

	local middle = bar(crosshair, 3, 3, WHITE)
	middle.Visible = false
	crossDot = middle

	-- Hitmarker: an X around the middle that flashes on each hit (GunHud.hit).
	local marker = centered("Hitmarker")
	for _, angle in { 45, 135, 225, 315 } do
		local line = bar(marker, 2, 7, WHITE)
		line.Position = UDim2.fromOffset(math.sin(math.rad(angle)) * 9, -math.cos(math.rad(angle)) * 9)
		line.Rotation = angle
		line.BackgroundTransparency = 1
		line.UIStroke.Transparency = 1
		table.insert(markerLines, line)
	end

	-- Shotguns get a circle instead, as wide as the pellets spread, with a dot in the middle.
	ring = centered("Ring")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	ringStrokes = {}
	for _, look in { { Color3.new(0, 0, 0), 4, 0.5 }, { WHITE, 2, 0 } } do -- a dark edge under a white line
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(1, 1)
		holder.Parent = ring
		corner:Clone().Parent = holder
		local stroke = Instance.new("UIStroke")
		stroke.Color = look[1]
		stroke.Thickness = look[2]
		stroke.BorderStrokePosition = Enum.BorderStrokePosition.Center
		stroke.Parent = holder
		table.insert(ringStrokes, { stroke, look[3] })
	end
	ringDot = bar(ring, 3, 3, WHITE)
	ringDot.Position = UDim2.fromScale(0.5, 0.5)

	-- the ammo and the gun's name are MainHud's, or plain ones when the design has none
	ammoLabel = Hud.find("AmmoCounter") :: TextLabel? or Hud.gui():FindFirstChild("AmmoCounter", true) :: TextLabel? or label("Ammo", 44, -40)
	freeOfFrames(ammoLabel)
	statusLabel = Hud.find("GunStatus") :: TextLabel? or label("Status", 18, -96)
	ammoLabel.Visible, statusLabel.Visible = false, false
	HudSway.add(ammoLabel, 0.8)
end

-- `circle` picks the round crosshair.
function GunHud.show(_self, title: string, circle: boolean?)
	gui.Enabled = true
	ammoLabel.Visible, statusLabel.Visible = true, true
	round = circle == true
	ring.Visible = round
	for _, entry in crossLines do
		entry[1].Visible = not round
	end
	statusLabel.Text = title
end

-- Only the hitmarker, for the kill cam (hide() puts it away again).
function GunHud.replay(_self, on: boolean)
	if not gui then
		return -- not built yet: nothing to show
	end
	gui.Enabled = on
	ammoLabel.Visible, statusLabel.Visible = false, false
	scope.Visible = false
	ring.Visible = false
	for _, entry in crossLines do
		entry[1].Visible = false
	end
	if crossDot then
		crossDot.Visible = false
	end
end

-- The sniper scope alone, for watching someone else through their scope (spectating, the kill cam). hide() puts it away.
function GunHud.watchScope(_self, visible: boolean)
	if not gui then
		return
	end
	if visible then
		gui.Enabled = true
		ammoLabel.Visible, statusLabel.Visible = false, false
		ring.Visible = false
		for _, entry in crossLines do
			entry[1].Visible = false
		end
		if crossDot then
			crossDot.Visible = false
		end
	end
	scope.Visible = visible
end

function GunHud.hide(_self)
	if not gui then
		return
	end
	gui.Enabled = false
	ammoLabel.Visible, statusLabel.Visible = false, false
	scope.Visible = false
end

-- A shot of ours hit someone: white for the body, gold for the head, red for a kill.
function GunHud.hit(_self, isHead: boolean, killed: boolean)
	if not gui then
		return
	end
	local color = if killed then RED elseif isHead then HEAD else WHITE
	local big = isHead or killed
	local snap = TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out) -- the lines slam in from outside
	local fade = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, if big then 0.18 else 0.08)
	local linger = TweenInfo.new(if big then 0.4 else 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, line in markerLines do
		local angle = math.rad(line.Rotation)
		local function at(radius: number): UDim2
			return UDim2.fromOffset(math.sin(angle) * radius, -math.cos(angle) * radius)
		end
		line.BackgroundColor3 = color
		line.Size = UDim2.fromOffset(2, if big then 10 else 7)
		line.Position = at(if big then 26 else 20)
		line.BackgroundTransparency = 0
		line.UIStroke.Transparency = 0.5
		TweenService:Create(line, snap, { Position = at(9) }):Play()
		-- then it drifts out a little as it fades
		task.delay(0.09, function()
			TweenService:Create(line, linger, { Position = at(if big then 14 else 11) }):Play()
		end)
		TweenService:Create(line, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(line.UIStroke, fade, { Transparency = 1 }):Play()
	end
end

function GunHud.scope(_self, visible: boolean)
	scope.Visible = visible
end

-- Called every frame while a gun is out. spread is the cone half-angle in degrees.
function GunHud.update(_self, spread: number, aimAlpha: number, ammo: number, reserve: number, lowAmmo: boolean, status: string)
	local radius = math.tan(math.rad(spread)) / math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.Y / 2
	if round then
		ring.Size = UDim2.fromOffset(radius * 2, radius * 2)
		for _, entry in ringStrokes do
			entry[1].Transparency = entry[2] + (1 - entry[2]) * aimAlpha
		end
		ringDot.BackgroundTransparency = aimAlpha
		ringDot.UIStroke.Transparency = 0.5 + 0.5 * aimAlpha
	end
	-- the crosshair as they set it (Settings)
	local look = CrosshairSettings
	local length, thickness = look.length, look.thickness
	local gap = 4 + radius + look.gap
	local clear = 1 - (1 - aimAlpha) * look.opacity
	local color = look.COLORS[look.color][2]
	for _, entry in crossLines do
		local line = entry[1]
		local across = entry[2].X ~= 0
		line.Size = if across then UDim2.fromOffset(length, thickness) else UDim2.fromOffset(thickness, length)
		line.Position = UDim2.fromOffset(entry[2].X * (gap + length / 2), entry[2].Y * (gap + length / 2))
		line.BackgroundColor3 = color
		line.BackgroundTransparency = clear
		line.UIStroke.Transparency = 0.5 + 0.5 * clear
	end
	local middle = crossDot
	if middle then
		middle.Visible = look.dot and not round
		middle.Size = UDim2.fromOffset(thickness + 1, thickness + 1)
		middle.BackgroundColor3 = color
		middle.BackgroundTransparency = clear
		middle.UIStroke.Transparency = 0.5 + 0.5 * clear
	end
	ammoLabel.Text = `{ammo} / {reserve}`
	ammoLabel.TextColor3 = lowAmmo and Color3.fromRGB(255, 90, 80) or WHITE
	statusLabel.Text = status
end

return GunHud
