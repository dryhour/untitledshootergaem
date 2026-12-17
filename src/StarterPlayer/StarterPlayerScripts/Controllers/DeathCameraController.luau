-- The view after you die: pulls back out of your body's eyes to behind it, turning to face whoever
-- killed you. The mouse can look around from there. Respawning gives the normal view back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GrenadeFlight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeFlight"))
local DamageArcs = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("DamageArcs"))

local camera = workspace.CurrentCamera

local DISTANCE = 10 -- studs behind the body
local HEIGHT = 1.5 -- above the body that the view is centred on
local PULL_TIME = 0.9 -- seconds to get out there
local TURN_TIME = 0.8 -- and to turn toward the killer
local PITCH = math.rad(-18) -- looking down on the body
local FOLLOW = 10 -- how closely it follows the body as it falls
local HEAD_SHOWN = 2.5 -- nearer than this the head is hidden, or we would see the inside of it

type Watching = {
	body: Model,
	focus: Vector3,
	look: Vector3, -- at the moment of death
	goal: Vector3, -- what to turn to
	age: number,
	headShown: boolean,
}
local watching: Watching? = nil

local DeathCameraController = {}

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function showHead(body: Model, shown: boolean)
	local hidden = if shown then 0 else 1
	for _, item in body:GetDescendants() do
		local onHead = item.Parent and (item.Parent.Name == "Head" or item.Parent:IsA("Accessory"))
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
	}
	showHead(body, false)
end

-- Leaves the camera to someone else.
function DeathCameraController.stop(_self)
	watching = nil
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
	local distance = DISTANCE * smooth(now.age / PULL_TIME)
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
