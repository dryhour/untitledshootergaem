-- What the tutorial shows, in place of words (TutorialController calls update every frame): how far along it is, a
-- waypoint where to go (on the ground, on the screen and on the map), the keys to press, which light up as they are
-- pressed, and which way the defenders are. Whatever is off the screen gets an arrow at its edge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Components = script.Parent.Parent:WaitForChild("Components")
local ItemIcon = require(Components:WaitForChild("ItemIcon"))
local New = require(Components:WaitForChild("New"))
local Notice = require(Components:WaitForChild("Hud"):WaitForChild("Notice"))
local Parts = require(Components:WaitForChild("Parts"))
local Minimap = require(script.Parent:WaitForChild("Minimap"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local GO = Color3.fromRGB(105, 225, 165)
local FOE = Color3.fromRGB(255, 80, 70)
local METRES = 0.28 -- in a stud
local MAP_EVERY = 3 -- seconds between the rings on the map
local EDGE = 0.07 -- how far in from the sides the arrows are
local KEY, BIG = 46, 26 -- pixels, on a screen 1080 high: a key, and a waypoint

-- The keys shown for each thing to do (the TutorialCue attribute). `id`: a key in Keybinds; `item`: its picture.
type Press = { id: string?, item: string?, hold: boolean?, no: boolean? }
local CUES: { [string]: { Press } } = {
	Move = { {} }, -- (without an id: the keys we walk with)
	Stop = { { no = true } },
	Ping = { { id = "Ping" } },
	Shoot = { { id = "Aim" }, { id = "Fire" } },
	Reload = { { id = "Reload" } },
	Plant = { { id = "Use", hold = true } },
	Zap = { { id = "AbilityQ", item = "Shock" }, { id = "Fire" } },
	Grenade = { { id = "Slot4", item = "Grenade" }, { id = "Fire" } },
}

export type State = { step: number?, steps: number?, left: number?, title: string?, go: Vector3?, cue: string?, foes: { Model } }

local TutorialHud = {}

---------------------------------------------------------------------
-- The keys
---------------------------------------------------------------------
type Shown = { frame: GuiObject, set: (now: boolean, time: number) -> () }

local function box(name: string, width: number, height: number, children: { any }): Frame
	children.Name = name
	children.BackgroundTransparency = 1
	children.Size = UDim2.fromOffset(width, height)
	return New "Frame" (children)
end

-- W over A, S and D, or a stick being pushed. `no`: crossed out.
local function walking(no: boolean?): Shown
	local color = if no then FOE else Parts.White
	if Keybinds.device() ~= "Keys" then
		local knob: Frame = New "Frame" {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			Size = UDim2.fromOffset(34, 34),
			New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
		}
		local ring = box("Stick", 80, 80, { New "UICorner" { CornerRadius = UDim.new(0.5, 0) }, New "UIStroke" { Color = color, Thickness = 3 }, knob })
		return {
			frame = ring,
			set = function(_, time)
				knob.Position = UDim2.fromScale(0.5, if no then 0.5 else 0.5 - 0.3 * math.abs(math.sin(time * 2.5)))
			end,
		}
	end
	local size, gap = 36, 4
	local caps: { [Enum.KeyCode]: TextLabel } = {}
	local frame = box("Walk", size * 3 + gap * 2, size * 2 + gap, {})
	for key, at in { [Enum.KeyCode.W] = { 1, 0 }, [Enum.KeyCode.A] = { 0, 1 }, [Enum.KeyCode.S] = { 1, 1 }, [Enum.KeyCode.D] = { 2, 1 } } do
		local cap: TextLabel = New "TextLabel" {
			Name = key.Name,
			BackgroundTransparency = 0.1,
			FontFace = Parts.Roboto,
			Position = UDim2.fromOffset(at[1] * (size + gap), at[2] * (size + gap)),
			Size = UDim2.fromOffset(size, size),
			Text = key.Name,
			TextColor3 = Parts.Black,
			TextSize = 20,
		}
		cap.Parent = frame
		caps[key] = cap
	end
	if no then
		local slash: Frame = New "Frame" {
			Name = "Slash",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = FOE,
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = -32,
			Size = UDim2.fromOffset(136, 6),
			ZIndex = 3,
		}
		slash.Parent = frame
	end
	return {
		frame = frame,
		set = function()
			for key, cap in caps do
				cap.BackgroundColor3 = if not UserInputService:IsKeyDown(key) then Parts.White elseif no then FOE else GO
			end
		end,
	}
end

-- One key, or a mouse with the button to press filled in.
local function pressing(press: Press): Shown
	local id = press.id :: string
	local key = Keybinds.get(id)
	local mouse = Keybinds.device() == "Keys" and (key == Enum.KeyCode.MouseLeftButton or key == Enum.KeyCode.MouseRightButton)
	local lit: GuiObject
	local face: GuiObject
	if mouse then
		local right = key == Enum.KeyCode.MouseRightButton
		local button: Frame = New "Frame" {
			Name = "Button",
			AnchorPoint = Vector2.new(if right then 1 else 0, 0),
			Position = UDim2.new(if right then 1 else 0, if right then -4 else 4, 0, 4),
			Size = UDim2.new(0.5, -6, 0, 24),
			New "UICorner" { CornerRadius = UDim.new(0, 9) },
		}
		lit = button
		face = box("Mouse", 44, 64, {
			New "UICorner" { CornerRadius = UDim.new(0, 20) },
			New "UIStroke" { Color = Parts.White, Thickness = 3 },
			New "Frame" { Name = "Middle", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(2, 30) },
			New "Frame" { Name = "Under", Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 2) },
			button,
		})
	else
		local cap: TextLabel = New "TextLabel" {
			Name = "Key",
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 0.1,
			FontFace = Parts.Roboto,
			Size = UDim2.fromOffset(0, KEY),
			Text = Keybinds.label(id),
			TextColor3 = Parts.Black,
			TextSize = 26,
			New "UIPadding" { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) },
			New "UISizeConstraint" { MinSize = Vector2.new(KEY, KEY) },
		}
		lit, face = cap, cap
	end
	face.LayoutOrder = 2
	local frame: CanvasGroup = New "CanvasGroup" {
		Name = id,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		New "UIPadding" { PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 6) },
		New "UIListLayout" {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
		face,
	}
	if press.item then
		local icon = ItemIcon.new(UDim2.fromScale(0.5, 0.5), 1, 0, 1)
		icon.set(press.item, press.item)
		local holder = box("Picture", 52, 52, { icon })
		holder.LayoutOrder = 1
		holder.Parent = frame
	end
	local fill: Frame? = nil
	if press.hold then
		local bar: Frame = New "Frame" { Name = "Fill", BackgroundColor3 = GO, Size = UDim2.fromScale(0, 1) }
		fill = bar
		local under: Frame = New "Frame" {
			Name = "Hold",
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.4,
			LayoutOrder = 3,
			Size = UDim2.fromOffset(84, 7),
			bar,
		}
		under.Parent = frame
	end
	return {
		frame = frame,
		set = function(now, time)
			local down = Keybinds.held(id)
			lit.BackgroundColor3 = if down then GO elseif now then Parts.White:Lerp(GO, 0.3 + 0.3 * math.sin(time * 6)) else Parts.White
			frame.GroupTransparency = if now then 0 else 0.6
			if fill then
				fill.Size = UDim2.fromScale(math.min((time % 1.8) / 1.4, 1), 1)
			end
		end,
	}
