-- The buttons on a phone or tablet: a cluster under the right thumb, and the ability bar, which can be tapped. Roblox's own
-- thumbstick walks, and dragging anywhere else (or from FIRE) looks around. Each button presses what its key would
-- (Keybinds.press), and only shows while that would do something. It also makes room for them in the HUD.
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
local MatchController = require(Controllers:WaitForChild("MatchController"))
local MouseController = require(Controllers:WaitForChild("MouseController"))
local RoundController = require(Controllers:WaitForChild("RoundController"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Hud = require(script.Parent.Hud)
local HudSway = require(script.Parent.HudSway)
local Minimap = require(script.Parent.Minimap)
local Settings = require(script.Parent.Settings)

local CLUSTER = 0.72 -- of the screen's height: the square in the bottom right corner the buttons are in
local ORDER = 45 -- over the views of the Dropcam and the drone, under a flashbang's white
local MAP_ORDER = 200 -- and the button that closes the map, over it
local SETTLE = 0.15 -- seconds a press has to reach the action before it counts as switched off
local IDLE, PRESSED = 0.6, 0.25 -- how see-through they are

local player = Players.LocalPlayer

type Item = { id: string, button: TextButton, shown: () -> boolean, toggle: (() -> boolean)?, on: boolean, since: number?, drags: boolean, solid: boolean }

local TouchControls = {}

local items: { Item } = {}
local down: { [InputObject]: Item } = {}
local gui: ScreenGui
local cluster: Frame
local bars: { { button: TextButton, frame: GuiObject } } = {}
local alive = false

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

local function build()
	gui = New "ScreenGui" { Name = "TouchControls", DisplayOrder = ORDER, ResetOnSpawn = false }
	cluster = New "Frame" {
		Name = "Cluster",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromScale(CLUSTER, CLUSTER),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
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
	round("Reload", 0.62, 0.36, 0.15, live("Reload"))
	round("Swap", 0.84, 0.36, 0.15, function()
		return not Keybinds.live("CamDetonate")
	end)
	round("CamDrop", 0.62, 0.36, 0.15, live("CamDrop"))
	round("CamDetonate", 0.84, 0.36, 0.15, live("CamDetonate"))
	round("Use", 0.38, 0.76, 0.16, function()
		return BombController:claims()
	end)
	round("PickUp", 0.38, 0.76, 0.16, function()
		return not BombController:claims() and InventoryController:offering()
	end)
	round("Leaderboard", 0.42, 0.2, 0.12, live("Leaderboard"), { toggle = always })
	round("Map", 0.58, 0.2, 0.12, Minimap.canOpen)
	round("Ping", 0.74, 0.2, 0.12, live("Ping"))
	round("Shop", 0.9, 0.2, 0.12, buying)
	round("Drop", 0.9, 0.2, 0.12, function()
		return not buying()
	end)
	round("SpectatePrevious", 0.55, 0.62, 0.2, live("SpectatePrevious"))
	round("SpectateNext", 0.82, 0.62, 0.2, live("SpectateNext"))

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

-- The abilities and the ammo move out from under the buttons, and go back for a mouse or a controller.
local places: { [GuiObject]: UDim2 } = {}
local function arrange()
	local parts = Hud.parts()
	local touch = Keybinds.device() == "Touch"
	local screen = workspace.CurrentCamera.ViewportSize
	-- the bar ends where the cluster's buttons begin (it is 0.4 of the height wide, in a HUD padded by 0.025 a side)
	local x = ((screen.X - screen.Y * (CLUSTER * 0.7 + 0.2)) / math.max(screen.X, 1) - 0.025) / 0.95
	x = math.clamp(x, 0.42, 0.7)
	local left = x - 0.2 * screen.Y / math.max(screen.X, 1) - 0.02
	for part, goal in {
		[parts.abilityBar.frame] = UDim2.fromScale(x, 0.8),
		[parts.ammo] = UDim2.fromScale(left, 1),
		[parts.gunStatus] = UDim2.fromScale(left, 0.94),
	} do
		if touch then
			places[part] = places[part] or HudSway.rest(part)
			HudSway.place(part, goal)
		elseif places[part] then
			HudSway.place(part, places[part])
		end
	end
end

local function showing(): boolean
	return Keybinds.device() == "Touch"
		and not Hud.covered
		and not MouseController.free
		and not Settings.isOpen()
		and not ReplayLog.active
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
	for _, item in items do
		local visible = show and (alive or FOR_THE_DEAD[item.id] == true) and item.shown()
		item.button.Visible = visible
		-- let go of when it goes away, or when what it had pressed was switched off (another weapon taken out)
		local settled = os.clock() - (item.since or 0) > SETTLE
		if item.on and (not visible or (settled and not Keybinds.pressing(item.id))) then
			letGo(item)
		end
	end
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
	task.delay(1, arrange) -- once everything in the HUD is in its place
	RunService.PreRender:Connect(update)
end

return TouchControls
