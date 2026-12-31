-- What the tutorial shows (TutorialController calls update every frame), out of the same pieces as the rest of the HUD:
-- a short line of what to do (Notice), the bar at the top with who is left and the bomb's time (TopBar), and a waypoint where
-- to go: on the ground, on the screen and on the map. A waypoint or a defender that is off the screen gets an arrow at its edge.
-- The key to press is over the one it is for (KeyPrompt); on a touch screen its button there lights up instead (TouchControls).
-- With the zap in hand it shows where to throw it: where to look, how far it reaches round them, and where it would land now.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared:WaitForChild("AbilityConfig"))
local Agents = require(Shared:WaitForChild("Agents"))
local Aim = require(Shared:WaitForChild("AbilityAim"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Held = require(Shared:WaitForChild("Held"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local KeyPrompt = require(Components:WaitForChild("Hud"):WaitForChild("KeyPrompt"))
local New = require(Components:WaitForChild("New"))
local Notice = require(Components:WaitForChild("Hud"):WaitForChild("Notice"))
local Parts = require(Components:WaitForChild("Parts"))
local AbilityAim = require(script.Parent:WaitForChild("AbilityAim"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Minimap = require(script.Parent:WaitForChild("Minimap"))
local RollingText = require(script.Parent:WaitForChild("RollingText"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local BombController = require(script.Parent.Parent.Parent:WaitForChild("Controllers"):WaitForChild("BombController"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local METRES = 0.28 -- in a stud
local MAP_TIME = 3 -- seconds a new waypoint is ringed on the map
local PULSE = 1.3 -- seconds a new waypoint takes to spread, once
local EDGE = 0.07 -- how far in from the sides the arrows are
local BIG = 30 -- pixels, on a screen 1080 high: a waypoint's diamond
local OVER, UNDER = 32, 58 -- pixels from the middle of a mark to the key over it, or under it (and its distance)
local TOP = 0.25 -- how far down the screen the line of what to do reaches: the key keeps under it
local REACH = AbilityConfig.Shock.Radius -- studs from where the zap sticks: whom it catches
local GOOD = Color3.fromRGB(105, 230, 130) -- it would catch them, thrown now

-- What to press for each thing to do (the TutorialCue attribute): a key's id (Keybinds) and what it does. `touch`: the
-- button's, where that is another. `inHand`: once the thing is in hand; `say`: the line of what to do from then on.
type Press = { id: string, touch: string?, words: string, before: string? }
local THROW: Press = { id = "Fire", words = "THROW" }
local CUES: { [string]: { press: Press, inHand: Press?, say: string? } } = {
	Ping = { press = { id = "Ping", words = "PING" } },
	Reload = { press = { id = "Reload", words = "RELOAD" } },
	Zap = { press = { id = "AbilityQ", words = "SHOCK" }, inHand = THROW, say = "THROW IT AT THEIR FEET" },
	Grenade = { press = { id = "Slot4", touch = "Gadget", words = "GRENADE" }, inHand = THROW },
	Plant = { press = { id = "Use", words = "PLANT", before = "HOLD" } },
}

-- `theirs`: the defenders' agents, with a minus after the dead
export type State = { step: number?, steps: number?, left: number?, say: string?, go: Vector3?, cue: string?, theirs: string?, foes: { Model } }

local TutorialHud = {}

---------------------------------------------------------------------
-- The marks
---------------------------------------------------------------------
type Mark = { frame: Frame, halo: Frame, arrow: Frame, far: TextLabel }

-- A dark diamond with two lit corners, like the clock's and the abilities', and an arrow beside it.
local function newMark(parent: Instance, color: Color3): Mark
	local middle = Vector2.new(0.5, 0.5)
	local function diamond(name: string, size: number, z: number, children: { any }): Frame
		children.Name = name
		children.AnchorPoint = middle
		children.Position = UDim2.fromScale(0.5, 0.5)
		children.Rotation = 45
		children.Size = UDim2.fromOffset(size, size)
		children.ZIndex = z
		return New "Frame" (children)
	end
	local function bar(up: number): Frame
		return New "Frame" {
			AnchorPoint = middle,
			BackgroundColor3 = color,
			Position = UDim2.new(1, 4, 0.5, 5 * up),
			Rotation = -45 * up,
			Size = UDim2.fromOffset(16, 3),
			ZIndex = 3,
		}
	end
	local halo = diamond("Halo", BIG, 1, { BackgroundTransparency = 1, New "UIStroke" { Color = color, LineJoinMode = Enum.LineJoinMode.Miter, Thickness = 2 } })
	local arrow: Frame = New "Frame" { Name = "Arrow", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), bar(-1), bar(1) }
	local far: TextLabel = New "TextLabel" {
		Name = "Far",
		AnchorPoint = Vector2.new(0.5, 0),
		FontFace = Parts.Roboto,
		Position = UDim2.new(0.5, 0, 0.5, BIG * 0.8),
		Size = UDim2.fromOffset(90, 22),
		Text = "",
		TextSize = 19,
		ZIndex = 3,
		New "UIShadow" { BlurRadius = UDim.new(0, 8), Mode = Enum.ApplyShadowMode.Text, Transparency = 0.2 },
	}
	local frame: Frame = New "Frame" {
		Name = "Mark",
		AnchorPoint = middle,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(64, 64),
		Visible = false,
		halo,
		diamond("Box", BIG, 2, {
			BackgroundColor3 = Color3.fromRGB(35, 35, 35),
			BackgroundTransparency = 0.35,
			New "UIBlur" {},
			Parts.outline(0.09, { Color = color, New "UIGradient" { Rotation = 45, Transparency = Parts.fade(0, 0, 0.5014, 0.8, 1, 0) } }),
		}),
		diamond("Core", 9, 3, { BackgroundColor3 = color }),
		arrow,
		far,
		Parts.fit(),
	}
	frame.Parent = parent
	return { frame = frame, halo = halo, arrow = arrow, far = far }
end

-- Puts it over `at`, or at the side of the screen that is on, `row` places down. Whether `at` is on the screen.
-- `pulse` is how far its halo has spread, 0 to 1.
local function put(mark: Mark, at: Vector3, time: number, row: number, pulse: number): boolean
	local screen = camera.ViewportSize
	local seen = camera:WorldToViewportPoint(at)
	local x, y = seen.X / screen.X, seen.Y / screen.Y
	local on = seen.Z > 0 and x > EDGE and x < 1 - EDGE and y > 0.12 and y < 0.82
	if not on then
		local right = camera.CFrame:PointToObjectSpace(at).X > 0
		x = if right then 1 - EDGE else EDGE
		y = 0.5 + 0.09 * row
		mark.arrow.Rotation = if right then 0 else 180
		mark.arrow.Position = UDim2.fromOffset(math.sin(time * 7) * 4, 0)
	end
	mark.arrow.Visible = not on
	mark.frame.Position = UDim2.fromScale(x, y)
	mark.halo.Visible = pulse < 1
	mark.halo.Size = UDim2.fromOffset(BIG + 26 * pulse, BIG + 26 * pulse);
	(mark.halo:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 0.3 + 0.7 * pulse
	return on
end

---------------------------------------------------------------------

local gui: ScreenGui
local notice: any
local keys: any -- KeyPrompt
local bar: any = nil -- the HUD's own, which nothing else uses in the tutorial's own server
local mark: Mark
local foeMarks: { Mark } = {}
local ground: { CylinderHandleAdornment } = {} -- the ring and the light over it
local reach: CylinderHandleAdornment, landing: CylinderHandleAdornment -- round who to zap, and where it would land now
local goAt = 0 -- os.clock() the waypoint came to where it is
local lastGo: Vector3? = nil
local sight = RaycastParams.new() -- from us to a defender
sight.RespectCanCollide = true

local function build()
	notice = Notice.new("TutorialLine", 0.15)
	notice.frame.Size = UDim2.fromScale(0.32, 0.08)
	Parts.fit(Parts.boost).Parent = notice.frame
	gui = New "ScreenGui" {
		Name = "Tutorial",
		DisplayOrder = 2, -- under the rest of the screen
		Enabled = false,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Global,
		notice.frame,
	}
	keys = KeyPrompt.new(gui)
	mark = newMark(gui, Parts.White)
	local function cylinder(name: string): CylinderHandleAdornment
		local new: CylinderHandleAdornment = New "CylinderHandleAdornment" {
			Name = name,
			Adornee = workspace.Terrain,
			Color3 = Parts.White,
			Transparency = 0.5,
			Visible = false,
		}
		new.Parent = workspace.Terrain
		return new
	end
	ground[1], ground[2] = cylinder("TutorialWaypoint"), cylinder("TutorialWaypoint")
	reach, landing = cylinder("TutorialReach"), cylinder("TutorialLanding")
	reach.Height, reach.Radius, reach.InnerRadius = 0.1, REACH, REACH - 0.35
	landing.Height, landing.Radius = 0.1, 0.7
	if FLAGS.MODE == "tutorial" then
		bar = Hud.parts().topBar
		bar.ourScore.TextColor3, bar.theirScore.TextColor3 = UI.Ours, UI.Theirs
		RollingText.attach(bar.timer)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- The match's bar: us and the defenders who are left, which step this is, and the bomb's time once it is planted.
local function setBar(state: State)
	local theirs = state.theirs
	bar.frame.Visible = theirs ~= nil
	if not theirs then
		return
	end
	local over = state.step == nil
	bar.ourScore.Text, bar.theirScore.Text = if over then "1" else "0", "0"
	bar.planted.Visible = state.left ~= nil
	bar.timer.TextColor3 = if over then UI.Ours elseif state.left and state.left <= 10 then UI.Theirs else Parts.White
	if over then
		bar.status.Text, bar.timer.Text = "ROUND OVER", "WON"
	elseif state.left then
		bar.status.Text, bar.timer.Text = "", UI.clock(state.left) -- (the banner says PLANTED)
	else
		bar.status.Text, bar.timer.Text = "TUTORIAL", `{state.step}/{state.steps}`
	end
	local function icon(id: string?, alive: boolean, health: number?): any
		local agent = id and Agents.All[id]
		return { short = if agent then agent.Short else "?", icon = agent and agent.Icon, color = agent and agent.Color, alive = alive, health = health }
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1) else 0
	bar.setTeam(true, { icon(player:GetAttribute("Agent") :: string?, health > 0, health) })
	local list = {}
	for _, id in string.split(theirs, " ") do
		table.insert(list, icon((string.gsub(id, "%-$", "")), string.sub(id, -1) ~= "-"))
	end
	bar.setTeam(false, list)
end

local function setGround(go: Vector3?)
	for _, part in ground do
		part.Visible = go ~= nil
	end
	if go then
		local ring, light = ground[1], ground[2]
		local flat = CFrame.Angles(math.rad(90), 0, 0) -- they lie along Z
		ring.CFrame = CFrame.new(go + Vector3.yAxis * 0.15) * flat
		ring.Height, ring.Radius, ring.InnerRadius = 0.1, 2, 1.8
		ring.Transparency = 0.35
		light.CFrame = CFrame.new(go + Vector3.yAxis * 7) * flat
		light.Height, light.Radius = 14, 0.08
	end
end

-- Shows where to throw the zap at `foe`, with the waypoint's mark where to look. Whether it can: nothing does while they are
-- behind something, or for nil.
local function showThrow(foe: Model?, time: number): boolean
	reach.Visible, landing.Visible = false, false
	local root = foe and foe:FindFirstChild("HumanoidRootPart") :: BasePart?
	local floor = root and workspace:Raycast(root.Position, Vector3.yAxis * -10, Aim.params())
	if not root or not floor then
		return false
	end
	local origin = camera.CFrame.Position
	local direction = Aim.shockAt(origin, floor.Position)
	local _, best = Aim.shockPath(origin, direction or -Vector3.yAxis)
	if not direction or not best or (best.Position - floor.Position).Magnitude > REACH / 2 then
		return false
	end
	local _, now = Aim.shockPath(origin, camera.CFrame.LookVector)
	local good = now ~= nil and (now.Position - root.Position).Magnitude < REACH - 1
	reach.Visible, landing.Visible = true, now ~= nil
	reach.CFrame = CFrame.new(floor.Position + Vector3.yAxis * 0.15) * CFrame.Angles(math.rad(90), 0, 0)
	reach.Transparency = 0.25
	if now then
		landing.CFrame = CFrame.lookAlong(now.Position + now.Normal * 0.15, now.Normal)
	end
	reach.Color3, landing.Color3 = if good then GOOD else Parts.White, if good then GOOD else Parts.White
	mark.frame.Visible = true
	put(mark, origin + direction * 20, time, 0, 1)
	mark.far.Text = if good then "THROW" else "AIM HERE"
	return true
end

-- What to press now for `cue`, and whether the thing it is for is in hand already.
local function pressFor(cue: string?): (Press?, boolean)
	local found = if cue then CUES[cue] else nil
	if not found or (cue == "Plant" and not BombController:claims()) then
		return nil, false
	end
	local ready = false
	if cue == "Zap" then
		local ability = AbilityAim.state("Q")
		ready = ability ~= nil and ability.held == true
	elseif cue == "Grenade" then
		ready = Held.isA(Held.get(player), "Grenade")
	end
	return if ready then found.inHand else found.press, ready
end

-- Puts the key over the mark at `at` (parts of the screen), or under it if asked to or where there is no room. Without one
-- it is under the middle of the screen.
local function placeKeys(at: UDim2?, under: boolean?)
	local screen, size, pixel = camera.ViewportSize, keys.frame.AbsoluteSize, Parts.pixels()
	local x, y = screen.X / 2, screen.Y * 0.64
	if at then
		local side = size.X / 2 + 12
		x = math.clamp(at.X.Scale * screen.X, side, math.max(screen.X - side, side))
		y = at.Y.Scale * screen.Y - OVER * pixel
		if under or y - size.Y < TOP * screen.Y then
			y = at.Y.Scale * screen.Y + UNDER * pixel + size.Y
		end
	end
	keys.frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
end

function TutorialHud.update(state: State?)
	gui.Enabled = state ~= nil and not Hud.covered
	if not state then
		TouchControls.highlight(nil)
		setGround(nil)
		showThrow(nil, 0)
		return
	end
	local time = os.clock()
	local press, inHand = pressFor(state.cue)
	notice.set(if inHand and state.cue then CUES[state.cue].say or state.say else state.say)
	if bar then
		setBar(state)
	end

	-- where to go
	local go = state.go
	mark.frame.Visible = go ~= nil
	setGround(go)
	if go then
		if go ~= lastGo then
			goAt = time
			Minimap.ping(go, MAP_TIME)
		end
		local away = (go - camera.CFrame.Position) * Vector3.new(1, 0, 1)
		put(mark, go + Vector3.yAxis * (if state.cue == "Ping" then 1 else 5), time, 0, math.min((time - goAt) / PULSE, 1))
		mark.far.Text = `{math.floor(away.Magnitude * METRES + 0.5)}M`
	end
	lastGo = go

	-- who is coming: a mark while they are behind something, and an arrow while they are off the screen
	local row = 1
	local nearest: UDim2? = nil -- where the first of them is on the screen
	for i = 1, math.max(#state.foes, #foeMarks) do
		local foe = state.foes[i]
		local head = foe and foe:FindFirstChild("Head") :: BasePart?
		local foeMark = foeMarks[i]
		if not head then
			if foeMark then
				foeMark.frame.Visible = false
			end
			continue
		end
		if not foeMark then
			foeMark = newMark(gui, UI.Theirs)
			foeMarks[i] = foeMark
		end
		local on = put(foeMark, head.Position, time, row, 1)
		local eye = camera.CFrame.Position
		sight.FilterDescendantsInstances = { player.Character :: any, foe :: any }
		local clear = on and workspace:Raycast(eye, head.Position - eye, sight) == nil
		foeMark.frame.Visible = not clear
		nearest = nearest or foeMark.frame.Position
		if not on then
			row += 1
		end
	end

	-- what to press, by what it is for: with the zap in hand that is where to throw it
	local zapping = state.cue == "Zap" and inHand
	local aimed = showThrow(if zapping then state.foes[1] else nil, time)
	local touch = Keybinds.device() == "Touch"
	TouchControls.highlight(if press and touch then press.touch or press.id else nil, press and press.before)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local busy = root ~= nil and root:GetAttribute("Busy") ~= nil -- (planting)
	if press and not touch and not busy and (aimed or not zapping) then
		keys.set({ key = Keybinds.label(press.id), words = press.words, before = press.before })
		keys.press(time)
		placeKeys(if state.cue == "Plant" or state.cue == "Reload" then nil elseif go or aimed then mark.frame.Position else nearest, aimed)
	else
		keys.set(nil)
	end
end

function TutorialHud.start()
	build()
end

return TutorialHud
