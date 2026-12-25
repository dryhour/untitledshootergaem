-- Ghost's two abilities, as they look: the Eye, a small white ghost that floats off and hangs in the air; and Experience, a
-- glowing blue sheet with hollow eyes, rippling and trailing smoke, flying ahead of the body they left behind. And for them, how
-- the world looks from in there (`view`, called by AbilityController, which has the camera meanwhile).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx")) :: any
local Bodies = require(Shared:WaitForChild("Bodies"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Experience
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local ControlHints = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))

local TAG = "GhostWalk"
local PUFF = "rbxassetid://404342776" -- SmokeVFX's
local PALE, COLD = Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 214, 232)
local WISP = "rbxassetid://132939033964102" -- a curl of smoke
local BRIGHT, DEEP = Color3.fromRGB(150, 230, 250), Color3.fromRGB(24, 112, 168) -- a ghost's smoke, new and thinning
local LEAN = math.rad(-8)
local CHAINS, JOINTS = 8, 3 -- the sheet's bones: chains of them round it (0 in front, 4 behind), down to the hem
local LOOSE = { 0.05, 0.13, 0.24 } -- studs each joint ripples
local SWING = { 0.3, 0.65, 1 } -- how much of a turn each lags behind

local player = Players.LocalPlayer

type Joint = { bone: Bone, rest: Vector3, chain: number, depth: number }
type Ghost = { mark: BasePart, sheet: MeshPart, joints: { Joint }, at: CFrame, slow: CFrame, pace: number }

local GhostController = {}

local ghosts: { [Instance]: Ghost } = {}
local gui: ScreenGui
local hint: any = nil
local tone: ColorCorrectionEffect

local function wisps(parent: Instance, size: number, rate: number): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Texture = PUFF
	new.Color = ColorSequence.new(PALE, COLD)
	new.LightEmission, new.LightInfluence = 0.1, 0.6 -- (mist, not a light: it piles up where a ghost stands)
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(0.4, size), NumberSequenceKeypoint.new(1, size * 0.3) })
	new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.2, 0.7), NumberSequenceKeypoint.new(1, 1) })
	new.Lifetime = NumberRange.new(0.5, 0.9)
	new.Speed = NumberRange.new(0.2, 1)
	new.SpreadAngle = Vector2.new(180, 180)
	new.Rotation, new.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-50, 50)
	new.Rate = rate
	new.Parent = parent
	return new
end

local function home(): Instance
	local folder = workspace:FindFirstChild("Ghosts")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Ghosts"
		folder.Parent = workspace
	end
	return folder :: Instance
end

---------------------------------------------------------------------
-- Experience: the ghost
---------------------------------------------------------------------
-- Smoke off the sheet at `at`, left behind it in the air.
local function smoke(at: Instance, size: number, rate: number, life: number, see: number)
	local new = wisps(at, size, rate)
	new.Color = ColorSequence.new(BRIGHT, DEEP)
	new.LightEmission, new.LightInfluence = 0.3, 0.2
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size * 1.3) })
	new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, see), NumberSequenceKeypoint.new(1, 1) })
	new.Lifetime = NumberRange.new(life * 0.6, life)
	new.Speed = NumberRange.new(0.1, 0.6)
end

-- A ribbon of smoke drawn out behind it, between two places on its hem.
local function ribbon(sheet: MeshPart, from: Bone, to: Bone)
	local new = Instance.new("Trail")
	new.Attachment0, new.Attachment1 = from, to
	new.Texture, new.TextureMode = WISP, Enum.TextureMode.Stretch
	new.Color = ColorSequence.new(BRIGHT, DEEP)
	new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 1) })
	new.LightEmission, new.LightInfluence = 0.4, 0.2
	new.Lifetime = 0.45
	new.MinLength = 0.15
	new.FaceCamera = false
	new.Parent = sheet
end

