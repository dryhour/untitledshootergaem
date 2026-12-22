-- The view after you die: pulls back out of your body's eyes to behind it, turning to face whoever
-- killed you. The mouse can look around from there. Respawning gives the normal view back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TweenService = game:GetService("TweenService")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local GrenadeFlight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeFlight"))
local CameraController = require(script.Parent.CameraController)
local DamageArcs = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("DamageArcs"))

local camera = workspace.CurrentCamera

local DISTANCE = 10 -- studs behind the body
local HEIGHT = 1.5 -- above the body that the view is centred on
local PULL_TIME = 0.9 -- seconds to get out there
local TURN_TIME = 0.8 -- and to turn toward the killer
local PITCH = math.rad(-18) -- looking down on the body
local FOLLOW = 10 -- how closely it follows the body as it falls
-- Without teams (deathmatch, practice) nobody is left to watch, so the view is a little cinematic: it circles the
-- body, drifts out, narrows its field of view, and black bars slide in.
local ORBIT = math.rad(14) -- degrees a second around the body
local DRIFT = 0.6 -- studs a second further out, up to DRIFT_MAX more
local DRIFT_MAX = 5
local FILM_FOV = 52
local BAR = 0.09 -- of the screen's height, each
local HEAD_SHOWN = 2.5 -- nearer than this the head is hidden, or we would see the inside of it

type Watching = {
	body: Model,
	focus: Vector3,
	look: Vector3, -- at the moment of death
	goal: Vector3, -- what to turn to
	age: number,
	headShown: boolean,
	film: boolean,
}
local watching: Watching? = nil
local lastWatched: Watching? = nil -- what stop() ended, for resume()

local DeathCameraController = {}

local bars: { Frame }? = nil

-- The black bars top and bottom: in, or out.
local function letterbox(on: boolean)
	if not bars then
		if not on then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "DeathFilm"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 20
		local made = {}
		for index = 1, 2 do
			local bar = Instance.new("Frame")
			bar.BackgroundColor3 = Color3.new(0, 0, 0)
			bar.BorderSizePixel = 0
			bar.AnchorPoint = Vector2.new(0, if index == 1 then 0 else 1)
			bar.Position = UDim2.fromScale(0, if index == 1 then 0 else 1)
			bar.Size = UDim2.fromScale(1, 0)
			bar.Parent = gui
			made[index] = bar
		end
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		bars = made
	end
	for _, bar in bars :: { Frame } do
		TweenService:Create(bar, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, if on then BAR else 0) }):Play()
	end
end

local function endFilm()
	letterbox(false)
	CameraController:setFov(CameraController.BaseFov)
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function showHead(body: Model, shown: boolean)
	local hidden = if shown then 0 else 1
	local head = body:FindFirstChild("Head")
	for _, item in body:GetDescendants() do
		local onHead = item.Parent and (item.Parent.Name == "Head" or item.Parent:IsA("Accessory") or (head ~= nil and item:IsDescendantOf(head)))
		if item:IsA("BasePart") and (item.Name == "Head" or onHead) then
			item.LocalTransparencyModifier = hidden
		elseif item:IsA("Decal") and onHead then
			(item :: any).LocalTransparencyModifier = hidden
		end
	end
end

-- Starts watching our own body.
function DeathCameraController.watch(_self, body: Model)
	local head = body:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	camera.CameraSubject = head -- the old one is about to go

	local look = camera.CFrame.LookVector
	local from = DamageArcs:lastHurtFrom()
	local toward = if from then from - head.Position else look
	local flat = toward * Vector3.new(1, 0, 1)
	if flat.Magnitude < 3 and from then -- our own grenade, say
		flat = look * Vector3.new(1, 0, 1)
	end
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	watching = {
		body = body,
		focus = camera.CFrame.Position,
		look = look,
		goal = flat * math.cos(PITCH) + Vector3.yAxis * math.sin(PITCH),
		age = 0,
		headShown = false,
		film = not FLAGS.TEAMS_ENABLED and not FLAGS.KILL_CAM, -- not in 1v1s: they have the kill cam
	}
	showHead(body, false)
	if watching.film then
		letterbox(true)
	end
end

-- Leaves the camera to someone else.
function DeathCameraController.stop(_self)
	lastWatched = watching or lastWatched
	if watching and watching.film then
		endFilm()
	end
	watching = nil
end

-- Back to our own body, when there is nobody else left to watch.
function DeathCameraController.resume(_self)
	local now = lastWatched
	if watching or not now or not now.body:IsDescendantOf(workspace) then
		return
	end
	local head = now.body:FindFirstChild("Head") :: BasePart?
	if head then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = head
		now.focus = camera.CFrame.Position
		now.look = camera.CFrame.LookVector
		now.goal = now.look
		now.age = 0
		now.headShown = false
		watching = now
		showHead(now.body, false)
		if now.film then
			letterbox(true)
		end
	end
end

local function update(dt: number)
	local now = watching
	if not now then
		return
	end
	now.age += dt

	-- Roblox's camera has already turned with the mouse, starting from where we pointed it last frame
	local look = camera.CFrame.LookVector
	if now.age < TURN_TIME then
		local turn = CFrame.lookAlong(Vector3.zero, now.look):Lerp(CFrame.lookAlong(Vector3.zero, now.goal), smooth(now.age / TURN_TIME))
		look = turn.LookVector
	end

	local torso = now.body:FindFirstChild("UpperTorso") :: BasePart?
	if torso then
		local target = torso.Position + Vector3.new(0, HEIGHT, 0)
		now.focus = now.focus:Lerp(target, 1 - math.exp(-FOLLOW * dt))
	end

	-- not through the map
	if now.film and now.age >= TURN_TIME then
		look = (CFrame.Angles(0, ORBIT * dt, 0) * CFrame.lookAlong(Vector3.zero, look)).LookVector -- round the body
	end
	local distance = DISTANCE * smooth(now.age / PULL_TIME)
	if now.film then
		distance += math.min(math.max(now.age - PULL_TIME, 0) * DRIFT, DRIFT_MAX)
		local fov = CameraController.BaseFov + (FILM_FOV - CameraController.BaseFov) * smooth(now.age / 2)
		CameraController:setFov(fov)
	end
	if distance > 0.05 then
		local wall = workspace:Spherecast(now.focus, 0.4, -look * distance, GrenadeFlight.params())
		distance = if wall then wall.Distance else distance
	end
	camera.CFrame = CFrame.lookAlong(now.focus - look * distance, look)
	camera.Focus = CFrame.new(now.focus)
	local shown = distance > HEAD_SHOWN
	if shown ~= now.headShown then
		now.headShown = shown
		showHead(now.body, shown)
	end
end

function DeathCameraController.start(_self)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		lastWatched = nil
		endFilm()
		if watching then
			watching = nil
			local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
			if flat.Magnitude > 1e-3 then
				camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, flat.Unit) -- not looking down at the floor
			end
		end
	end)
	-- right after Roblox's camera; blast shake goes on top of it
	RunService:BindToRenderStep("DeathCameraController", Enum.RenderPriority.Camera.Value + 1, update)
end

return DeathCameraController
