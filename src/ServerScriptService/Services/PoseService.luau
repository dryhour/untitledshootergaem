-- Passes on how far up or down each player looks and whether they crouch, so everyone sees it, and fits
-- guns to the hand that holds them. The posing itself is in Shared/CharacterPose.
-- No animation plays on the server: it only needs to know where heads, bodies and legs are for bullets to hit. Each
-- client animates everyone for itself (AnimationController).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local GunBuilder = require(script.Parent.Parent.Modules.GunBuilder)
local CharacterPose = require(ReplicatedStorage:WaitForChild("Shared").CharacterPose)
local Networker = require(ReplicatedStorage.Packages.Networker)

local PoseService = {}

-- Called by PoseController.
function PoseService.look(_self, player: Player, pitch: number)
	local character = player.Character
	if character and typeof(pitch) == "number" and pitch == pitch then
		character:SetAttribute(CharacterPose.Attribute, math.clamp(pitch, -math.pi / 2, math.pi / 2))
	end
end

-- Called by PoseController.
function PoseService.crouch(_self, player: Player, crouched: boolean)
	local character = player.Character
	if character then
		character:SetAttribute(CharacterPose.CrouchAttribute, crouched == true)
	end
end

local function setupGun(tool: Instance)
	if tool:IsA("Tool") then
		tool.Equipped:Connect(function()
			GunBuilder:fitToHand(tool, tool.Parent)
		end)
	end
end

-- Takes away what Roblox gives a character to play animations and send them round.
local function stopAnimating(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	local function check(item: Instance)
		if item:IsA("Animator") then
			task.defer(item.Destroy, item)
		end
	end
	humanoid.ChildAdded:Connect(check)
	for _, item in humanoid:GetChildren() do
		check(item)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(stopAnimating)
	if player.Character then
		task.spawn(stopAnimating, player.Character)
	end
end

function PoseService.init(self)
	-- an empty script by this name keeps Roblox from adding its own
	local animate = Instance.new("LocalScript")
	animate.Name = "Animate"
	animate.Parent = StarterPlayer:WaitForChild("StarterCharacterScripts")
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	CollectionService:GetInstanceAddedSignal("Gun"):Connect(setupGun)
	for _, tool in CollectionService:GetTagged("Gun") do
		setupGun(tool)
	end
	self.networker = Networker.server.new("PoseService", self, { self.look, self.crouch })
	CharacterPose.start()
end

return PoseService