local function sheetOf(): (MeshPart?, { Joint })
	local sheet = GadgetLooks.model("GhostSheet") :: any
	if not sheet or not sheet:IsA("MeshPart") then
		return nil, {}
	end
	local joints: { Joint } = {}
	local ends: { [number]: Bone } = {}
	local pivot = sheet:GetPivot()
	for chain = 0, CHAINS - 1 do
		for depth = 1, JOINTS do
			local bone = sheet:FindFirstChild(`c{chain}_{depth}`, true)
			if not bone or not bone:IsA("Bone") then
				return nil, {}
			end
			table.insert(joints, { bone = bone, rest = pivot:PointToObjectSpace(bone.WorldPosition), chain = chain, depth = depth })
			ends[chain] = bone
		end
	end
	smoke(sheet, 2.2, 8, 0.9, 0.82) -- (about 25 puffs at a time, all told)
	for _, chain in { 2, 4, 6 } do
		smoke(ends[chain], 1.6, 8, 1, 0.74)
	end
	ribbon(sheet, ends[2], ends[3])
	ribbon(sheet, ends[3], ends[4])
	ribbon(sheet, ends[5], ends[6])
	local glow = Instance.new("PointLight")
	glow.Color, glow.Brightness, glow.Range, glow.Shadows = BRIGHT, 0.6, 10, false
	glow.Parent = sheet
	return sheet, joints
end

-- The sheet ripples, more and more toward the hem; it swings out in a turn; and it was made streaming in the wind, so
-- when the ghost slows down, what is behind him sinks.
local function ripple(ghost: Ghost, time: number)
	local lag = ghost.at.Rotation:Inverse() * ghost.slow.Rotation
	local above = Vector3.zero
	for _, joint in ghost.joints do
		local depth, chain = joint.depth, joint.chain
		if depth == 1 then
			above = Vector3.zero
		end
		local phase = time * 4.2 - depth * 1.1 + chain * 2.4
		local loose = LOOSE[depth] * (0.7 + 0.6 * ghost.pace)
		local behind = (1 - math.cos(chain / CHAINS * 2 * math.pi)) / 2
		local offset = Vector3.new(math.sin(phase), math.sin(phase * 0.8 + 1) * 0.6, math.cos(phase * 0.9)) * loose
			+ (lag * joint.rest - joint.rest) * SWING[depth]
			+ Vector3.new(0, -0.3, -0.42) * (behind * depth * (1 - ghost.pace) * 0.8)
		joint.bone.Transform = CFrame.new(offset - above) -- (each hangs from the one before, all turned the same way)
		above = offset
	end
end

local function where(mark: BasePart): CFrame
	return CFrame.lookAlong(mark.Position, mark.CFrame.LookVector) * CFrame.Angles(LEAN, 0, 0)
end

local function add(mark: Instance)
	if not mark:IsA("BasePart") or ghosts[mark] or not mark:IsDescendantOf(workspace) then
		return
	end
	AbilityFx.sound(mark.Position, "FireWhoosh", 0.5, 1.7, 60)
	if mark:GetAttribute("DroneOwner") == player.UserId then
		return -- we look out of it
	end
	local sheet, joints = sheetOf()
	if not sheet then
		return
	end
	local at = where(mark)
	ghosts[mark] = { mark = mark, sheet = sheet, joints = joints, at = at, slow = at, pace = 0 }
	sheet:PivotTo(at)
	sheet.Parent = home()
end

