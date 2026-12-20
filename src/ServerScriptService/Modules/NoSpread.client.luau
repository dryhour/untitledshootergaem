-- For testing the checks, with the admin command "toggle nospread": our shots say they have no spread at all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GunSpread = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GunSpread"))

local real = GunSpread.amount
GunSpread.amount = function()
	return 0
end
while not (script.Parent :: Instance):GetAttribute("Off") do
	RunService.Heartbeat:Wait()
end
GunSpread.amount = real