end

---------------------------------------------------------------------
-- The marks
---------------------------------------------------------------------
type Mark = { frame: Frame, halo: Frame, arrow: Frame, far: TextLabel, ring: Frame }

local function diamond(name: string, size: number, color: Color3, z: number): Frame
	return New "Frame" {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color,
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = 45,
		Size = UDim2.fromOffset(size, size),
		ZIndex = z,
	}
end

local function newMark(parent: Instance, color: Color3): Mark
	local halo = diamond("Halo", BIG, color, 1)
	local function bar(up: number): Frame
		return New "Frame" {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			Position = UDim2.new(1, 0, 0.5, 6 * up),
			Rotation = -45 * up,
			Size = UDim2.fromOffset(20, 5),
		}
	end
	local arrow = box("Arrow", 64, 64, { bar(-1), bar(1) })
	local far: TextLabel = New "TextLabel" {
		Name = "Far",
		AnchorPoint = Vector2.new(0.5, 0),
		FontFace = Parts.Roboto,
		Position = UDim2.new(0.5, 0, 0.5, 24),
		Size = UDim2.fromOffset(90, 22),
		Text = "",
		TextSize = 20,
		TextStrokeTransparency = 0.4,
	}
	local inner = diamond("Inner", 10, Parts.Black, 3)
	inner.BackgroundTransparency = 0.25
	local frame = box("Mark", 64, 64, { halo, diamond("Diamond", BIG, color, 2), inner, arrow, far, Parts.fit() })
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Visible = false
	frame.Parent = parent
	-- round a head: where to aim
	local ring: Frame = New "Frame" {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
		New "UIStroke" { Color = Parts.White, Thickness = 2 },
	}
	ring.Parent = parent
	return { frame = frame, halo = halo, arrow = arrow, far = far, ring = ring }