local function drop(mark: Instance)
	local ghost = ghosts[mark]
	ghosts[mark] = nil
	if not ghost then
		return
	end
	-- it comes apart into smoke
	local sheet = ghost.sheet
	TweenService:Create(sheet, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	for _, item in sheet:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item:Emit(6)
			item.Enabled = false
		elseif item:IsA("Trail") or item:IsA("Light") then
			item.Enabled = false
		end
	end
	AbilityFx.sound(sheet.Position, "FireWhoosh", 0.4, 1.3, 60)
	task.delay(1.1, sheet.Destroy, sheet)
end

local function update(dt: number)
	local time = os.clock()
	for mark, ghost in ghosts do
		if ghost.sheet.Parent and mark.Parent and dt > 0 then
			local before = ghost.at.Position
			ghost.at = ghost.at:Lerp(where(ghost.mark), 1 - math.exp(-dt * 16))
			ghost.slow = ghost.slow:Lerp(ghost.at, 1 - math.exp(-dt * 5))
			local pace = math.clamp((ghost.at.Position - before).Magnitude / dt / Config.Speed, 0, 1)
			ghost.pace += (pace - ghost.pace) * (1 - math.exp(-dt * 4))
			ghost.sheet:PivotTo(ghost.at + Vector3.yAxis * math.sin(time * 2.6) * 0.15) -- (bobbing in the air)
			ripple(ghost, time)
		end
	end
end

---------------------------------------------------------------------
-- The Eye
---------------------------------------------------------------------
local function ghostEye(_id: string, from: Vector3, to: Vector3, seconds: number, stay: number)
	local orb = GadgetLooks.model("GhostOrb")
	if not orb then
		return
	end
	local way = to - from
	local facing = if way.Magnitude > 0.1 then CFrame.lookAlong(Vector3.zero, way.Unit) else CFrame.identity
	orb.Anchored = true
	orb.CFrame = facing + from
	local full = orb.Size
	local trail = wisps(orb, 0.9, 45)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Brightness, glow.Range = COLD, 0.8, 9
	glow.Parent = orb
	orb.Parent = home()
	AbilityFx.sound(from, "GrenadeThrow", 0.6, 1.5, 60)
	local began = os.clock()
	local running: RBXScriptConnection
	running = RunService.Heartbeat:Connect(function()
		local time = os.clock() - began
		if time >= seconds + stay or not orb.Parent then
			running:Disconnect()
			trail:Emit(14)
			trail.Enabled = false
			TweenService:Create(orb, TweenInfo.new(0.2), { Size = full * 0.1, Transparency = 1 }):Play()
			glow:Destroy()
			task.delay(1, orb.Destroy, orb)
			return
		end
		local at = from:Lerp(to, math.clamp(time / math.max(seconds, 0.01), 0, 1))
		-- bobbing, and once it is there it looks round
		local turn = math.max(time - seconds, 0) / stay
		orb.CFrame = CFrame.new(at + Vector3.yAxis * math.sin(time * 7) * 0.12) * facing * CFrame.Angles(0, math.sin(turn * math.pi * 2) * 0.9, math.sin(time * 5) * 0.08)
	end)
end

---------------------------------------------------------------------
-- From inside
---------------------------------------------------------------------
-- We look out of our ghost, for `left` seconds more; nil: we are back in our body.
function GhostController.view(_self, left: number?)
	if gui.Enabled ~= (left ~= nil) then
		gui.Enabled = left ~= nil
		tone.Parent = if left then workspace.CurrentCamera else nil
	end
	if left then
		hint.set({ { "MOUSE", "TURN" }, { "LOOK UP", "RISE" }, { "LMB", "BACK TO BODY" } }, string.format("EXPERIENCE  %.1f", left))
	end
end

-- Pale mist round the edges of the screen.
local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "GhostView"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Enabled = false
	for index, look in { { 0, UDim2.fromScale(0, 0), UDim2.fromScale(0.28, 1) }, { 180, UDim2.fromScale(0.72, 0), UDim2.fromScale(0.28, 1) }, { 90, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3) }, { 270, UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3) } } :: { any } do
		local edge = Instance.new("Frame")
		edge.Name = "Edge" .. index
		edge.Position, edge.Size = look[2], look[3]
		edge.BackgroundColor3 = Color3.new(1, 1, 1)
		edge.BorderSizePixel = 0
		local fade = Instance.new("UIGradient")
		fade.Rotation = look[1]
		fade.Color = ColorSequence.new(PALE, COLD)
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.4, 0.87), NumberSequenceKeypoint.new(1, 1) })
		fade.Parent = edge
		edge.Parent = gui
	end
	hint = ControlHints.new(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	tone = Instance.new("ColorCorrectionEffect")
	tone.Name = "GhostTone"
	tone.Saturation, tone.Brightness, tone.TintColor = -0.65, 0.04, Color3.fromRGB(232, 240, 250)
end

function GhostController.init(_self)
	AbilityFx.ghostEye = ghostEye
	build()
end

function GhostController.start(_self)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(drop)
	for _, mark in CollectionService:GetTagged(TAG) do
		add(mark)
	end
	RunService:BindToRenderStep("GhostController", Enum.RenderPriority.Camera.Value + 3, update)
end

return GhostController
