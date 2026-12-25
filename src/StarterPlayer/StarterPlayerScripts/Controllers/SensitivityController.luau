-- Turns the camera more or less than Roblox's own camera does, by Sensitivity.scale (set in Settings, and
-- by aiming down sights).
-- The mouse: Roblox's camera turns by an InputAction (CameraRotationAction in its PlayerModule), whose bindings for the mouse
-- have a Scale. That is set each time ours changes, and there is nothing to do in between. An older PlayerModule has no such
-- action and goes by the mouse events, which MouseDeltaSensitivity multiplies: then that is set instead (never both), and
-- what reads the mouse elsewhere takes it out again (Look.mouse).
-- A controller's stick and fingers: Roblox has no such number for them. Only while one of those is in use, each frame the
-- view is noted just before Roblox's camera runs (Camera - 1) and looked at again just after it (Camera + 1): what it turned
-- in between is made `scale` times as big. Recoil and shaking come later (GunController at Camera + 2 and on), so they are
-- left as they are.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local Look = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Look"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local SettingState = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SettingState"))
local MouseController = require(script.Parent.MouseController)
local CameraController = require(script.Parent.CameraController)

local MAX_PITCH = math.rad(80)
local MOST = 10 -- as much as Roblox lets MouseDeltaSensitivity be
local MOUSE_BINDINGS = { "MouseBinding", "TrackpadBinding" }
local WAIT = 10 -- seconds for Roblox's camera to be there

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local SensitivityController = {}

local before: CFrame? = nil -- the view just before Roblox's camera turned it this frame

local function angles(cframe: CFrame): (number, number)
	local look = cframe.LookVector
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

-- Only our own first person view: not a death camera, spectating, a drone or a Dropcam.
local function ours(): boolean
	if MouseController.free or camera.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and camera.CameraSubject == humanoid
end

-- By stick or finger: what Roblox's camera has just turned, times the scale.
local function turn()
	local start = before
	before = nil
	local scale = Sensitivity.scale
	-- a finger that holds FIRE turns the view as well, which Roblox's camera leaves out
	local drag = Look.buttonDrag() * Sensitivity.PerPixel
	local dragged = drag.Magnitude > 0
	if not start or (math.abs(scale - 1) < 1e-3 and not dragged) or not ours() then
		return
	end
	local now = camera.CFrame
	local yaw0, pitch0 = angles(start)
	local yaw1, pitch1 = angles(now)
	local turned = (yaw1 - yaw0 + math.pi) % (2 * math.pi) - math.pi
	local tilted = pitch1 - pitch0
	if math.abs(turned) < 1e-6 and math.abs(tilted) < 1e-6 and not dragged then
		return
	end
	local pitch = math.clamp(pitch0 + (tilted - drag.Y) * scale, -MAX_PITCH, MAX_PITCH)
	camera.CFrame = CFrame.new(now.Position) * CFrame.fromOrientation(pitch, yaw0 + (turned - drag.X) * scale, 0)
end

-- The mouse's bindings of Roblox's camera, or none if it is an older one.
local function cameraBindings(): { InputBinding }
	local found = {}
	local at: Instance? = StarterPlayer
	for _, name in { "PlayerModule", "InputContexts", "CameraContext", "CameraRotationAction" } do
		at = at and at:WaitForChild(name, WAIT)
	end
	for _, name in MOUSE_BINDINGS do
		local binding = at and at:WaitForChild(name, WAIT)
		if binding then
			table.insert(found, binding :: InputBinding)
		end
	end
	return found
end

local function byMouse()
	local bindings = cameraBindings()
	if #bindings == 0 then
		SettingState.watch(function()
			UserInputService.MouseDeltaSensitivity = math.clamp(Sensitivity.scale, 0, MOST)
		end)
		return
	end
	UserInputService.MouseDeltaSensitivity = 1
	local robloxs = UserSettings():GetService("UserGameSettings") -- (its own setting still counts, times ours)
	local function set(scale: number)
		local wanted = robloxs.MouseSensitivity * scale
		for _, binding in bindings do
			if math.abs(binding.Scale - wanted) > wanted * 1e-4 then
				binding.Scale = wanted
			end
		end
	end
	SettingState.watch(function()
		set(Sensitivity.scale)
	end)
	-- Roblox's camera sets it as it starts, and when its own setting is changed: ours goes back in
	for _, binding in bindings do
		binding:GetPropertyChangedSignal("Scale"):Connect(function()
			set(Sensitivity.scale)
		end)
	end
end

local BEFORE = "SensitivityBefore"

-- The mouse is in use, or something that has to be followed each frame.
local following = false
local function follow()
	local wanted = Keybinds.device() == "Pad" or Keybinds.device() == "Touch"
	if wanted == following then
		return
	end
	following = wanted
	before = nil
	if wanted then
		RunService:BindToRenderStep(BEFORE, Enum.RenderPriority.Camera.Value - 1, function()
			before = if ours() then camera.CFrame else nil
		end)
	else
		RunService:UnbindFromRenderStep(BEFORE)
	end
end

function SensitivityController.start(_self)
	task.spawn(byMouse)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(follow)
	follow()
	RunService:BindToRenderStep("SensitivityController", Enum.RenderPriority.Camera.Value + 1, function()
		if following then
			turn()
		end
		CameraController:place() -- every frame, as we move: last, so the view is only turned for what is drawn
	end)
end

return SensitivityController
