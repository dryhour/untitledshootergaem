-- Ghost's two abilities, as they look: the Eye, a small white ghost that floats off and hangs in the air; and Experience, a
-- white, see-through copy of whoever used it running ahead of the body they left behind. And for them, how the world looks
-- from in there (`view`, called by AbilityController, which has the camera meanwhile).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityAim = require(Shared:WaitForChild("AbilityAim"))
local AbilityFx = require(Shared:WaitForChild("AbilityFx")) :: any
local Bodies = require(Shared:WaitForChild("Bodies"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Experience
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local ControlHints = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))

local TAG = "GhostWalk"
local PUFF = "rbxassetid://404342776" -- SmokeVFX's
local PALE, COLD = Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 214, 232)
local SEE = 0.45 -- how see-through a ghost is
local LEAN = math.rad(-12)

local player = Players.LocalPlayer

type Ghost = { mark: BasePart, body: Model, up: number, at: CFrame }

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
-- Experience: the copy that runs
---------------------------------------------------------------------
-- Someone's body as it stands now, all in white, only there to be seen.
local function pale(character: Model): Model?
	local was = character.Archivable
	character.Archivable = true
	local body = character:Clone()
	character.Archivable = was
	body.Name = "Ghost"
	for name in body:GetAttributes() do
		body:SetAttribute(name, nil)
	end
	for _, tag in body:GetTags() do
		body:RemoveTag(tag)
	end
	-- (its joints go below: a drawing of the new body holds its pose without them)
	local drawing = PlayerBody.still(body, character)
	if drawing then
		PlayerBody.pose(drawing)
	end
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			for _, tag in item:GetTags() do
				item:RemoveTag(tag)
			end
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = true, false, false, false, false
			item.LocalTransparencyModifier = 0
			if item.Transparency < 1 then
				item.Transparency, item.Color, item.Material = SEE, PALE, Enum.Material.SmoothPlastic
				if item:IsA("MeshPart") then
					item.TextureID = ""
				end
			end
		elseif
			item:IsA("SurfaceAppearance")
			or item:IsA("Decal")
			or item:IsA("Tool")
			or item:IsA("Humanoid")
			or item:IsA("Animator")
			or item:IsA("Highlight")
			or item:IsA("Sound")
			or item:IsA("ParticleEmitter")
			or item:IsA("Light")
			or item:IsA("BillboardGui")
			or item:IsA("LuaSourceContainer")
			or item:IsA("JointInstance")
			or item:IsA("Constraint")
			or item.Name == "HeldLook"
			or item.Name == "AbilityOrb"
		then
			item:Destroy()
		end
	end
	local rim = Instance.new("Highlight") -- (never through walls)
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.FillColor, rim.FillTransparency = PALE, 0.6
	rim.OutlineColor, rim.OutlineTransparency = COLD, 0.1
	rim.Parent = body
	return body
end

local function where(ghost: Ghost): CFrame
	local mark = ghost.mark
	return CFrame.lookAlong(mark.Position + Vector3.yAxis * (ghost.up - Config.Up), mark.CFrame.LookVector) * CFrame.Angles(LEAN, 0, 0)
end

local function add(mark: Instance)
	if not mark:IsA("BasePart") or ghosts[mark] or not mark:IsDescendantOf(workspace) then
		return
	end
	AbilityFx.sound(mark.Position, "FireWhoosh", 0.5, 1.7, 60)
	local id = mark:GetAttribute("DroneOwner")
	if id == player.UserId then
		return -- we look out of it
	end
	local character = if type(id) == "number" then Bodies.of(id) else nil
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local body = pale(character)
	local middle = body and body:FindFirstChild("HumanoidRootPart")
	if not body or not middle or not middle:IsA("BasePart") then
		return
	end
	body.PrimaryPart = middle
	local ghost: Ghost = { mark = mark, body = body, up = AbilityAim.rootHeight(root, character:FindFirstChildOfClass("Humanoid")), at = root.CFrame }
	wisps(middle, 2.2, 34)
	ghosts[mark] = ghost
	body.Parent = home()
end

local function drop(mark: Instance)
	local ghost = ghosts[mark]
	ghosts[mark] = nil
	if not ghost then
		return
	end
	-- it comes apart into mist
	local middle = ghost.body.PrimaryPart
	for _, item in ghost.body:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then
			TweenService:Create(item, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		elseif item:IsA("ParticleEmitter") then
			item:Emit(20)
			item.Enabled = false
		elseif item:IsA("Highlight") then
			item:Destroy()
		end
	end
	if middle then
		AbilityFx.sound(middle.Position, "FireWhoosh", 0.4, 1.3, 60)
	end
	task.delay(1.1, ghost.body.Destroy, ghost.body)
end

local function update(dt: number)
	for mark, ghost in ghosts do
		if ghost.body.Parent and mark.Parent then
			ghost.at = ghost.at:Lerp(where(ghost), 1 - math.exp(-dt * 16))
			ghost.body:PivotTo(ghost.at + Vector3.yAxis * math.sin(os.clock() * 4) * 0.15) -- (bobbing in the air)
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
