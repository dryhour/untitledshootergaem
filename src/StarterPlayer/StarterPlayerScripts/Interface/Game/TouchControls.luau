-- The buttons on a phone or tablet: a cluster under the right thumb, and the ability bar, which can be tapped. Roblox's own
-- thumbstick walks, and dragging anywhere else (or from FIRE) looks around. Each button presses what its key would
-- (Keybinds.press), and only shows while that would do something. It also makes room for them in the HUD.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Look = require(Shared:WaitForChild("Look"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local Controllers = script.Parent.Parent.Parent:WaitForChild("Controllers")
local BombController = require(Controllers:WaitForChild("BombController"))
local InventoryController = require(Controllers:WaitForChild("InventoryController"))
local PassiveController = require(Controllers:WaitForChild("PassiveController"))
local MatchController = require(Controllers:WaitForChild("MatchController"))
local MouseController = require(Controllers:WaitForChild("MouseController"))
local RoundController = require(Controllers:WaitForChild("RoundController"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)
local MatchScreens = require(script.Parent.MatchScreens)
local Minimap = require(script.Parent.Minimap)
local Settings = require(script.Parent.Settings)

local CLUSTER = 0.72 -- of the screen's height: the square in the bottom right corner the buttons are in
local LEAST, MOST = 330, 440 -- but at least this many pixels (or all of the height), and at most: fingers don't grow with it
local ORDER = 45 -- over the views of the Dropcam and the drone, under a flashbang's white
local MAP_ORDER = 200 -- and the button that closes the map, over it
local SETTLE = 0.15 -- seconds a press has to reach the action before it counts as switched off
local IDLE, PRESSED = 0.6, 0.25 -- how see-through they are
local PULSE = 1 -- seconds the ring round a button that is lit up takes to spread (TouchControls.highlight)

local player = Players.LocalPlayer

type Item = { id: string, button: TextButton, shown: () -> boolean, toggle: (() -> boolean)?, on: boolean, since: number?, drags: boolean, solid: boolean }

local TouchControls = {}

local items: { Item } = {}
local down: { [InputObject]: Item } = {}
local gui: ScreenGui
local cluster: Frame
local bars: { { button: TextButton, frame: GuiObject } } = {}
local alive = false
local lit: string?, litWords: string? = nil, nil -- the button that is lit up, and what is written over it
local glow: Frame, halo: Frame, glowWords: TextLabel

local function always(): boolean
	return true
end

local function live(id: string): () -> boolean
	return function()
		return Keybinds.live(id)
	end
end

local function buying(): boolean
	if require(script.Parent.Shop).deathmatch then
		local character = game:GetService("Players").LocalPlayer.Character -- the armory: while the spawn field is up
		return character ~= nil and character:GetAttribute("SpawnField") ~= nil
	end
	local state = MatchController.current
	if state and state.quick then
		return state.phase == "playing" and game:GetService("Players").LocalPlayer:GetAttribute("CanBuy") == true -- until we leave our spawn
	end
	return state ~= nil and state.phase == "playing" and RoundController:isBuying()
end

local function letGo(item: Item)
	item.on = false
	Keybinds.release(item.id)
	if item.solid then
		item.button.BackgroundTransparency = IDLE
	end
end

local function add(item: Item)
	table.insert(items, item)
	item.button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		if item.drags then
			Look.grab(input)
		end
		if item.on then
			letGo(item) -- a switch that was on
			return
		end
		item.on, item.since = true, os.clock()
		if item.solid then
			item.button.BackgroundTransparency = PRESSED
		end
		if not (item.toggle and item.toggle()) then
			down[input] = item
		end
		Keybinds.press(item.id)
	end)
end

type Spec = { toggle: (() -> boolean)?, drags: boolean?, text: string?, parent: Instance? }

-- A round button of `size`, its middle at `x`, `y`, in parts of the cluster.
local function round(id: string, x: number, y: number, size: number, shown: () -> boolean, spec: Spec?)
	local more: Spec = spec or {}
	local button: TextButton = New "TextButton" {
		Name = id,
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutoButtonColor = false,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = IDLE,
		Position = UDim2.fromScale(x, y),
		Selectable = false,
		Size = UDim2.fromScale(size, size),
		Text = "",
		Visible = false,
		New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
		New "UIStroke" { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Parts.White, Thickness = 2, Transparency = 0.45 },
		New "TextLabel" {
			Name = "Label",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			FontFace = Parts.Bold,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.76, 0.3),
			Text = more.text or Keybinds.touchLabel(id),
			TextColor3 = Parts.White,
			TextScaled = true,
		},
	}
	button.Parent = more.parent or cluster
	add({ id = id, button = button, shown = shown, toggle = more.toggle, on = false, drags = more.drags == true, solid = true })
end

-- What lights a button up, behind it: a bright one of its shape, a ring that spreads from it, and words over it.
local function buildGlow()
	local function shape(name: string, stroke: number): Frame
		local frame: Frame = New "Frame" {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 0,
			New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
			New "UIStroke" { Color = Parts.White, Thickness = stroke },
		}
		frame.Parent = gui
		return frame
	end
	glow, halo = shape("Glow", 4), shape("Halo", 3)
	glowWords = New "TextLabel" {
		Name = "GlowWords",
		AnchorPoint = Vector2.new(0.5, 1),
		FontFace = Parts.Bold,
		Size = UDim2.fromOffset(120, 18),
		Text = "",
		TextSize = 17,
		Visible = false,
		ZIndex = 3,
		New "UIStroke" { Color = Parts.Black, Thickness = 1.5, Transparency = 0.4 },
	}
	glowWords.Parent = gui
end

local function build()
	gui = New "ScreenGui" { Name = "TouchControls", DisplayOrder = ORDER, ResetOnSpawn = false }
	buildGlow()
	cluster = New "Frame" {
		Name = "Cluster",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(1, 1),
	}
	cluster.Parent = gui

	round("Fire", 0.8, 0.62, 0.26, always, { drags = true })
	-- aiming a gun stays on until it is tapped again; an ability or a grenade goes by how long it is held
	round("Aim", 0.55, 0.58, 0.19, live("Aim"), {
		drags = true,
		toggle = function()
			return Keybinds.reaches("Aim", "GunContext")
		end,
	})
	round("Jump", 0.62, 0.86, 0.19, always)
	round("Crouch", 0.86, 0.88, 0.16, always, { toggle = always })
	round("Reload", 0.62, 0.36, 0.16, live("Reload"))
	round("Swap", 0.84, 0.36, 0.16, function()
		return not Keybinds.live("CamDetonate")
	end)
	round("CamDrop", 0.62, 0.36, 0.16, live("CamDrop"))
	round("CamDetonate", 0.84, 0.36, 0.16, live("CamDetonate"))
	round("Use", 0.38, 0.76, 0.16, function()
		return BombController:claims()
	end)
	round("PickUp", 0.38, 0.76, 0.16, function()
		return not BombController:claims() and InventoryController:offering()
	end)
	round("Leaderboard", 0.42, 0.2, 0.14, live("Leaderboard"), { toggle = always })
	round("Map", 0.58, 0.2, 0.14, Minimap.canOpen)
	round("Ping", 0.74, 0.2, 0.14, live("Ping"))
	round("Shop", 0.9, 0.2, 0.14, buying)
	round("Drop", 0.9, 0.2, 0.14, function()
		return not buying()
	end)
	-- (in the places of Ping and Shop, which the dead don't have: the combat report is under them)
	round("SpectatePrevious", 0.74, 0.2, 0.14, live("SpectatePrevious"))
	round("SpectateNext", 0.9, 0.2, 0.14, live("SpectateNext"))

	-- the ability bar: a button over each of its diamonds
	local bar = Hud.parts().abilityBar
	for id, box in { AbilityQ = bar.Q, AbilityE = bar.E, Gadget = bar.Gadget } do
		local button: TextButton = New "TextButton" {
			Name = id,
			Active = true,
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Selectable = false,
			Text = "",
			Visible = false,
			ZIndex = 2,
		}
		button.Parent = gui
		table.insert(bars, { button = button, frame = box.frame })
		add({
			id = id,
			button = button,
			shown = function()
				return bar.frame.Visible and box.frame.Visible
			end,
			toggle = nil,
			on = false,
			drags = true,
			solid = false,
		})
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	-- closing the open map, which covers everything else
	local over = New "ScreenGui" { Name = "TouchMap", DisplayOrder = MAP_ORDER, ResetOnSpawn = false }
	local close: TextButton = New "TextButton" {
		Name = "CloseMap",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Parts.White,
		BorderSizePixel = 0,
		FontFace = Parts.Bold,
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(120, 44),
		Text = "CLOSE MAP",
		TextColor3 = Parts.Black,
		TextSize = 16,
		Visible = false,
	}
	close.Parent = over
	over.Parent = gui.Parent
	close.Activated:Connect(function()
		Minimap.setOpen(false)
	end)
	RunService.PreRender:Connect(function()
		close.Visible = Minimap.isOpen() and Keybinds.device() == "Touch"
	end)
end

-- Ours takes the place of Roblox's jump button; its thumbstick stays.
local function hideJump(touchGui: Instance)
	local function hide(item: Instance)
		if item.Name == "JumpButton" and item:IsA("GuiObject") then
			item.Visible = false
			item:GetPropertyChangedSignal("Visible"):Connect(function()
				item.Visible = false
			end)
		end
	end
	touchGui.DescendantAdded:Connect(hide)
	for _, item in touchGui:GetDescendants() do
		hide(item)
	end
end

-- Everything in the HUD has its place for the screen: what is bigger on a short one (Parts.boost) moves out of the way of
-- the rest, and on a touch screen the abilities, the ammo and the health bar move out from under the buttons and the
-- thumbstick. For a mouse or a controller on a screen that isn't short, all of it is where it was made.
local STICK = 110 -- pixels from the left that a phone's thumbstick takes
local nameLimit = Instance.new("UITextSizeConstraint")
local places: { [GuiObject]: UDim2 } = {}
local function put(part: GuiObject, goal: (UDim2) -> UDim2)
	places[part] = places[part] or HudSway.rest(part)
	HudSway.place(part, goal(places[part]))
end

local function arrange()
	local parts = Hud.parts()
	local touch = Keybinds.device() == "Touch"
	local screen = workspace.CurrentCamera.ViewportSize
	if screen.X < 1 or screen.Y < 1 then
		return
	end
	local room = math.max(gui.AbsoluteSize.Y, 1)
	local side = math.clamp(room * CLUSTER, math.min(room, LEAST), MOST)
	cluster.Size = UDim2.fromOffset(side, side)

	local big = Parts.boost()
	local rise = 0.2 * (big - 1) -- the ability bar is that much taller (it is 0.2 of the HUD high)
	local x, left = 0.5, 0
	if not touch then
		rise += 0.08 * (big - 1) -- the names of its keys are under it
	end
	if touch then
		-- the bar ends where the cluster's buttons begin (it is twice as wide as high, in a HUD with a padding all round)
		local wide = 0.4 * 0.915 * big * screen.Y
		x = (screen.X - side * 0.7 - 6 - wide / 2) / screen.X
		left = (x - wide / 2 / screen.X - 0.015 - 0.025) / 0.95
		x = math.clamp((x - 0.025) / 0.95, 0.36, 0.7)
	end
	put(parts.abilityBar.frame, function()
		return UDim2.fromScale(x, 0.8 - rise)
	end)
	put(parts.prompts, function(at)
		return UDim2.fromScale(at.X.Scale, at.Y.Scale - rise)
	end)
	local up = rise + (if touch and Parts.compact() then 0.19 else 0) -- on a phone the combat report reaches this far left
	for _, part in { parts.spectateName, parts.spectateHint } do
		put(part, function(at)
			return UDim2.fromScale(at.X.Scale, at.Y.Scale - up)
		end)
	end
	put(parts.bombNotice.frame, function(at)
		return UDim2.fromScale(at.X.Scale, 0.15 + (at.Y.Scale - 0.15) * big)
	end)
	put(parts.ammo, function(at)
		return if touch then UDim2.fromScale(left, 1) else at
	end)
	put(parts.gunStatus, function(at)
		return UDim2.fromScale(if touch then left else at.X.Scale, (if touch then 0.94 else at.Y.Scale) - 0.06 * (math.min(big, 1.2) - 1))
	end)
	-- its name is on two lines, as wide as there is room beside the thumbstick
	local small = touch and Parts.compact()
	local label = parts.gunStatus :: TextLabel
	local around = label.Parent
	local box = if around and around:GetAttribute("GlitchWrap") then around :: GuiObject else label
	local share = ((left * 0.95 + 0.025) * screen.X - STICK) / (0.95 * screen.X) / big
	box.Size = if small then UDim2.fromScale(math.clamp(share, 0.08, 0.16), 0.055) else UDim2.fromScale(0.16, 0.03)
	label.TextYAlignment = if small then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Center
	nameLimit.MaxTextSize = 12
	nameLimit.Parent = if small then label else nil
	if not touch then
		put(parts.vitals.frame, function(at)
			return at
		end)
	end
	-- the top bar is in the middle, between the buttons at the top left and as much on the other side; or on a phone, where
	-- that isn't enough, in the middle of what is left between them and the Settings button
	local from = Parts.topLeft() + 8
	local middle, wide = screen.X / 2, screen.X - from * 2
	if Parts.compact() then
		local to = screen.X - (if touch then 114 else 18)
		middle, wide = (from + to) / 2, to - from
	end
	parts.topBar.fit(wide)
	put(parts.topBar.frame, function(at)
		return at + UDim2.fromOffset(math.round(middle - screen.X / 2), 0)
	end)
end

-- On a touch screen the shield and the health bar are under the minimap, out of the way of the thumbstick. (The map is moved, and has a size
-- they can set, so this looks every frame.)
local function placeVitals()
	local parts = Hud.parts()
	local map = parts.minimap.frame :: GuiObject
	if Keybinds.device() ~= "Touch" or Minimap.isOpen() then
		return
	end
	local screen = map.Parent :: ScreenGui
	local tall = 0.068 * 0.915 * Parts.boost() * screen.AbsoluteSize.Y
	local y = map.AbsolutePosition.Y + map.AbsoluteSize.Y - screen.AbsolutePosition.Y - 0.05 * screen.AbsoluteSize.Y + tall + 2
	put(parts.vitals.frame, function()
		return UDim2.fromOffset(0, math.round(y))
	end)
end

local function showing(): boolean
	return Keybinds.device() == "Touch"
		and not Hud.covered
		and not MouseController.free
		and not Settings.isOpen()
		and not ReplayLog.active
		and not MatchScreens.isOver()
end

local function showGlow()
	local target: TextButton? = nil
	local solid = false
	for _, item in items do
		if lit and item.id == lit and item.button.Visible then
			target, solid = item.button, item.solid
		end
	end
	glow.Visible, halo.Visible = target ~= nil, target ~= nil
	glowWords.Visible = target ~= nil and litWords ~= nil
	if not target then
		return
	end
	local size = target.AbsoluteSize
	local middle = target.AbsolutePosition + size / 2 - gui.AbsolutePosition
	local spread = os.clock() % PULSE / PULSE
	for _, part in { glow, halo } do
		part.Position = UDim2.fromOffset(middle.X, middle.Y)
		part.Rotation = if solid then 0 else 45; -- (the ability bar's are diamonds)
		(part:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(if solid then 0.5 else 0, 0);
		(part:FindFirstChildOfClass("UIStroke") :: UIStroke).LineJoinMode = if solid then Enum.LineJoinMode.Round else Enum.LineJoinMode.Miter
	end
	glow.Size = UDim2.fromOffset(size.X + 4, size.Y + 4)
	glow.BackgroundTransparency = 0.45 + 0.3 * spread
	halo.Size = UDim2.fromOffset(size.X * (1 + 0.45 * spread), size.Y * (1 + 0.45 * spread));
	(halo:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = spread
	glowWords.Text = litWords or ""
	glowWords.Position = UDim2.fromOffset(middle.X, middle.Y - size.Y * (if solid then 0.5 else 0.71) - 8)
end

-- Lights up the button for `id`, with `words` over it if there are any, until it is told another; nil: none. The tutorial's
-- (TutorialHud), which calls this every frame.
function TouchControls.highlight(id: string?, words: string?)
	lit, litWords = id, words
end

local FOR_THE_DEAD = { SpectateNext = true, SpectatePrevious = true, Leaderboard = true, Map = true }

local function update()
	local show = showing()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	alive = humanoid ~= nil and humanoid.Health > 0
	for _, bar in bars do
		local at, size = bar.frame.AbsolutePosition, bar.frame.AbsoluteSize
		bar.button.Position = UDim2.fromOffset(at.X - gui.AbsolutePosition.X, at.Y - gui.AbsolutePosition.Y)
		bar.button.Size = UDim2.fromOffset(size.X, size.Y)
	end
	placeVitals()
	-- the scoreboard is as wide as the screen, so the others are out of its way meanwhile (but not what is held down)
	local scores = Keybinds.pressing("Leaderboard")
	for _, item in items do
		local clear = not scores or item.on or item.id == "Leaderboard"
		local visible = show and clear and (alive or FOR_THE_DEAD[item.id] == true or (item.id == "Fire" and PassiveController:primed())) and item.shown()
		item.button.Visible = visible
		if item.id == "Leaderboard" then -- beside the scoreboard while that is up
			item.button.Position = UDim2.fromScale(if scores then 0.9 else 0.42, 0.2)
		end
		-- let go of when it goes away, or when what it had pressed was switched off (another weapon taken out)
		local settled = os.clock() - (item.since or 0) > SETTLE
		if item.on and (not visible or (settled and not Keybinds.pressing(item.id))) then
			letGo(item)
		end
	end
	showGlow()
end

function TouchControls.start(_self)
	build()
	local playerGui = player:WaitForChild("PlayerGui")
	playerGui.ChildAdded:Connect(function(child)
		if child.Name == "TouchGui" then
			hideJump(child)
		end
	end)
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if touchGui then
		hideJump(touchGui)
	end
	UserInputService.TouchEnded:Connect(function(input)
		local item = down[input]
		down[input] = nil
		if item and item.on then
			letGo(item)
		end
	end)
	Keybinds.onChanged(arrange)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(arrange)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	arrange()
	task.delay(1, arrange) -- once everything in the HUD is in its place
	RunService.PreRender:Connect(update)
end

return TouchControls
