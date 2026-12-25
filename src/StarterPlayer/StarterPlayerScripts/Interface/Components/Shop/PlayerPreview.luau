-- Your own player beside the shop: breathing, holding a gun the way others see you hold it, and looking at the mouse.
--   preview.show(gunOf) puts it there; `gunOf()` is asked now and then for the Tool it should hold.
--   preview.hide() takes it away. Nothing runs while it is hidden.
--
-- Animations and joints only work in the world, so a body nobody can see (far up in the sky, on this client only) is
-- animated by Roblox and posed by Shared/CharacterPose like everyone else's, and what is drawn here is a still copy of
-- it whose parts are put where that one's are every frame.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local BodyGrips = require(Shared:WaitForChild("BodyGrips"))
local HandPose = require(Shared:WaitForChild("HandPose"))
local Held = require(Shared:WaitForChild("Held"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local New = require(script.Parent.Parent.New)

local HOME = CFrame.new(0, 6000, 0) -- where the unseen body stands
local IDLE = "rbxassetid://507766388" -- as AnimationController's
local BODY_YAW = math.rad(-28) -- from facing us; negative is toward the left of the screen
local BODY_FOLLOW = 0.25 -- how much of the head's turn the body takes part in
local MAX_YAW, MAX_PITCH = math.rad(55), math.rad(25) -- of the head, from the body
local REACH = 500 -- pixels: a mouse this far from the head turns it 45 degrees
local SPEED, DAMPING = 10, 0.9
local FOV = 25
local ROOM = 1.2 -- the height of the picture, next to the body's
local HEAD_AT = 0.2 -- how far down the picture the head is
local GUN_EVERY = 0.2 -- seconds between looks at which gun it should hold
local KEPT = { "Humanoid", "Accessory", "Clothing", "BodyColors", "CharacterMesh", "ShirtGraphic" } -- besides the limbs

local player = Players.LocalPlayer

local PlayerPreview = {}

type Pair = { real: BasePart, drawn: BasePart }

-- A copy of `character` with only what it looks like and the joints that move it.
local function copyBody(character: Model): Model
	local before = character.Archivable
	character.Archivable = true
	local body = character:Clone()
	character.Archivable = before
	for _, child in body:GetChildren() do
		local keep = child:IsA("BasePart") and child.Name ~= "Collider"
		for _, class in KEPT do
			keep = keep or child:IsA(class)
		end
		if not keep then
			child:Destroy()
		end
	end
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = item.Name == "HumanoidRootPart" -- the rest hang off its joints
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
			item.LocalTransparencyModifier = 0
		elseif item:IsA("Sound") or item:IsA("LuaSourceContainer") or item:IsA("Animator") or item:IsA("ParticleEmitter") then
			item:Destroy()
		end
	end
	for name in body:GetAttributes() do
		body:SetAttribute(name, nil) -- crouched, aiming, blinded...
	end
	for _, tag in body:GetTags() do
		body:RemoveTag(tag)
	end
	body.Name = "ShopPreview"
	return body
end

-- A copy of a model that stays where its parts are put, and which part of it is which of the other's.
local function still(of: Instance): (Instance, { Pair })
	local drawn = of:Clone()
	local pairs_: { Pair } = {}
	local from, to = of:GetDescendants(), drawn:GetDescendants()
	for index, item in to do
		local real = from[index]
		if item:IsA("BasePart") and real:IsA("BasePart") then
			item.Anchored = true
			table.insert(pairs_, { real = real, drawn = item })
		end
	end
	for _, item in to do
		if item:IsA("JointInstance") or item:IsA("Constraint") or item:IsA("WeldConstraint") then
			item:Destroy()
		end
	end
	return drawn, pairs_
end

-- The parts that turn with the head: it, and whatever is worn on it.
local function headParts(body: Model): { [Instance]: boolean }
	local head = body:FindFirstChild("Head")
	local parts: { [Instance]: boolean } = {}
	if not head then
		return parts
	end
	parts[head] = true
	for _, item in head:GetDescendants() do
		if item:IsA("BasePart") then
			parts[item] = true -- the agent's looks (Shared/AgentLooks)
		end
	end
	for _, item in body:GetChildren() do
		local handle = item:IsA("Accessory") and item:FindFirstChild("Handle")
		local worn = handle and handle:FindFirstChildOfClass("Attachment")
		if handle and worn and head:FindFirstChild(worn.Name) then
			parts[handle] = true
		end
	end
	return parts
end

function PlayerPreview.new()
	local world = Instance.new("WorldModel")
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local frame: ViewportFrame = New "ViewportFrame" {
		Name = "PlayerPreview",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(0.99, 1),
		Size = UDim2.fromScale(0.4, 0.9),
		ZIndex = -2,
		Ambient = Color3.fromRGB(135, 138, 148),
		LightColor = Color3.fromRGB(255, 244, 225),
		LightDirection = Vector3.new(0.5, -0.8, 1),
		Visible = false,
		world,
		camera,
	}
	frame.CurrentCamera = camera
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky:Clone().Parent = frame -- so it reflects the same sky
	end

	local look = Springs.new(Vector2.zero, SPEED, DAMPING) -- yaw and pitch, from the body
	local body: Model? = nil -- the unseen one
	local bodyPairs: { Pair } = {}
	local skin: any = nil -- the new body (Shared/PlayerBody), drawn over the picture's limbs
	local heads: { [Instance]: boolean } = {}
	local tool: Tool? = nil -- the gun in its hands, a copy
	local toolPairs: { { drawn: BasePart, at: CFrame } } = {} -- `at` is from the hand
	local toolDrawn: Instance? = nil
	local toolOf: Instance?, toolParts = nil, 0 -- what that is a copy of, and how much there was of it
	local gunOf: (() -> Tool?)? = nil
	local nextGun = 0
	local stepping: RBXScriptConnection? = nil

	local function dropGun()
		if tool then
			tool:Destroy()
		end
		if toolDrawn then
			toolDrawn:Destroy()
		end
		tool, toolDrawn, toolOf, toolParts = nil, nil, nil, 0
		toolPairs = {}
		if skin then
			PlayerBody.hold(skin, nil)
		end
	end

	local function holdGun(source: Tool?)
		local parts = if source then #source:GetDescendants() else 0
		if source == toolOf and parts == toolParts then
			return -- the same one, with nothing new on it
		end
		dropGun()
		toolOf, toolParts = source, parts
		local main = source and source:FindFirstChild("gun") :: BasePart?
		local grip = main and main:FindFirstChild("RightGrip") :: Attachment?
		local hand = body and body:FindFirstChild("RightHand")
		local palm = hand and hand:FindFirstChild("RightGripAttachment") :: Attachment?
		if not source or not main or not grip or not palm then
			toolOf = nil -- not all here yet: looked at again
			return
		end
		-- CharacterPose only needs to see it in the character, by the name of what a body holds (Shared/Held). Nothing of
		-- it may hang off the hand
		local copy = source:Clone()
		copy.Name = Held.LOOK
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
				item.LocalTransparencyModifier = 0
				if item.Name == "Handle" then
					item.Name = "Grip"
				end
			elseif item:IsA("JointInstance") or item:IsA("WeldConstraint") or item:IsA("Sound") or item:IsA("LuaSourceContainer") then
				item:Destroy()
			end
		end
		for _, tag in copy:GetTags() do
			copy:RemoveTag(tag)
		end
		copy:SetAttribute("Reloading", nil)
		copy:SetAttribute("DrawnAt", workspace:GetServerTimeNow()) -- it pulls the slide back, as when a gun is taken out
		-- what is drawn is a plain model of it, held by its grip
		local fitted = BodyGrips.of(source)
		local held = if fitted then grip.CFrame * HandPose.place(fitted.RightAt) else grip.CFrame
		local drawn = Instance.new("Model")
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				local part = item:Clone()
				for _, child in part:GetChildren() do
					if child:IsA("BasePart") then
						child:Destroy() -- has a copy of its own
					end
				end
				part.Parent = drawn
				table.insert(toolPairs, { drawn = part, at = CFrame.new(palm.Position) * held:Inverse() * main.CFrame:ToObjectSpace(item.CFrame) })
			end
		end
		-- up there with the body, not in front of the camera
		local away = HOME * main.CFrame:Inverse()
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				item.CFrame = away * item.CFrame
			end
		end
		drawn.Name = "Gun"
		drawn.Parent = world
		copy.Parent = body
		tool, toolDrawn = copy, drawn
		if skin then
			PlayerBody.hold(skin, copy)
		end
	end

	local function step(dt: number)
		local now = body
		local head = now and now:FindFirstChild("Head") :: BasePart?
		if not now or not head then
			return
		end
		if gunOf and os.clock() >= nextGun then
			nextGun = os.clock() + GUN_EVERY
			holdGun(gunOf())
		end
		if UserInputService.MouseEnabled then
			local mouse = UserInputService:GetMouseLocation()
			local at = frame.AbsolutePosition + frame.AbsoluteSize * Vector2.new(0.5, HEAD_AT)
			local yaw = math.atan((mouse.X - at.X) / REACH) - BODY_YAW -- positive turns it to the right of the screen
			local pitch = -math.atan((mouse.Y - at.Y) / REACH)
			look.target = Vector2.new(math.clamp(yaw, -MAX_YAW, MAX_YAW), math.clamp(pitch, -MAX_PITCH, MAX_PITCH))
		end
		local turn = look:step(dt)
		local facing = CFrame.Angles(0, BODY_YAW + turn.X * BODY_FOLLOW, 0)
		local toPicture = facing * HOME:Inverse()
		local joint = head:FindFirstChild("NeckRigAttachment")
		local neck = toPicture * (if joint and joint:IsA("Attachment") then head.CFrame * joint.Position else head.Position)
		local pivot = CFrame.new(neck) * facing
		-- (the upper body tilts with the pitch already: see show)
		local turned = pivot * CFrame.Angles(0, turn.X * (1 - BODY_FOLLOW), 0) * CFrame.Angles(turn.Y * (1 - BODY_FOLLOW), 0, 0) * pivot:Inverse()
		for _, pair in bodyPairs do
			local at = toPicture * pair.real.CFrame
			pair.drawn.CFrame = if heads[pair.real] then turned * at else at
		end
		if skin then
			PlayerBody.pose(skin)
		end
		local hand = now:FindFirstChild("RightHand") :: BasePart?
		if hand then
			local at = toPicture * hand.CFrame
			for _, pair in toolPairs do
				pair.drawn.CFrame = at * pair.at
			end
		end
	end

	local preview = { frame = frame }

	function preview.hide()
		frame.Visible = false
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		dropGun()
		if body then
			CharacterPose.remove(body)
			body:Destroy()
			body = nil
		end
		bodyPairs, heads, skin = {}, {}, nil
		world:ClearAllChildren()
	end

	function preview.show(wanted: () -> Tool?)
		preview.hide()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not root or not humanoid or humanoid.Health <= 0 then
			return
		end
		local made = copyBody(character)
		local own = made:FindFirstChildOfClass("Humanoid") :: Humanoid
		own.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		own.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		own.EvaluateStateMachine = false
		local drawn, pairs_ = still(made)
		body, bodyPairs, heads = made, pairs_, headParts(made)
		skin = PlayerBody.still(drawn, character)
		made:PivotTo(HOME)
		made.Parent = workspace -- in the world first: animations don't load outside it
		drawn.Parent = world

		local animator = Instance.new("Animator")
		animator.Parent = own
		local animation = Instance.new("Animation")
		animation.AnimationId = IDLE
		local loaded, track = pcall(animator.LoadAnimation, animator, animation)
		if loaded and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Idle
			track:Play(0)
		end
		CharacterPose.add(made, function()
			return look.value.Y * BODY_FOLLOW
		end)

		-- all of it, from the feet to over the head
		local feet = -own.HipHeight - (made:FindFirstChild("HumanoidRootPart") :: BasePart).Size.Y / 2
		local head = made:FindFirstChild("Head") :: BasePart?
		local top = if head then HOME:PointToObjectSpace(head.Position).Y + head.Size.Y / 2 else 2.5
		local middle = Vector3.new(0, (feet + top) / 2 + 0.1, 0)
		local distance = (top - feet) * ROOM / 2 / math.tan(math.rad(FOV / 2))
		camera.CFrame = CFrame.lookAt(middle - Vector3.zAxis * distance, middle)

		gunOf, nextGun = wanted, 0
		look:reset(Vector2.zero)
		stepping = RunService.PreRender:Connect(step)
		frame.Visible = true
	end

	return preview
end

return PlayerPreview
