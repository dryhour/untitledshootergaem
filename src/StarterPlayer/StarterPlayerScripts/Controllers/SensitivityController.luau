-- Turns the camera more or less than Roblox's own camera does, by Sensitivity.scale (set in Settings, and
-- by aiming down sights). Roblox's camera does the turning as usual; this adds the difference, or takes it
-- away, from the same mouse movement. How far Roblox turns for a bit of mouse is learned as we go, as it
-- depends on the player's own Roblox sensitivity setting.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local MouseController = require(script.Parent.MouseController)

local camera = workspace.CurrentCamera

local LEARN = 0.1 -- how quickly the estimate follows what is seen
local MAX_PITCH = math.rad(80)

local SensitivityController = {}

local perX, perY = 0.003, 0.0015 -- radians turned by Roblox for one unit of mouse movement, sideways and up or down
local lastYaw: number?, lastPitch = nil, 0

local function angles(cframe: CFrame): (number, number)
	local look = cframe.LookVector
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function update()
	if MouseController.free or camera.CameraType ~= Enum.CameraType.Custom then
		lastYaw = nil
		return
	end
	local cframe = camera.CFrame
	local yaw, pitch = angles(cframe)
	local delta = UserInputService:GetMouseDelta()

	-- how far Roblox's camera turned this frame, for this much movement
	if lastYaw then
		if math.abs(delta.X) >= 4 then
			local turned = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
			local sample = -turned / delta.X
			if sample > 0.0003 and sample < 0.03 then
				perX += (sample - perX) * LEARN
			end
		end
		if math.abs(delta.Y) >= 4 then
			local sample = -(pitch - lastPitch) / delta.Y
			if sample > 0.0001 and sample < 0.03 then
				perY += (sample - perY) * LEARN
			end
		end
	end

	local extra = Sensitivity.scale - 1
	if math.abs(extra) > 1e-3 and delta.Magnitude > 0 then
		local turn = -delta.X * perX * extra
		local tilt = math.clamp(pitch - delta.Y * perY * extra, -MAX_PITCH, MAX_PITCH) - pitch
		camera.CFrame = CFrame.Angles(0, turn, 0) * cframe.Rotation * CFrame.Angles(tilt, 0, 0) + cframe.Position
		yaw, pitch = angles(camera.CFrame)
	end
	lastYaw, lastPitch = yaw, pitch
end

function SensitivityController.start(_self)
	UserInputService.MouseDeltaSensitivity = 1 -- Roblox's own camera is left as it is
	-- after everything else that turns the camera, so only the mouse is seen as turning it
	RunService:BindToRenderStep("SensitivityController", Enum.RenderPriority.Camera.Value + 100, update)
end

return SensitivityController
