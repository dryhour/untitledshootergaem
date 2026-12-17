-- The menu's view: a still camera that turns a little toward the mouse. It looks from a part in Workspace
-- called MenuCamera if there is one, and otherwise from just behind the spawn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Springs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Springs"))

local MAX_YAW, MAX_PITCH = math.rad(4), math.rad(2.5) -- with the mouse at the edge of the screen
local SPEED, DAMPING = 6, 0.9 -- of the spring the view follows on
local DEFAULT = CFrame.lookAt(Vector3.new(0, 8, 18), Vector3.new(0, 6, 0))

local MenuCamera = {}

function MenuCamera.start(_self)
	local mouse = Players.LocalPlayer:GetMouse()
	local sway = Springs.new(Vector2.zero, SPEED, DAMPING)
	RunService:BindToRenderStep("MenuCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local camera = workspace.CurrentCamera
		local part = workspace:FindFirstChild("MenuCamera")
		local view = if part and part:IsA("BasePart") then part.CFrame else DEFAULT

		local size = camera.ViewportSize
		if UserInputService.MouseEnabled and size.X > 0 and size.Y > 0 then
			-- -1 to 1 from the middle of the screen, and never further
			sway.target = Vector2.new(
				math.clamp(mouse.X / size.X * 2 - 1, -1, 1),
				math.clamp(mouse.Y / size.Y * 2 - 1, -1, 1)
			)
		end
		local offset = sway:step(dt)

		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view * CFrame.Angles(-offset.Y * MAX_PITCH, -offset.X * MAX_YAW, 0)
	end)
end

return MenuCamera
