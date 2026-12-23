-- What crossing a Flame Wall or a Water Wall does to our screen: a flash and a blur as we go through (orange for
-- fire, blue for water and the other side's fire), and while our view is in the middle of it, nothing else to see. The server tags each
-- standing piece of wall's box "FlameWallFire" or "WaterWallFire" (AgentAbilities); we watch the camera against
-- those boxes.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EnemyFlames = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EnemyFlames"))

local MARGIN = 0.4 -- studs over and past the ends of a box that still count as in it
local MIDDLE = 0.5 -- studs either side of the middle of the wall that count as inside it: only there does it flash
local HOLD = 0.05 -- seconds the screen stays full after we come out
local FADE = 0.25 -- seconds the flash takes to fade after that
local BLUR = 18
local INSIDE = Color3.fromRGB(255, 195, 110)
local FLASH = Color3.fromRGB(255, 230, 170)
-- each wall's tag, and its colours: in the middle of it, and as the flash fades
local KINDS = {
	FlameWallFire = { inside = INSIDE, flash = FLASH },
	WaterWallFire = { inside = Color3.fromRGB(90, 190, 255), flash = Color3.fromRGB(190, 235, 255) },
}

local ENEMY_FIRE = { inside = Color3.fromRGB(70, 150, 255), flash = Color3.fromRGB(170, 215, 255) }

local FlameWallController = {}

local screen: Frame
local glow: UIGradient
local blur: BlurEffect?
local sides: { [BasePart]: number } = {} -- which side of each piece the camera was on last frame
local lastFire = -math.huge -- when the camera was last inside or crossed a piece
local colors = KINDS.FlameWallFire -- of the wall it was

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlameWallHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10 -- over the gun and the HUD: we can't see through it
	screen = Instance.new("Frame")
	screen.Name = "Fire"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BorderSizePixel = 0
	screen.BackgroundColor3 = INSIDE
	screen.BackgroundTransparency = 1
	screen.Visible = false
	screen.Parent = gui
	glow = Instance.new("UIGradient")
	glow.Rotation = 90
	glow.Parent = screen
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function getBlur(): BlurEffect
	local camera = workspace.CurrentCamera
	if not blur or blur.Parent ~= camera then
		blur = Instance.new("BlurEffect")
		blur.Name = "FlameWallBlur"
		blur.Size = 0
		blur.Parent = camera -- on the camera, only we see it
	end
	return blur :: BlurEffect
end

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	local seen = {}
	for tag, kind in KINDS do
		for _, piece in CollectionService:GetTagged(tag) do
			if not piece:IsA("BasePart") or not piece:IsDescendantOf(workspace) then
				continue
			end
			seen[piece] = true
			local at = piece.CFrame:PointToObjectSpace(eye)
			local half = piece.Size / 2 + Vector3.one * MARGIN
			local within = math.abs(at.Y) <= half.Y and math.abs(at.Z) <= half.Z
			-- in its middle, or crossed its middle since last frame (too fast to have been seen there)
			local side = if at.X >= 0 then 1 else -1
			local was = sides[piece]
			if within and (math.abs(at.X) <= MIDDLE or (was and was ~= side)) then
				lastFire = now
				colors = if tag == "FlameWallFire" and EnemyFlames.isEnemy(piece:GetAttribute("Owner")) then ENEMY_FIRE else kind
			end
			sides[piece] = if within then side else nil
		end
	end
	for piece in sides do
		if not seen[piece] then
			sides[piece] = nil
		end
	end

	local since = now - lastFire
	local strength = if since <= HOLD then 1 else math.max(0, 1 - (since - HOLD) / FADE)
	screen.Visible = strength > 0
	if strength > 0 then
		-- solid while inside, then a flash that fades from the edges in
		local solid = since <= HOLD
		screen.BackgroundColor3 = if solid then colors.inside else colors.flash:Lerp(colors.inside, strength)
		screen.BackgroundTransparency = if solid then 0 else 1 - strength * 0.85
		local edge = 1 - strength
		glow.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, if solid then 0 else math.min(1, edge * 1.4)),
			NumberSequenceKeypoint.new(1, 0),
		})
	end
	local effect = getBlur()
	effect.Size = BLUR * strength
	effect.Enabled = strength > 0
end

function FlameWallController.init(_self)
	build()
end

function FlameWallController.start(_self)
	RunService:BindToRenderStep("FlameWallScreen", Enum.RenderPriority.Camera.Value + 2, update)
end

return FlameWallController