end

-- Puts it over `at`, or at the side of the screen that is on, `row` places down. Whether `at` is on the screen.
local function put(mark: Mark, at: Vector3, time: number, row: number): boolean
	local screen = camera.ViewportSize
	local seen = camera:WorldToViewportPoint(at)
	local x, y = seen.X / screen.X, seen.Y / screen.Y
	local on = seen.Z > 0 and x > EDGE and x < 1 - EDGE and y > 0.12 and y < 0.82
	if not on then
		local right = camera.CFrame:PointToObjectSpace(at).X > 0
		x = if right then 1 - EDGE else EDGE
		y = 0.5 + 0.09 * row
		mark.arrow.Rotation = if right then 0 else 180
		mark.arrow.Position = UDim2.fromOffset(math.sin(time * 7) * 4 * (if right then 1 else -1), 0)
	end
	mark.arrow.Visible = not on
	mark.frame.Position = UDim2.fromScale(x, y)
	local pulse = time % 1.3 / 1.3
	mark.halo.Size = UDim2.fromOffset(BIG + 28 * pulse, BIG + 28 * pulse)
	mark.halo.BackgroundTransparency = 0.45 + 0.55 * pulse
	return on
end

---------------------------------------------------------------------

local gui: ScreenGui
local pips: Frame
local clock: Frame
local clockFill: Frame
local clockText: TextLabel
local panel: Frame
local notice: any
local mark: Mark
local foeMarks: { Mark } = {}
local ground: { CylinderHandleAdornment } = {} -- the ring and the light over it
local shownKeys: { Shown } = {}
local shownCue: string? = nil
local at = 1 -- which of the keys is next
local wasDown = false
local longest = 0 -- seconds the bomb had at first
local mapAt = 0
local lastGo: Vector3? = nil

local function build()
	pips = New "Frame" {
		Name = "Steps",
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 6),
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder },
		Parts.fit(),
	}
	clockFill = New "Frame" { Name = "Fill", BackgroundColor3 = FOE, Size = UDim2.fromScale(1, 1) }
	clockText = New "TextLabel" {
		Name = "Seconds",
		AnchorPoint = Vector2.new(0.5, 0),
		FontFace = Parts.Roboto,
		Position = UDim2.new(0.5, 0, 1, 4),
		Size = UDim2.fromOffset(120, 34),
		TextSize = 32,
		TextStrokeTransparency = 0.5,
	}
	clock = New "Frame" {
		Name = "Bomb",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		Size = UDim2.fromOffset(260, 6),
		Visible = false,
		clockFill,
		clockText,
		Parts.fit(),
	}
	panel = New "Frame" {
		Name = "Keys",
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.5,
		Visible = false,
		New "UIPadding" { PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10) },
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 14),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		},
		Parts.fit(),
	}
	notice = Notice.new("Done", 0.15)
	gui = New "ScreenGui" {
		Name = "Tutorial",
		DisplayOrder = 2, -- under the rest of the screen
		Enabled = false,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		pips,
		clock,
		panel,
		notice.frame,
	}
	Parts.onScreen(gui, function() -- on a phone, lower: Roblox's buttons are bigger there
		local top = if Parts.compact() then 0.15 else 0.08
		pips.Position = UDim2.fromScale(0.5, top)
		clock.Position = UDim2.new(0.5, 0, top, 16)
	end)
	mark = newMark(gui, GO)
	for i = 1, 2 do
		ground[i] = New "CylinderHandleAdornment" {
			Name = "TutorialWaypoint",
			Adornee = workspace.Terrain,
			Color3 = GO,
			Transparency = 0.55,
			Visible = false,
		}
		ground[i].Parent = workspace.Terrain
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function setKeys(cue: string?, time: number, onMark: boolean)
	local presses = cue and CUES[cue]
	local want: string? = nil
	if presses then -- made again when what they are playing with, or a key, has changed
		want = cue :: string .. Keybinds.device()
		for _, press in presses do
			want ..= if press.id then "," .. Keybinds.label(press.id) else ""
		end
	end
	if want ~= shownCue then
		shownCue, at = want, 1
		for _, shown in shownKeys do
			shown.frame:Destroy()
		end
		table.clear(shownKeys)
		for i, press in presses or {} do
			local shown = if press.id then pressing(press) else walking(press.no)
			shown.frame.LayoutOrder = i
			shown.frame.Parent = panel
			shownKeys[i] = shown
		end
	end
	panel.Visible = presses ~= nil
	if not presses then
		return
	end
	-- which of two comes next
	if cue == "Shoot" then
		at = if Keybinds.held("Aim") then 2 else 1
	elseif cue == "Grenade" then
		at = if Held.isA(Held.get(player), "Grenade") then 2 else 1
	elseif cue == "Zap" then
		local down = Keybinds.held("AbilityQ")
		if down and not wasDown then
			at = 3 - at
		elseif at == 2 and Keybinds.held("Aim") then
			at = 1 -- that puts it away
		end
		wasDown = down
	end
	for i, shown in shownKeys do
		shown.set(i == at, time)
	end
	-- the ping's key goes with the place to ping
	panel.Position = if onMark and cue == "Ping" then mark.frame.Position + UDim2.fromScale(0, 0.12) else UDim2.fromScale(0.5, 0.64)
