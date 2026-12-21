-- Press Z to ping where the camera is looking, or click a spot on the map (open with M, or the one in the corner
-- with the mouse free) to ping there; Z does nothing while the map is open. Your teammates see it too (PingService passes it on),
-- and nobody else does. Without teams (1v1s, practice) there is nobody to ping for, so it is off. It plays Assets.Effects.Ping and a sound, and goes away after a few seconds.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Config = require(Shared:WaitForChild("PingConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local WorldSound = require(Shared:WaitForChild("Utils"):WaitForChild("WorldSound"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local MouseController = require(script.Parent.MouseController)
local Minimap = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Minimap"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local count, last, lockedUntil = 0, 0, 0 -- the limit; PingService keeps the same one

local PingController = { networker = nil :: any }

local function show(position: Vector3)
	local source = ReplicatedStorage.Assets.Effects:FindFirstChild(Config.Effect) :: Attachment?
	if source then
		local effect = source:Clone()
		effect.Position = position + source.Position -- it is made to stand a little above the spot
		effect.Parent = workspace.Terrain
		Debris:AddItem(effect, Config.Duration)
	end
	Minimap.ping(position, Config.Duration)
	WorldSound.play(Config.Sound, position, 0, Config.HearRange, Config.HearRange * 2)
end

-- Called by PingService: a teammate pinged.
function PingController.pinged(_self, position: Vector3)
	show(position)
end

-- `onMap`: the map was clicked, so where the mouse is on it.
local function ping(onMap: boolean?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- on the map, where the mouse is; otherwise where the camera looks (not while the mouse is freed)
	local position: Vector3? = nil
	if onMap then
		position = Minimap.pointed()
	elseif not MouseController.free then
		local hit = Ballistics.cast(camera.CFrame.Position, camera.CFrame.LookVector, Config.Range, { character })
		position = hit and hit.Position
	end
	if not position then
		return -- off the map, or looking at the sky
	end
	local now = os.clock()
	if now < lockedUntil then
		return
	end

	if now - last > Config.ResetAfter then
		count = 0
	end
	count += 1
	last = now
	if count >= Config.MaxPings then
		count = 0
		lockedUntil = now + Config.Lockout
	end

	show(position)
	PingController.networker:fire("ping", position)
end

function PingController.init(self)
	self.networker = Networker.client.new("PingService", self)
end

function PingController.start(_self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	local context = Instance.new("InputContext")
	context.Name = "PingContext"
	local action = Instance.new("InputAction")
	action.Name = "Ping"
	for _, key in Config.Keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(function()
		if not Minimap.isOpen() then -- on the open map it is a click instead
			ping()
		end
	end)
	-- a click on the map (Minimap's button over it); A on a controller, on the open map
	Minimap.onClicked(function()
		ping(true)
	end)
	local click = Instance.new("InputAction")
	click.Name = "MapPing"
	for _, key in { Enum.KeyCode.ButtonA } do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = click
	end
	click.Parent = context
	click.Pressed:Connect(function()
		if Minimap.isOpen() then
			ping(true)
		end
	end)
	context.Parent = script
end

return PingController
