-- For testing, with the admin command "toggle aimbot": while we hold a gun, the view stays on the head of the
-- nearest enemy in sight. It does nothing here: toggleServer puts a copy on the client of whoever asked for it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Bots = require(Shared:WaitForChild("Bots"))

local STEP = "Aimbot"
local FIRST_PERSON = 4 -- studs from the root part the camera may be

local player = Players.LocalPlayer

-- Everybody we could shoot at: players, bots and the target dummies.
local function everyone(): { Model }
	local list = Bots.allCharacters()
	for _, dummy in CollectionService:GetTagged("Dummy") do
		if dummy:IsA("Model") and dummy:IsDescendantOf(workspace) then
			table.insert(list, dummy)
		end
	end
	return list
end

-- The head of the nearest living enemy with no wall in the way, or nil.
local function nearestHead(character: Model, from: Vector3): BasePart?
	local team = Bots.teamOf(character)
	local all = everyone()
	local targets = {}
	for _, other in all do
		local head = other:FindFirstChild("Head")
		local humanoid = other:FindFirstChildOfClass("Humanoid")
		local friend = team ~= nil and Bots.teamOf(other) == team
		if other ~= character and not friend and head and head:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			table.insert(targets, { head = head, distance = (head.Position - from).Magnitude })
		end
	end
	table.sort(targets, function(a, b)
		return a.distance < b.distance
	end)
	for _, target in targets do
		-- bullets go through people, so only walls count
		local direction = (target.head.Position - from).Unit
		if target.distance > 0.1 and not Ballistics.cast(from, direction, target.distance, all :: { Instance }) then
			return target.head
		end
	end
	return nil
end

-- After the camera has been placed for this frame (SensitivityController) and before the gun fires (GunController).
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
	if (script.Parent :: Instance):GetAttribute("Off") then
		RunService:UnbindFromRenderStep(STEP) -- turned off
		return
	end
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	-- only our own eyes, with the mouse in the game: not in the shop, spectating or flying a drone
	local at = camera.CFrame
	if
		camera.CameraType ~= Enum.CameraType.Custom
		or camera.CameraSubject ~= humanoid
		or UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter
		or (at.Position - root.Position).Magnitude > FIRST_PERSON
	then
		return
	end
	local tool = Held.get(Players.LocalPlayer)
	if not tool or not tool:HasTag("Gun") then
		return
	end
	local head = nearestHead(character, at.Position)
	if head then
		camera.CFrame = CFrame.lookAt(at.Position, head.Position)
	end
end)
