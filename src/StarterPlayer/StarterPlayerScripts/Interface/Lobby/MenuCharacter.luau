-- You, on the right of the home page: standing in the world before the menu's camera (MenuCamera) with a gun, in the
-- uniform players wear in a deathmatch (PlayerBody, no agent), and looking at the mouse: the eyes first, then the
-- head, and the chest and the gun some of the way. Going to another page, you walk off the screen; coming back, in again.
-- The server builds it (CharacterService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local Held = require(Shared:WaitForChild("Held"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local Springs = require(Shared:WaitForChild("Utils"):WaitForChild("Springs"))
local MenuCamera = require(script.Parent.MenuCamera)
local Stage = require(script.Parent.Stage) :: any

local AHEAD = 7.6 -- studs in front of the camera
local ACROSS = 0.54 -- how far to the right: 0 is the middle of the screen, 1 its edge
local FLOOR = 6.2 -- studs the floor is below the camera
local YAW = math.rad(38) -- from facing the camera; positive is toward the left of the screen
local NEAR = 3.8 -- studs in front of the camera: where the mouse is, to the one looking at it
-- How much of the way to the mouse each turns, sideways and up or down, and at most (degrees). The feet stay put.
local CHEST, CHEST_MOST = Vector2.new(0.4, 0.35), Vector2.new(24, 12)
local HEAD, HEAD_MOST = Vector2.new(0.5, 0.45), Vector2.new(42, 20) -- on top of the chest
local EYES_MOST = Vector2.new(30, 18) -- the rest of the way; further, and the pupil goes under the lids
local CHEST_SPEED, HEAD_SPEED, EYES_SPEED, DAMPING = 5, 8, 20, 0.95
local IDLE = "rbxassetid://507766388" -- as AnimationController's
local AWAY = Vector3.new(0, -400, 0) -- where it waits while another page is open
local WALK, WALK_SPEED = "rbxassetid://10921541949", 9.6 -- Shared/Locomotion's, and the studs a second its feet go back with these legs
local LEAVES = Vector3.new(0.88, 0, -0.47) -- which way it walks off, as the camera sees it: to the right, and away
local PACE, SETS_OFF, TURNS = 8.5, 9, 9 -- studs a second, how quickly it gets to that, and how quickly it turns
local HALF = 2.4 -- studs: about half as wide as it is with the gun
local FURTHEST = 30 -- studs from its place at most

local MenuCharacter = {}

type Eye = { bone: Bone, rest: CFrame, turned: CFrame, at: Vector3 } -- `turned`: at rest, from the head

-- The eyes in a head (EyesController turns them the same way in the game).
local function eyesOf(head: BasePart): { Eye }
	local eyes = {}
	for _, name in { "eye_l", "eye_r" } do
		local bone = head:FindFirstChild(name, true)
		if bone and bone:IsA("Bone") then
			local from = head.CFrame:ToObjectSpace(bone.WorldCFrame)
			table.insert(eyes, { bone = bone, rest = bone.CFrame, turned = from.Rotation, at = from.Position })
		end
	end
	return eyes
end

-- Which way `point` is from a place that faces the way `from` does, in radians: to the left, and up.
local function anglesTo(from: CFrame, point: Vector3): Vector2
	local way = from:PointToObjectSpace(point)
	return Vector2.new(math.atan2(-way.X, -way.Z), math.atan2(way.Y, Vector3.new(way.X, 0, way.Z).Magnitude))
end

local function within(angles: Vector2, most: Vector2): Vector2
	local x, y = math.rad(most.X), math.rad(most.Y)
	return Vector2.new(math.clamp(angles.X, -x, x), math.clamp(angles.Y, -y, y))
end

local function turned(angles: Vector2): CFrame
	return CFrame.Angles(0, angles.X, 0) * CFrame.Angles(angles.Y, 0, 0)
end

-- The part called MenuPlayer in Workspace, if there is one: where the player stands. Its bottom is the floor, and the
-- player faces the way its front does. It isn't drawn here, so it can be hidden (Transparency) and moved in Studio.
local SPOT = "MenuPlayer"

local function spotOf(stands: number): CFrame?
	local part = workspace:FindFirstChild(SPOT)
	if not part or not part:IsA("BasePart") then
		return nil
	end
	local floor = (part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)).Position
	return CFrame.new(floor + Vector3.yAxis * stands) * part.CFrame.Rotation
end

-- Walks it off and back. `walker.step(dt, here, place, off)`: whether it is to be at its place (`here`), where that is, the way
-- off, and whether it can't be seen so many studs that way. Returns where it is, or nil when it is gone.
function MenuCharacter.walker()
	local walker = { out = 0, pace = 0 } -- studs from its place, and studs a second
	local facing: CFrame? = nil
	function walker.step(dt: number, here: boolean, place: CFrame, way: Vector3, off: (number) -> boolean): CFrame?
		if walker.out < 0 then -- it was gone
			if not here then
				return nil
			end
			walker.out = 0
			while walker.out < FURTHEST and not off(walker.out) do
				walker.out += 0.5
			end
			walker.pace = PACE
			facing = CFrame.lookAlong(Vector3.zero, -way)
		end
		local toward = if here then (if walker.out > 0.5 then CFrame.lookAlong(Vector3.zero, -way) else place.Rotation) else CFrame.lookAlong(Vector3.zero, way)
		local now = (facing or place.Rotation):Lerp(toward, 1 - math.exp(-TURNS * dt))
		facing = now
		-- slower as it gets back to its place; and going, only as far as it has turned that way
		local wanted = if not here then PACE * math.max(now.LookVector:Dot(way), 0) elseif walker.out > 0 then math.min(PACE, walker.out * 5 + 0.5) else 0
		walker.pace += (wanted - walker.pace) * (1 - math.exp(-SETS_OFF * dt))
		walker.out += (if here then -1 else 1) * walker.pace * dt
		if here and walker.out <= 0.02 then
			walker.out, walker.pace = 0, 0
		elseif not here and (walker.out >= FURTHEST or off(walker.out)) then
			walker.out, walker.pace = -1, 0
			return nil
		end
		return CFrame.new(place.Position + way * walker.out) * now
	end
	-- at once at its place
	function walker.reset()
		walker.out, walker.pace, facing = 0, 0, nil
	end
	return walker
end

function MenuCharacter.start(_self)
	local player = Players.LocalPlayer
	local page = player:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main"):WaitForChild("Body"):WaitForChild("HomePage")
	local source = ReplicatedStorage:WaitForChild("MenuCharacters", 30)
	source = source and source:WaitForChild(tostring(player.UserId), 30)
	if not source then
		return -- the menu's services aren't in this place, or the avatar couldn't be loaded
	end

	if not game:IsLoaded() then
		game.Loaded:Wait() -- all of the bodies' meshes have to be here
	end

	local model = source:Clone() :: Model
	model.Name = "MenuCharacter"
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local head = model:FindFirstChild("Head") :: BasePart?
	local waist, neck = model:FindFirstChild("Waist", true), model:FindFirstChild("Neck", true)
	if not root or not humanoid or not head or not waist or not neck or not waist:IsA("Motor6D") or not neck:IsA("Motor6D") then
		return
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = item == root -- the rest hang off its joints
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		end
	end
	root.Transparency = 1
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false
	model:PivotTo(CFrame.new(AWAY))
	model.Parent = workspace -- in the world first: animations don't load outside it
	PlayerBody.wear(model, PlayerBody.of(nil), nil)
	local gun = Held.look(model)
	if gun then
		gun:SetAttribute("DrawnAt", nil)
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = IDLE
	local loaded, track = pcall((animator :: Animator).LoadAnimation, animator :: Animator, animation)
	if loaded and track then
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Idle
		track:Play(0)
	end
	local walks = Instance.new("Animation")
	walks.AnimationId = WALK
	local ready, steps = pcall((animator :: Animator).LoadAnimation, animator :: Animator, walks)
	if ready and steps then
		steps.Looped = true
		steps.Priority = Enum.AnimationPriority.Movement
	end

	local eyes = eyesOf(head)
	local chestLook = Springs.new(Vector2.zero, CHEST_SPEED, DAMPING) -- each yaw and pitch
	local headLook = Springs.new(Vector2.zero, HEAD_SPEED, DAMPING)
	local eyesLook = Springs.new(Vector2.zero, EYES_SPEED, DAMPING)
	CharacterPose.add(model, function()
		return chestLook.value.Y
	end)
	CharacterPose.start()
	-- CharacterPose poses the joints by their Transform and remembers their C0 from the first time: the turns below go in
	-- C0, so neither undoes the other
	local waistRest, neckRest = waist.C0, neck.C0
	RunService.PostSimulation:Wait()
	RunService.PostSimulation:Wait()

	local mouse = player:GetMouse()
	local stands = humanoid.HipHeight + root.Size.Y / 2
	local walker = MenuCharacter.walker()
	RunService.PreRender:Connect(function(dt: number)
		local here = Stage.at == "home"
		if here and not page.Visible then
			walker.reset()
			model:PivotTo(CFrame.new(AWAY))
			return
		end
		local size = workspace.CurrentCamera.ViewportSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		-- the camera's place, level: `across` on the screen is further out the wider that is
		local home = MenuCamera.home()
		local view = CFrame.lookAlong(home.Position, home.LookVector * Vector3.new(1, 0, 1))
		local tall = math.tan(math.rad(MenuCamera.FOV / 2))
		local wide = tall * size.X / size.Y
		local place = spotOf(stands) or view * CFrame.new(AHEAD * wide * ACROSS, stands - FLOOR, -AHEAD) * CFrame.Angles(0, math.pi - YAW, 0)
		local rest, fov = MenuCamera.rest()
		tall = math.tan(math.rad(fov / 2))
		wide = tall * size.X / size.Y
		local leaving = view:VectorToWorldSpace(LEAVES).Unit
		local body = walker.step(math.min(dt, 0.1), here, place, leaving, function(out: number)
			local at = rest:PointToObjectSpace(place.Position + leaving * out)
			return at.X - HALF > -at.Z * wide
		end)
		local walking = body ~= nil and walker.pace > 0.3
		if ready and steps then
			if walking then
				if not steps.IsPlaying then
					steps:Play(0.15)
				end
				steps:AdjustSpeed(walker.pace / WALK_SPEED)
			elseif steps.IsPlaying then
				steps:Stop(0.25)
			end
		end
		model:PivotTo(body or CFrame.new(AWAY))
		if not body then
			return
		end

		-- where the mouse is in the world, as seen from where the camera rests; with none (a phone), into the camera
		local point = rest.Position
		if UserInputService.MouseEnabled then
			local x = math.clamp(mouse.X / size.X * 2 - 1, -1, 1)
			local y = math.clamp(1 - mouse.Y / size.Y * 2, -1, 1)
			point = rest:PointToWorldSpace(Vector3.new(x * wide, y * tall, -1) * NEAR)
		end
		local way = anglesTo(body.Rotation + head.Position, point)
		local looks = if here and walker.out < 0.5 then 1 else 0 -- walking, it looks where it goes
		chestLook.target = within(way * CHEST, CHEST_MOST) * looks
		headLook.target = within(way * HEAD, HEAD_MOST) * looks
		local chestTurn, headTurn = chestLook:step(dt), headLook:step(dt)
		waist.C0 = CFrame.new(waistRest.Position) * CFrame.Angles(0, chestTurn.X, 0) * waistRest.Rotation
		neck.C0 = CFrame.new(neckRest.Position) * turned(headTurn) * neckRest.Rotation

		if #eyes > 0 then
			eyesLook.target = within(anglesTo(head.CFrame * CFrame.new((eyes[1].at + eyes[#eyes].at) / 2), point), EYES_MOST) * looks
			local turn = turned(eyesLook:step(dt))
			for _, eye in eyes do
				eye.bone.CFrame = eye.rest * (eye.turned:Inverse() * turn * eye.turned)
			end
		end
	end)
end

return MenuCharacter
