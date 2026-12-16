-- Passes on how far up or down each player looks and whether they crouch, so everyone sees it, and fits
-- guns to the hand that holds them. The posing itself is in Shared/CharacterPose.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

function PoseService.init(self)
	CollectionService:GetInstanceAddedSignal("Gun"):Connect(setupGun)
	for _, tool in CollectionService:GetTagged("Gun") do
		setupGun(tool)
	end
	self.networker = Networker.server.new("PoseService", self, { self.look, self.crouch })
	CharacterPose.start()
end

return PoseService
