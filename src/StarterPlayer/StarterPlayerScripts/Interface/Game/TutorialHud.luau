-- What the tutorial shows (TutorialController calls update every frame), out of the same pieces as the rest of the HUD:
-- a short line of what to do (Notice), the keys for it (ControlHints), the bar at the top with who is left and the
-- bomb's time (TopBar), and a waypoint where to go: on the ground, on the screen and on the map. A waypoint or a
-- defender that is off the screen gets an arrow at its edge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Agents = require(Shared:WaitForChild("Agents"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local ControlHints = require(Components:WaitForChild("Hud"):WaitForChild("ControlHints"))
local New = require(Components:WaitForChild("New"))
local Notice = require(Components:WaitForChild("Hud"):WaitForChild("Notice"))
local Parts = require(Components:WaitForChild("Parts"))
local AbilityAim = require(script.Parent:WaitForChild("AbilityAim"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Minimap = require(script.Parent:WaitForChild("Minimap"))
local RollingText = require(script.Parent:WaitForChild("RollingText"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local METRES = 0.28 -- in a stud
local MAP_TIME = 3 -- seconds a new waypoint is ringed on the map
local PULSE = 1.3 -- seconds a new waypoint takes to spread, once
local EDGE = 0.07 -- how far in from the sides the arrows are
local BIG = 30 -- pixels, on a screen 1080 high: a waypoint's diamond

-- The keys for each thing to do (the TutorialCue attribute), as ControlHints writes them.
local CUES: { [string]: { { string } } } = {
	Ping = { { "@Ping", "PING" } },
	Shoot = { { "RMB", "AIM" }, { "LMB", "SHOOT" } },
	Reload = { { "@Reload", "RELOAD" } },
	Zap = { { "Q", "ZAP" }, { "LMB", "THROW" } },
	Grenade = { { "4", "GRENADE" }, { "LMB", "THROW" } },
}

-- `theirs`: the defenders' agents, with a minus after the dead
export type State = { step: number?, steps: number?, left: number?, say: string?, go: Vector3?, cue: string?, theirs: string?, foes: { Model } }

local TutorialHud = {}

---------------------------------------------------------------------
-- The marks
---------------------------------------------------------------------
type Mark = { frame: Frame, halo: Frame, arrow: Frame, far: TextLabel, ring: Frame }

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
	-- round a head: where to aim
	local ring: Frame = New "Frame" {
		Name = "Ring",
		AnchorPoint = middle,
		BackgroundTransparency = 1,
		Visible = false,
		New "UICorner" { CornerRadius = UDim.new(0.5, 0) },
		New "UIStroke" { Color = Parts.White, Thickness = 2, Transparency = 0.15 },
	}
	ring.Parent = parent
	return { frame = frame, halo = halo, arrow = arrow, far = far, ring = ring }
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
local hints: any
local bar: any = nil -- the HUD's own, which nothing else uses in the tutorial's own server
local mark: Mark
local foeMarks: { Mark } = {}
local ground: { CylinderHandleAdornment } = {} -- the ring and the light over it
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
	hints = ControlHints.new(gui)
	mark = newMark(gui, Parts.White)
	for i = 1, 2 do
		ground[i] = New "CylinderHandleAdornment" {
			Name = "TutorialWaypoint",
			Adornee = workspace.Terrain,
			Color3 = Parts.White,
			Transparency = 0.5,
			Visible = false,
		}
		ground[i].Parent = workspace.Terrain
	end
	if FLAGS.MODE == "tutorial" then
		bar = Hud.parts().topBar
		bar.ourScore.TextColor3, bar.theirScore.TextColor3 = UI.Ours, UI.Theirs
		local cells = bar.frame:FindFirstChild("RightTeam"):FindFirstChildOfClass("UIGridLayout")
		cells.CellSize = UDim2.fromScale(0.15, 1) -- six of them, not five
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
		bar.status.Text, bar.timer.Text = "PLANTED", UI.clock(state.left)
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

function TutorialHud.update(state: State?)
	gui.Enabled = state ~= nil and not Hud.covered
	if not state then
		setGround(nil)
		return
	end
	local time = os.clock()
	notice.set(state.say)
	if bar then
		setBar(state)
	end

	-- the keys; with the zap in hand its own are shown there (AbilityAim)
	local ability = if state.cue == "Zap" then AbilityAim.state("Q") else nil
	hints.set(if state.cue and not (ability and ability.held) then CUES[state.cue] else nil)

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

	-- who is coming: a mark while they are behind something, an arrow while they are off the screen, and a ring round the
	-- head while learning to shoot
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
			foeMark = newMark(gui, UI.Theirs)
			foeMarks[i] = foeMark
		end
		local on = put(foeMark, head.Position, time, row, 1)
		local eye = camera.CFrame.Position
		sight.FilterDescendantsInstances = { player.Character :: any, foe :: any }
		local clear = on and workspace:Raycast(eye, head.Position - eye, sight) == nil
		foeMark.frame.Visible = not clear
		foeMark.ring.Visible = clear and state.cue == "Shoot"
		if on then
			local seen = camera:WorldToViewportPoint(head.Position)
			local across = math.max(2.2 * camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)) * seen.Z), 16)
			foeMark.ring.Position = foeMark.frame.Position
			foeMark.ring.Size = UDim2.fromOffset(across, across)
		else
			row += 1
		end
	end
end

function TutorialHud.start()
	build()
end

return TutorialHud
