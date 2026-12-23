-- Turns the camera more or less than Roblox's own camera does, by Sensitivity.scale (set in Settings, and
-- by aiming down sights). Each frame the view is noted just before Roblox's camera runs (Camera - 1) and
-- looked at again just after it (Camera + 1): what it turned in between was the mouse (or a gamepad stick),
-- and that turn is made `scale` times as big. Recoil and shaking come later (GunController at Camera + 2 and
-- on), so they are left as they are.
-- Roblox's own camera sensitivity setting (Settings > Camera) is taken back out, so only ours counts: Roblox's
-- camera turns by its setting times the mouse, and this makes that our scale times the mouse instead.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local Look = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Look"))
local MouseController = require(script.Parent.MouseController)
local CameraController = require(script.Parent.CameraController)

local MAX_PITCH = math.rad(80)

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

function SensitivityController.start(_self)
	UserInputService.MouseDeltaSensitivity = 1 -- Roblox's own camera is left as it is
	RunService:BindToRenderStep("SensitivityBefore", Enum.RenderPriority.Camera.Value - 1, function()
		before = if ours() then camera.CFrame else nil
	end)
	local function turn()
		local start = before
		before = nil
		-- Roblox's own camera has already turned by its MouseSensitivity; this multiplies that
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
	RunService:BindToRenderStep("SensitivityController", Enum.RenderPriority.Camera.Value + 1, function()
		turn()
		CameraController:place() -- last, so the view is only turned for what is drawn
	end)
end

return SensitivityController
