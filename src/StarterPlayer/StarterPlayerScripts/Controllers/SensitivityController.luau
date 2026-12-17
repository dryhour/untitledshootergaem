-- Turns the camera more or less than Roblox's own camera does, by Sensitivity.scale (set in Settings, and
-- by aiming down sights). Each frame the view is noted just before Roblox's camera runs (Camera - 1) and
-- looked at again just after it (Camera + 1): what it turned in between was the mouse (or a gamepad stick),
-- and that turn is made `scale` times as big. Recoil and shaking come later (GunController at Camera + 2 and
-- on), so they are left as they are.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local MouseController = require(script.Parent.MouseController)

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
	RunService:BindToRenderStep("SensitivityController", Enum.RenderPriority.Camera.Value + 1, function()
		local start = before
		before = nil
		local scale = Sensitivity.scale
		if not start or math.abs(scale - 1) < 1e-3 or not ours() then
			return
		end
		local now = camera.CFrame
		local yaw0, pitch0 = angles(start)
		local yaw1, pitch1 = angles(now)
		local turned = (yaw1 - yaw0 + math.pi) % (2 * math.pi) - math.pi
		local tilted = pitch1 - pitch0
		if math.abs(turned) < 1e-6 and math.abs(tilted) < 1e-6 then
			return
		end
		local pitch = math.clamp(pitch0 + tilted * scale, -MAX_PITCH, MAX_PITCH)
		camera.CFrame = CFrame.new(now.Position) * CFrame.fromOrientation(pitch, yaw0 + turned * scale, 0)
	end)
end

return SensitivityController
