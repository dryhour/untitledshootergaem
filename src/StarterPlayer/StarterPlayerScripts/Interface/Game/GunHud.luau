-- The gun HUD: crosshair, hitmarker and ammo counter.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local camera = workspace.CurrentCamera
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 80, 70)
local HEAD = Color3.fromRGB(255, 215, 80)

local gui, ammoLabel, statusLabel, scope
local crossLines = {}
local markerLines = {} -- the hitmarker: a small X around the middle
local ring, ringStrokes, ringDot -- the shotguns' round crosshair
local round = false -- whether the gun in hand uses it

local GunHud = {}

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

	ammoLabel = label("Ammo", 44, -40)
	statusLabel = label("Status", 18, -96)
end

-- `circle` picks the round crosshair.
function GunHud.show(_self, title: string, circle: boolean?)
	gui.Enabled = true
	round = circle == true
	ring.Visible = round
	for _, entry in crossLines do
		entry[1].Visible = not round
	end
	statusLabel.Text = title
end

function GunHud.hide(_self)
	gui.Enabled = false
	scope.Visible = false
end

-- A shot of ours hit someone: white for the body, gold for the head, red for a kill.
function GunHud.hit(_self, isHead: boolean, killed: boolean)
	local color = if killed then RED elseif isHead then HEAD else WHITE
	local fade = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.08)
	for _, line in markerLines do
		line.BackgroundColor3 = color
		line.Size = UDim2.fromOffset(2, if isHead or killed then 9 else 7)
		line.BackgroundTransparency = 0
		line.UIStroke.Transparency = 0.5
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
	local gap = 4 + radius
	for _, entry in crossLines do
		entry[1].Position = UDim2.fromOffset(entry[2].X * (gap + 4), entry[2].Y * (gap + 4))
		entry[1].BackgroundTransparency = aimAlpha
		entry[1].UIStroke.Transparency = 0.5 + 0.5 * aimAlpha
	end
	ammoLabel.Text = `{ammo} / {reserve}`
	ammoLabel.TextColor3 = lowAmmo and Color3.fromRGB(255, 90, 80) or WHITE
	statusLabel.Text = status
end

return GunHud
