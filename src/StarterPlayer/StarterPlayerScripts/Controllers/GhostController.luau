-- Ghost's two abilities, as they look: the Eye, a small white ghost that floats off and hangs in the air; and Experience, a
-- phantom of whoever used it, white and see-through, with mist for legs, flying ahead of the body they left behind. And for them, how the world looks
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
local HOLLOW = Color3.fromRGB(20, 26, 34) -- its eyes and mouth
local SEE = 0.45 -- how see-through a ghost is
local LEAN = math.rad(-20)
local TAIL = 9 -- puffs of mist down its tail, after the first

local player = Players.LocalPlayer

type Ghost = { mark: BasePart, body: Model, up: number, at: CFrame, tail: { Attachment } }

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
-- Experience: the phantom
---------------------------------------------------------------------
-- Mist `at` a place on it, `see` see-through at its thickest: `stays` with it, or is left behind it in the air.
local function mist(at: Attachment, size: number, rate: number, life: number, see: number, stays: boolean)
	local new = wisps(at, size, rate)
	new.LightEmission, new.LightInfluence = 0.15, 0.4
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.8), NumberSequenceKeypoint.new(0.4, size), NumberSequenceKeypoint.new(1, size * 0.7) })
	new.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, see),
		NumberSequenceKeypoint.new(0.6, see + (1 - see) * 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	new.Lifetime = NumberRange.new(life * 0.7, life)
	new.Speed = NumberRange.new(0.05, 0.3)
	new.LockedToPart = stays
end

local function spot(part: Instance, at: Vector3): Attachment
	local new = Instance.new("Attachment")
	new.Position = at
	new.Parent = part
	return new
end

-- Turns the arm on `side` about its shoulder, and bends its elbow by `bend`.
local function swing(body: Model, side: string, turn: CFrame, bend: number)
	local upper, lower, hand = body:FindFirstChild(side .. "UpperArm"), body:FindFirstChild(side .. "LowerArm"), body:FindFirstChild(side .. "Hand")
	if not (upper and lower and hand and upper:IsA("BasePart") and lower:IsA("BasePart") and hand:IsA("BasePart")) then
		return
	end
	local shoulder = upper.CFrame * CFrame.new(0, upper.Size.Y * 0.4, 0)
	local moved = shoulder * turn * shoulder:Inverse()
	upper.CFrame = moved * upper.CFrame
	local elbow = moved * lower.CFrame * CFrame.new(0, lower.Size.Y * 0.45, 0)
	moved = elbow * CFrame.Angles(bend, 0, 0) * elbow:Inverse() * moved
	lower.CFrame, hand.CFrame = moved * lower.CFrame, moved * hand.CFrame
end

-- Where its tail is thickest (0) to where it ends (TAIL), from its middle; it sways, more and more toward the end.
local function tailAt(index: number, time: number): Vector3
	local sway = index / TAIL
	return Vector3.new(math.sin(time * 5 - index * 0.6) * 0.28 * sway, -0.35 - index * 0.36, 0.022 * index * index - 0.1 + math.sin(time * 3.3 - index * 0.5) * 0.12 * sway)
end

-- Makes a phantom of a white body: no legs but a tail of mist, arms out, hollow eyes and a gaping mouth, and mist left in
-- the air behind it. Returns the places its tail comes from.
local function phantom(body: Model, root: BasePart, pose: () -> ()): { Attachment }
	swing(body, "Left", CFrame.Angles(math.rad(12), 0, math.rad(-20)), math.rad(30))
	swing(body, "Right", CFrame.Angles(math.rad(-4), 0, math.rad(20)), math.rad(30))
	pose()
	for _, item in body:GetChildren() do
		if not item:IsA("BasePart") then
			continue
		end
		local name = item.Name
		if name:find("Leg$") or name:find("Foot$") or name == "LowerTorso" or name == "PlayerBase_Trousers" or name == "PlayerBase_Boots" then
			item:Destroy() -- (with whatever is worn on it)
		elseif name:find("^PlayerBase_Eye") then
			item.Size *= 1.5
			item.Color, item.Transparency = HOLLOW, 0
		elseif name == "PlayerBase_Mouth" then
			local gape = Instance.new("Part")
			gape.Name = "Gape"
			gape.Anchored, gape.CanCollide, gape.CanQuery, gape.CanTouch, gape.CastShadow = true, false, false, false, false
			gape.Color, gape.Material = HOLLOW, Enum.Material.SmoothPlastic
			gape.Size = Vector3.new(0.17, 0.3, 0.12)
			local ball = Instance.new("SpecialMesh")
			ball.MeshType = Enum.MeshType.Sphere
			ball.Parent = gape
			gape.CFrame = item.CFrame * CFrame.new(0, -0.05, 0.025 - item.Size.Z / 2)
			gape.Parent = body
			item:Destroy()
		end
	end
	local tail = {}
	for index = 0, TAIL do
		local part = index / TAIL
		local at = spot(root, tailAt(index, 0))
		mist(at, 1.15 * (1 - part) ^ 0.85 + 0.16, 14, 0.8, 0.4 + 0.25 * part, true)
		table.insert(tail, at)
	end
	for _, side in { "LeftHand", "RightHand" } do
		local hand = body:FindFirstChild(side)
		if hand then
			mist(spot(hand, Vector3.zero), 0.7, 10, 0.5, 0.7, true)
		end
	end
	mist(spot(root, Vector3.zero), 1.1, 45, 0.9, 0.72, false)
	mist(spot(root, Vector3.new(0, 1.6, 0.3)), 0.7, 26, 0.6, 0.78, false)
	return tail
end

-- The phantom of someone, as they stand now, only there to be seen; and its tail (phantom).
local function pale(character: Model): (Model?, { Attachment })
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
	local root = body:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil, {}
	end
	return body, phantom(body, root, function()
		if drawing then
			PlayerBody.pose(drawing)
		end
	end)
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
	local body, tail = pale(character)
	local middle = body and body:FindFirstChild("HumanoidRootPart")
	if not body or not middle or not middle:IsA("BasePart") then
		return
	end
	body.PrimaryPart = middle
	local ghost: Ghost = { mark = mark, body = body, up = AbilityAim.rootHeight(root, character:FindFirstChildOfClass("Humanoid")), at = root.CFrame, tail = tail }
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
			item:Emit(5)
			item.Enabled = false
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
			for index, at in ghost.tail do
				at.Position = tailAt(index - 1, os.clock())
			end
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
