-- The new bodies' eyes (Shared/PlayerBody) look at whoever is close: the nearest player or bot in front of them that they
-- could see, or straight ahead with nobody there. Only looks, and only here: each eye is a bone of its own in the head,
-- turned on every body drawn on this client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))

local REACH = 15 -- studs: how close someone has to be
local FIELD = 75 -- degrees to either side of the face that they notice someone in
local SIDEWAYS, UPWARD = 30, 18 -- degrees the eyes turn at most (further, and the pupil goes under the lids)
local SPEED = 16 -- how quickly they get there
local EVERY = 0.15 -- seconds between choosing who to look at
local SEEN = 70 -- studs from the camera: eyes further off are too small to see, and left alone
local EYES = Vector3.new(0, 0.16, -0.4) -- where the eyes are in the head

type Eye = { bone: Bone, rest: CFrame, turned: CFrame, at: Vector3, yaw: number, pitch: number } -- `turned`: at rest, from the head
type Pair = { head: BasePart, eyes: { Eye }, target: BasePart?, chooseAt: number }

local EyesController = {}

local pairs_: { [Model]: Pair } = {}

local function find(body: Model): Pair?
	local pair = pairs_[body]
	if pair and pair.eyes[1].bone:IsDescendantOf(body) then
		return pair
	end
	pairs_[body] = nil
	if not body:GetAttribute(PlayerBody.Attribute) then
		return nil
	end
	local head = body:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local eyes = {}
	for _, name in { "eye_l", "eye_r" } do
		local bone = head:FindFirstChild(name, true)
		if bone and bone:IsA("Bone") then
			local from = head.CFrame:ToObjectSpace(bone.WorldCFrame)
			table.insert(eyes, { bone = bone, rest = bone.CFrame, turned = from.Rotation, at = from.Position, yaw = 0, pitch = 0 })
		end
	end
	if #eyes == 0 then
		return nil
	end
	local new: Pair = { head = head, eyes = eyes, target = nil, chooseAt = 0 }
	pairs_[body] = new
	return new
end

local function headOf(body: Model): BasePart?
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local head = body:FindFirstChild("Head")
	return if humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") then head else nil
end

-- Which way `point` is from `at` in the head, in radians: to the left, and up.
local function anglesTo(head: BasePart, at: Vector3, point: Vector3): (number, number)
	local way = head.CFrame:PointToObjectSpace(point) - at
	return math.atan2(-way.X, -way.Z), math.atan2(way.Y, Vector3.new(way.X, 0, way.Z).Magnitude)
end

-- The nearest head that `mine` could notice.
local function choose(mine: BasePart, heads: { BasePart }, params: RaycastParams): BasePart?
	local best, nearest = nil, REACH
	local from = mine.CFrame * EYES
	for _, head in heads do
		local point = head.CFrame * EYES
		local distance = (point - from).Magnitude
		if head ~= mine and distance < nearest and math.abs((anglesTo(mine, EYES, point))) < math.rad(FIELD) then
			if not workspace:Raycast(from, point - from, params) then
				best, nearest = head, distance
			end
		end
	end
	return best
end

local function update(dt: number)
	local bodies = Bodies.all()
	local heads = {}
	for _, body in bodies do
		local head = headOf(body)
		if head then
			table.insert(heads, head)
		end
	end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local filtered = false
	local now, camera = os.clock(), workspace.CurrentCamera.CFrame.Position
	local ease = 1 - math.exp(-SPEED * dt)
	for _, body in bodies do
		local mine = headOf(body)
		if not mine or (mine.Position - camera).Magnitude > SEEN then
			continue
		end
		local pair = find(body)
		if not pair then
			continue
		end
		if now >= pair.chooseAt then
			pair.chooseAt = now + EVERY
			if not filtered then
				filtered = true
				params.FilterDescendantsInstances = { workspace.CurrentCamera, unpack(bodies) } :: { Instance }
			end
			pair.target = choose(mine, heads, params)
		end
		local target = pair.target
		local point = if target and target.Parent then target.CFrame * EYES else nil
		for _, eye in pair.eyes do
			local yaw, pitch = 0, 0
			if point then
				yaw, pitch = anglesTo(mine, eye.at, point)
				yaw = math.clamp(yaw, -math.rad(SIDEWAYS), math.rad(SIDEWAYS))
				pitch = math.clamp(pitch, -math.rad(UPWARD), math.rad(UPWARD))
			end
			local toYaw, toPitch = yaw - eye.yaw, pitch - eye.pitch
			if math.abs(toYaw) + math.abs(toPitch) < 1e-3 then
				continue
			end
			eye.yaw += toYaw * ease
			eye.pitch += toPitch * ease
			-- turned about the head's own axes, whichever way the bone lies in it
			local turn = CFrame.Angles(0, eye.yaw, 0) * CFrame.Angles(eye.pitch, 0, 0)
			eye.bone.CFrame = eye.rest * (eye.turned:Inverse() * turn * eye.turned)
		end
	end
	for body in pairs_ do
		-- (one that is only put away, by PuppetController, keeps its own: its eyes are still turned)
		if not body:IsDescendantOf(game) then
			pairs_[body] = nil
		end
	end
end

function EyesController.start(_self)
	RunService.PreRender:Connect(update)
end

return EyesController
