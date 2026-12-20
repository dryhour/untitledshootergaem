-- For testing the checks, with the admin commands "toggle triggerbot" and "toggle triggerbot2": shoots by itself when
-- an enemy is under the crosshair. The first fires the gun's remote, as most such scripts do; the second pulls the
-- gun's trigger, so the game itself fires. toggleServer puts a copy on the client of whoever asked for it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Bots = require(Shared:WaitForChild("Bots"))
local GunStats = require(Shared:WaitForChild("GunStats"))

local STEP = "Triggerbot"

local player = Players.LocalPlayer
local pulls = script.Parent:GetAttribute("Kind") == "triggerbot2"

-- The RemoteEvent of GunService, wherever Networker keeps it.
local function gunRemote(): RemoteEvent?
	for _, folder in ReplicatedStorage:WaitForChild("Packages"):GetDescendants() do
		if folder.Name == "GunService" then
			return folder:FindFirstChildOfClass("RemoteEvent")
		end
	end
	return nil
end

local function trigger(): InputAction?
	local controllers = player:WaitForChild("PlayerScripts"):WaitForChild("Controllers")
	local context = controllers:WaitForChild("GunController"):FindFirstChild("GunContext")
	return context and context:FindFirstChild("Fire") :: InputAction?
end

local remote, fire = gunRemote(), trigger()
local nextShot = 0
local down = false

local function isEnemy(part: Instance, character: Model): boolean
	local humanoid, body = Ballistics.humanoidFromPart(part)
	if not humanoid or not body or body == character or humanoid.Health <= 0 then
		return false
	end
	local team = Bots.teamOf(character)
	return CollectionService:HasTag(body, "Dummy") or team == nil or Bots.teamOf(body) ~= team
end

local function pull(on: boolean)
	if fire and down ~= on then
		down = on;
		(fire :: any):Fire(on)
	end
end

-- after the camera has been placed for this frame, and before the gun fires (GunController)
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
	if (script.Parent :: Instance):GetAttribute("Off") then
		pull(false)
		RunService:UnbindFromRenderStep(STEP) -- turned off
		return
	end
	local character = player.Character
	local tool = character and Held.get(player)
	local cfg = tool and GunStats.of(tool)
	if not character or not cfg then
		pull(false)
		return
	end
	local at = workspace.CurrentCamera.CFrame
	local hit = Ballistics.cast(at.Position, at.LookVector, cfg.Range, { character })
	local on = hit ~= nil and isEnemy(hit.Instance, character)
	if pulls then
		pull(on)
	elseif on and remote and os.clock() >= nextShot then
		nextShot = os.clock() + cfg.FireInterval
		remote:FireServer("fire", at.Position, at.LookVector)
	end
end)