end

local function setGround(go: Vector3?, time: number)
	for _, part in ground do
		part.Visible = go ~= nil
	end
	if go then
		local pulse = time % 1.3 / 1.3
		local ring, light = ground[1], ground[2]
		local flat = CFrame.Angles(math.rad(90), 0, 0) -- they lie along Z
		ring.CFrame = CFrame.new(go + Vector3.yAxis * 0.15) * flat
		ring.Height, ring.Radius, ring.InnerRadius = 0.1, 1.4 + 1.8 * pulse, 1.1 + 1.8 * pulse
		ring.Transparency = 0.2 + 0.8 * pulse
		light.CFrame = CFrame.new(go + Vector3.yAxis * 7) * flat
		light.Height, light.Radius = 14, 0.12
	end
end

function TutorialHud.update(state: State?)
	gui.Enabled = state ~= nil
	if not state then
		setGround(nil, 0)
		return
	end
	local time = os.clock()

	-- how far along
	local steps = if state.step then state.steps or 0 else 0
	for i = 1, math.max(steps, #pips:GetChildren() - 2) do
		local pip = pips:FindFirstChild(tostring(i)) :: Frame?
		if i > steps then
			if pip then
				pip:Destroy()
			end
			continue
		end
		local shown: Frame = pip or New "Frame" { Name = tostring(i), LayoutOrder = i, Size = UDim2.fromOffset(32, 6), Parent = pips, New "UIStroke" { Thickness = 1, Transparency = 0.4 } }
		local step = state.step :: number
		shown.BackgroundColor3 = if i < step then GO else Parts.White
		shown.BackgroundTransparency = if i < step then 0 elseif i == step then 0.25 + 0.25 * math.sin(time * 5) else 0.75
	end
	clock.Visible = state.left ~= nil
	longest = if state.left then math.max(longest, state.left) else 0
	if state.left then
		clockFill.Size = UDim2.fromScale(state.left / math.max(longest, 1), 1)
		clockText.Text = tostring(math.ceil(state.left))
	end
	notice.set(state.title)

	-- where to go
	local go = state.go
	local onMark = false
	mark.frame.Visible = go ~= nil
	setGround(go, time)
	if go then
		local away = (go - camera.CFrame.Position) * Vector3.new(1, 0, 1)
		onMark = put(mark, go + Vector3.yAxis * (if state.cue == "Ping" then 1 else 5), time, 0)
		mark.far.Text = `{math.floor(away.Magnitude * METRES + 0.5)}m`
		if go ~= lastGo or time - mapAt > MAP_EVERY then
			mapAt = time
			Minimap.ping(go, MAP_EVERY)
		end
	end
	lastGo = go

	-- who is coming: an arrow while they are off the screen, a ring round the head while learning to shoot
	local row = 1
	for i = 1, math.max(#state.foes, #foeMarks) do
		local foe = state.foes[i]
		local head = foe and foe:FindFirstChild("Head") :: BasePart?
		local foeMark = foeMarks[i]
		if not head then
			if foeMark then
				foeMark.frame.Visible, foeMark.ring.Visible = false, false
			end
			continue
		end
		if not foeMark then
			foeMark = newMark(gui, FOE)
			foeMarks[i] = foeMark
		end
		local on = put(foeMark, head.Position, time, row)
		foeMark.frame.Visible = not on
		foeMark.ring.Visible = on and state.cue == "Shoot"
		if on then
			local seen = camera:WorldToViewportPoint(head.Position)
			local across = math.max(2.2 * camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)) * seen.Z), 16)
			foeMark.ring.Position = foeMark.frame.Position
			foeMark.ring.Size = UDim2.fromOffset(across, across)
		else
			row += 1
		end
	end

	setKeys(state.cue, time, onMark)
end

function TutorialHud.start()
	build()
end

return TutorialHud
