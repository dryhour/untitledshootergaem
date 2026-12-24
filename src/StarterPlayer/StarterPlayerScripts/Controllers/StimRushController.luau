-- The Stim Pistol on our own screen. A dart in us (from ourselves or a teammate: Shared/StimBoost) is a rush of adrenaline:
-- a blue flash round the edges with a blur and a jump of the view outwards, and then, for as long as we are faster, sharper
-- and stronger colours, a slightly wider view and blue edges that beat like a heart. A dart we put in somebody else is the
-- blue flash alone (AbilityLooksController calls flash). The middle of the screen is left clear to aim.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StimBoost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StimBoost"))
local CameraController = require(script.Parent.CameraController)

local BLUE = Color3.fromRGB(40, 140, 255)
local TINT = Color3.fromRGB(196, 224, 255) -- the whole view, at the height of the flash
local COOL = Color3.fromRGB(236, 245, 255) -- and while it lasts
local REACH = 0.42 -- how far in the blue comes, as a share of the screen's height (0.6 of it from the sides)
local FLASH = 0.7 -- seconds the flash takes to fade
local OTHERS = 0.6 -- how strong it is for a dart in somebody else
local BLUR = 9 -- at the height of a rush, gone in BLUR_TIME seconds
local BLUR_TIME = 0.35
local PUNCH, WIDER = 7, 2.5 -- degrees wider: as it hits (gone in PUNCH_TIME seconds), and while it lasts
local PUNCH_TIME = 0.55
local CONTRAST, SATURATION = 0.14, 0.22
local EDGE, BEAT = 0.3, 0.3 -- how solid the blue edges are between heartbeats, and how much more on one
local RATE = 2.1 -- heartbeats a second
local FADE = 0.8 -- seconds before the end that it all begins to go
local ORDER = 3 -- over the world, under the HUD, as Interface/Game/Vignette's flash

local StimRushController = {}

local bands: { Frame } = {}
local tint: ColorCorrectionEffect
local blur: BlurEffect
local flashedAt, flashSize = -math.huge, 0
local rushedAt = -math.huge
local ends = 0 -- when the dart in us wears off (server time), to tell when there is a new one
local widened = 0 -- what the view is widened by now
local drawn = false

-- 1 on the first of a heartbeat's two thumps, a little less on the second, 0 between beats.
local function heartbeat(time: number): number
	local at = time * RATE % 1
	return math.exp(-((at - 0.12) / 0.07) ^ 2) + 0.6 * math.exp(-((at - 0.4) / 0.08) ^ 2)
end

-- Everything it does to the screen: `flash` seconds since the last one and how strong it was, `rush` seconds since a dart
-- went in us, and `left` seconds until it wears off. `calm`: no movement (the player's own Roblox setting).
function StimRushController.look(flash: number, size: number, rush: number, left: number, calm: boolean)
	local lit = math.clamp(1 - flash / FLASH, 0, 1) ^ 2 * size
	local on = math.clamp(left / FADE, 0, 1) * math.clamp(rush / 0.15, 0, 1)
	local hit = if left > 0 then math.clamp(1 - rush / PUNCH_TIME, 0, 1) ^ 2 else 0
	local beat = if calm then 0 else heartbeat(rush)
	return {
		edge = math.min(math.max(lit, on * (EDGE + BEAT * beat)), 1),
		tint = Color3.new(1, 1, 1):Lerp(COOL, on):Lerp(TINT, lit),
		brightness = 0.07 * lit,
		contrast = CONTRAST * on,
		saturation = SATURATION * on,
		blur = if left > 0 and not calm then BLUR * math.clamp(1 - rush / BLUR_TIME, 0, 1) else 0,
		wider = if calm then 0 else WIDER * on + PUNCH * hit,
	}
end

-- Blue round the edges of our screen for a moment.
function StimRushController.flash(_self, size: number?)
	local now, strong = os.clock(), size or OTHERS
	if now - flashedAt < FLASH and strong < flashSize then
		return -- a stronger one is still going
	end
	flashedAt, flashSize = now, strong
end

local function widen(degrees: number)
	if math.abs(degrees - widened) > 0.01 or (degrees == 0 and widened ~= 0) then
		widened = degrees
		CameraController:setSurge(degrees, "Stim")
	end
end

local function update()
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local left = if humanoid and humanoid.Health > 0 then StimBoost.left(root) else 0
	local now = os.clock()
	if left > 0 then
		local wears = workspace:GetServerTimeNow() + left
		if wears > ends + 0.2 then -- another dart
			rushedAt = now
			StimRushController:flash(1)
		end
		ends = wears
	end
	-- only out of our own eyes: not a death camera, a drone or a map (whose field of view is their own)
	local camera = workspace.CurrentCamera
	local ours = camera ~= nil and camera.CameraType == Enum.CameraType.Custom and humanoid ~= nil and camera.CameraSubject == humanoid
	local over = left <= 0 and now - flashedAt >= FLASH
	if over or not ours then
		if ours then
			widen(0)
		end
		if drawn then
			drawn = false
			tint.Enabled, blur.Enabled = false, false
			for _, band in bands do
				band.Visible = false
			end
		end
		return
	end
	local look = StimRushController.look(now - flashedAt, flashSize, now - rushedAt, left, GuiService.ReducedMotionEnabled)
	drawn = true
	for _, band in bands do
		band.Visible = true
		band.BackgroundTransparency = 1 - look.edge
	end
	tint.Enabled = true
	tint.TintColor, tint.Brightness, tint.Contrast, tint.Saturation = look.tint, look.brightness, look.contrast, look.saturation
	blur.Enabled, blur.Size = look.blur > 0, look.blur
	widen(look.wider)
end

-- One blue band along an edge, fading in from it.
local function band(gui: ScreenGui, name: string, anchor: Vector2, size: UDim2, rotation: number)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.Position = UDim2.fromScale(anchor.X, anchor.Y)
	frame.Size = size
	frame.BackgroundColor3 = BLUE
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Visible = false
	local fade = Instance.new("UIGradient")
	fade.Rotation = rotation
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(0.65, 0.88),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = frame
	frame.Parent = gui
	table.insert(bands, frame)
end

function StimRushController.build(parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "StimRush"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edges
	gui.DisplayOrder = ORDER
	band(gui, "Left", Vector2.new(0, 0), UDim2.fromScale(REACH * 0.6, 1), 0)
	band(gui, "Right", Vector2.new(1, 0), UDim2.fromScale(REACH * 0.6, 1), 180)
	band(gui, "Top", Vector2.new(0, 0), UDim2.fromScale(1, REACH), 90)
	band(gui, "Bottom", Vector2.new(0, 1), UDim2.fromScale(1, REACH), 270)
	gui.Parent = parent
	return gui
end

function StimRushController.start(_self)
	StimRushController.build(Players.LocalPlayer:WaitForChild("PlayerGui"))
	tint = Instance.new("ColorCorrectionEffect")
	tint.Name, tint.Enabled, tint.Parent = "StimTint", false, Lighting
	blur = Instance.new("BlurEffect")
	blur.Name, blur.Enabled, blur.Size, blur.Parent = "StimBlur", false, 0, Lighting
	RunService:BindToRenderStep("StimRush", Enum.RenderPriority.Camera.Value + 2, update)
end

return StimRushController
