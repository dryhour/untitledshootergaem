-- Your avatar on the right of the home page, turned toward the buttons, its head following the mouse.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Springs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Springs"))

local BODY_YAW = math.rad(-30) -- from facing us; negative is toward the left of the screen
local MAX_YAW, MAX_PITCH = math.rad(50), math.rad(25) -- of the head, from the body
local REACH = 500 -- pixels: a mouse this far from the head turns it 45 degrees
local SPEED, DAMPING = 10, 0.9
local FOV = 25

local MenuCharacter = {}

-- Puts the rig together by its matching attachments, out from the root. Its joints only move parts that are in
-- the world, so as it arrives the limbs are still wherever they were made.
local function assemble(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local limbs, placed = { root }, { [root] = true }
	for _, limb in limbs do -- grows as it goes
		for _, own in limb:GetChildren() do
			if not own:IsA("Attachment") then
				continue
			end
			for _, other in model:GetChildren() do
				local match = other:IsA("BasePart") and not placed[other] and other:FindFirstChild(own.Name)
				if match and match:IsA("Attachment") and string.find(own.Name, "RigAttachment") then
					local part = other :: BasePart
					part.CFrame = limb.CFrame * own.CFrame * match.CFrame:Inverse()
					placed[part] = true
					table.insert(limbs, part)
				end
			end
		end
	end
	for _, object in model:GetChildren() do
		local handle = object:IsA("Accessory") and object:FindFirstChild("Handle")
		local worn = handle and handle:IsA("BasePart") and handle:FindFirstChildOfClass("Attachment")
		if not worn then
			continue
		end
		for _, limb in limbs do
			local on = limb:FindFirstChild(worn.Name)
			if on and on:IsA("Attachment") then
				(handle :: BasePart).CFrame = limb.CFrame * on.CFrame * worn.CFrame:Inverse()
				break
			end
		end
	end
end

-- The head, its face, and whatever is worn on it.
local function headParts(model: Model, head: BasePart): { BasePart }
	local parts = { head }
	for _, object in model:GetChildren() do
		local handle = object:IsA("Accessory") and object:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			-- worn on the head if it hangs off one of the head's attachment points
			local attachment = handle:FindFirstChildOfClass("Attachment")
			if attachment and head:FindFirstChild(attachment.Name) then
				table.insert(parts, handle)
			end
		end
	end
	return parts
end

function MenuCharacter.start(_self)
	local player = Players.LocalPlayer
	local page = player:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main"):WaitForChild("Body"):WaitForChild("HomePage")
	local source = ReplicatedStorage:WaitForChild("MenuCharacters", 30)
	source = source and source:WaitForChild(tostring(player.UserId), 30)
	if not source then
		return -- the menu's services aren't in this place, or the avatar couldn't be loaded
	end

	local frame = Instance.new("ViewportFrame")
	frame.Name = "Character"
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = UDim2.fromScale(0.97, 1)
	frame.Size = UDim2.fromScale(0.4, 0.86)
	frame.BackgroundTransparency = 1
	frame.ImageColor3 = Color3.fromRGB(255, 240, 222) -- takes the edge off the blue the sky reflects
	-- matched by eye to the world, as the viewmodel is: a soft sky fill plus a warm sun
	frame.Ambient = Color3.fromRGB(125, 112, 100)
	frame.LightColor = Color3.fromRGB(230, 205, 170)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky:Clone().Parent = frame -- so it reflects the same sky
	end
	local world = Instance.new("WorldModel")
	world.Parent = frame

	local model = source:Clone() :: Model
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true -- posed by hand
		end
	end
	assemble(model)
	local body = CFrame.Angles(0, BODY_YAW, 0)
	model:PivotTo(body)
	model.Parent = world

	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local box, size = model:GetBoundingBox()
	local distance = size.Y * 0.56 / math.tan(math.rad(FOV / 2))
	camera.CFrame = CFrame.lookAt(box.Position - Vector3.zAxis * distance, box.Position)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = page

	-- the sun comes from the same side of the screen as it does for the world behind
	local function light()
		local sun = workspace.CurrentCamera.CFrame:VectorToObjectSpace(Lighting:GetSunDirection())
		frame.LightDirection = -camera.CFrame:VectorToWorldSpace(sun)
	end
	light()

	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local attachment = head:FindFirstChild("NeckRigAttachment")
	local neck = if attachment and attachment:IsA("Attachment") then head.CFrame:PointToWorldSpace(attachment.Position) else head.Position - Vector3.yAxis * head.Size.Y / 2
	local rest = CFrame.new(neck) * body
	local offsets: { [BasePart]: CFrame } = {}
	for _, part in headParts(model, head) do
		offsets[part] = rest:ToObjectSpace(part.CFrame)
	end

	local mouse = player:GetMouse()
	local look = Springs.new(Vector2.zero, SPEED, DAMPING) -- yaw and pitch, from the body
	RunService.PreRender:Connect(function(dt: number)
		if not page.Visible then
			return
		end
		if UserInputService.MouseEnabled then
			-- where the head is on the screen, near enough
			local at = frame.AbsolutePosition + frame.AbsoluteSize * Vector2.new(0.5, 0.18)
			local yaw = math.atan((mouse.X - at.X) / REACH) - BODY_YAW -- positive turns it to the right of the screen
			local pitch = -math.atan((mouse.Y - at.Y) / REACH)
			look.target = Vector2.new(math.clamp(yaw, -MAX_YAW, MAX_YAW), math.clamp(pitch, -MAX_PITCH, MAX_PITCH))
		end
		light() -- the world's camera sways
		local turn = look:step(dt)
		local now = rest * CFrame.Angles(0, turn.X, 0) * CFrame.Angles(turn.Y, 0, 0)
		for part, offset in offsets do
			part.CFrame = now * offset
		end
	end)
end

return MenuCharacter
