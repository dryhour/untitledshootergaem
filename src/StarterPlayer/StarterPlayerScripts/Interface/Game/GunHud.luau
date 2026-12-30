-- The gun HUD: crosshair, hitmarker and ammo counter.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)
local CrosshairView = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("CrosshairView"))
local GunSpread = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GunSpread"))
local CrosshairSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrosshairSettings"))
local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))

local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 80, 70)
local HEAD = Color3.fromRGB(255, 215, 80)

local gui, ammoLabel, statusLabel, scope
local crosshair: any -- the crosshair as they set it (CrosshairView)
local scopeDot: Frame
local markerLines = {} -- the hitmarker: a small X around the middle
local round = false -- whether the gun in hand has the shotguns' round crosshair
local watching = false -- the crosshair is up for someone we are watching
local bare = false -- the crosshair is up by itself, for the knife (GunHud.plain)
local gunName = "" -- of the one in hand, shown above the ammo

type Spread = GunSpread.Parts -- how far off the aim bullets go, in degrees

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

	scopeDot = Instance.new("Frame") -- as they set it (showScope)
	scopeDot.Name = "Dot"
	scopeDot.AnchorPoint = Vector2.new(0.5, 0.5)
	scopeDot.Position = middle
	scopeDot.BorderSizePixel = 0
	scopeDot.ZIndex = 2
	scopeDot.Parent = lens
	return f
end

-- Shows or hides the scope, with the dot of `look` in it.
local function showScope(visible: boolean, look: CrosshairSettings.Look)
	scope.Visible = visible
	scopeDot.Visible = look.ScopeDot
	scopeDot.Size = UDim2.fromOffset(look.ScopeThickness, look.ScopeThickness)
	scopeDot.BackgroundColor3 = CrosshairSettings.color(look.ScopeColor)
	scopeDot.BackgroundTransparency = 1 - look.ScopeOpacity
end

-- Whether the gun's own HUD (the crosshair, the hitmarker, the scope) shows; never while the shop is open.
local wanted = false
local function setOn(on: boolean)
	wanted = on
	gui.Enabled = on and not Hud.covered
end

-- Called by the Shop as it opens and closes, after Hud.cover.
function GunHud.refresh(_self)
	setOn(wanted)
end

function GunHud.init(_self)
	gui = Instance.new("ScreenGui")
	gui.Name = "ShooterHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	scope = buildScope()

	crosshair = CrosshairView.new()
	crosshair.frame.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.frame.Parent = gui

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

	ammoLabel, statusLabel = Hud.parts().ammo, Hud.parts().gunStatus
	HudSway.add(ammoLabel, 0.8)
	HudSway.add(statusLabel, 0.8) -- "RELOADING", by the ammo
	HudSway.add(Hud.parts().abilityBar.frame, 0.3) -- the abilities, only a little
end

-- `circle` picks the round crosshair.
function GunHud.show(_self, title: string, circle: boolean?)
	setOn(true)
	watching, bare = false, false
	ammoLabel.Visible, statusLabel.Visible = true, true
	round = circle == true
	crosshair.frame.Visible = true
	gunName = title
	statusLabel.Text = title
end

-- Only the hitmarker, for the kill cam (hide() puts it away again).
function GunHud.replay(_self, on: boolean)
	if not gui then
		return -- not built yet: nothing to show
	end
	setOn(on)
	bare = false
	ammoLabel.Visible, statusLabel.Visible = false, false
	scope.Visible = false
	crosshair.frame.Visible = false
end

-- The sniper scope alone, for watching someone else through their scope (the kill cam). hide() puts it away.
function GunHud.watchScope(_self, visible: boolean)
	if not gui then
		return
	end
	bare = false
	if visible then
		setOn(true)
		ammoLabel.Visible, statusLabel.Visible = false, false
		crosshair.frame.Visible = false
	end
	showScope(visible, CrosshairSettings.current())
end

function GunHud.hide(_self)
	if not gui then
		return
	end
	setOn(false)
	watching, bare = false, false
	ammoLabel.Visible, statusLabel.Visible = false, false
	scope.Visible = false
end

-- A shot of ours hit someone: white for the body, gold for the head, red for a kill.
function GunHud.hit(_self, isHead: boolean, killed: boolean)
	if not gui or not ComfortSettings.hitmarker then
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
	showScope(visible, CrosshairSettings.current())
end

-- The crosshair of someone we are watching, by its code: theirs, or ours if we would rather.
local function watched(code: any): CrosshairSettings.Look
	return if CrosshairSettings.mine.Spectated then CrosshairSettings.of(code) else CrosshairSettings.current()
end

-- Whether a holosight's reticle is to be seen this far into aiming: only while the crosshair isn't. `code`: of the one we
-- are watching, if we are.
function GunHud.reticle(_self, aimAlpha: number, watching: boolean?, code: any): boolean
	local look = if watching then watched(code) else CrosshairSettings.current()
	return not CrosshairSettings.overSight(look) and aimAlpha >= CrosshairSettings.SightAt
end

local EXACT: Spread = { still = 0, moving = 0, all = 0, fire = 0, heat = 0 }

-- Called every frame while watching someone: their crosshair, or ours if we would rather. `pellets` is how
-- wide a shotgun's fan out (nil for other guns), `sight` whether theirs has a holosight. `spread`: nil without a gun in hand. hide() puts it away.
function GunHud.watch(_self, code: any, spread: Spread?, aimAlpha: number, pellets: number?, scoped: boolean, sight: boolean)
	if not gui then
		return
	end
	if not watching then
		watching, bare = true, false
		setOn(true)
		ammoLabel.Visible, statusLabel.Visible = false, false
		crosshair.frame.Visible = true
	end
	local look = watched(code)
	showScope(scoped, look)
	crosshair:update(look, CrosshairView.aim(spread or EXACT, aimAlpha, pellets or 0), pellets ~= nil, scoped, sight)
end

-- Called every frame while the knife is out: our crosshair, at rest, without the ammo. hidePlain() puts it away.
function GunHud.plain(_self)
	if not gui then
		return
	end
	if not bare then
		bare, watching = true, false
		setOn(true)
		ammoLabel.Visible, statusLabel.Visible = false, false
		scope.Visible = false
		crosshair.frame.Visible = true
	end
	crosshair:update(CrosshairSettings.current(), CrosshairView.aim(EXACT, 0, 0), false, false)
end

-- Puts that away, unless a gun taken out instead already has the crosshair. Returns whether it did.
function GunHud.hidePlain(self): boolean
	if not bare then
		return false
	end
	self:hide()
	return true
end

-- Called every frame while a gun is out. `pellets` is how wide a shotgun's fan out, in degrees; `sight`: it has a holosight.
function GunHud.update(_self, spread: Spread, pellets: number, aimAlpha: number, ammo: number, reserve: number, lowAmmo: boolean, status: string, sight: boolean)
	local aim = CrosshairView.aim(spread, aimAlpha, pellets)
	aim.exact = true -- our own, known as it happens: the lines show where a shot would go right now
	crosshair:update(CrosshairSettings.current(), aim, round, scope.Visible, sight)
	ammoLabel.Text = `{ammo} / {reserve}`
	ammoLabel.TextColor3 = lowAmmo and Color3.fromRGB(255, 90, 80) or WHITE
	statusLabel.Text = if status ~= "" then status else gunName
end

return GunHud
