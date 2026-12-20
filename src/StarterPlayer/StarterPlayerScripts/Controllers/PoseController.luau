-- Poses every character on this client, and tells the server how far up or down we look
-- and whether we crouch.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterPose"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local BodyViewController = require(script.Parent.BodyViewController)
local MovementController = require(script.Parent.MovementController)

local camera = workspace.CurrentCamera

local SEND_EVERY = 1 / 20 -- seconds
local SEND_CHANGE = math.rad(0.5) -- smaller moves aren't worth sending

local PoseController = { networker = nil :: any }

local function pitch(): number
	if BodyViewController.away then
		return BodyViewController.pitch -- the camera is somewhere else
	end
	return math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1))
end

function PoseController.start(self)
	self.networker = Networker.client.new("PoseService", self)
	CharacterPose.start(pitch)

	local sent, waited = 0, 0
	local sentCrouch = false
	game:GetService("Players").LocalPlayer.CharacterAdded:Connect(function()
		sent = math.huge -- a new character starts level and upright
		sentCrouch = false
	end)
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		local crouching = MovementController:isCrouching()
		if crouching ~= sentCrouch then
			sentCrouch = crouching
			self.networker:fire("crouch", crouching)
		end
		local now = pitch()
		if waited >= SEND_EVERY and math.abs(now - sent) > SEND_CHANGE then
			waited, sent = 0, now
			self.networker:fire("look", now)
		end
	end)
end

return PoseController
