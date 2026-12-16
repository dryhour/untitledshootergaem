-- Tells every client when a body dies and how hard it was knocked. The fall itself, and the gun dropping
-- out of the hand, happen on each client (DeathController), so they are smooth. Here the body just stops.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Ragdoll = require(ReplicatedStorage:WaitForChild("Shared").Utils.Ragdoll)

local DeathService = {}

local dead: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Call as soon as a humanoid is out of health; `part` and `knock` are what a shot hit and the velocity
-- it gives. A second call for the same body does nothing.
function DeathService.die(self, character: Model, part: BasePart?, knock: Vector3?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if dead[character] or not root then
		return
	end
	dead[character] = true
	local velocity = root.AssemblyLinearVelocity
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.CollisionGroup = Ragdoll.CollisionGroup -- out of the way of people and bullets
		end
	end
	self.networker:fireAll("died", character, velocity, part and part.Name, knock)
end

-- Gets a character, player or not, ready to die that way.
function DeathService.prepare(self, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		humanoid.BreakJointsOnDeath = false
		humanoid.Died:Once(function()
			self:die(character) -- falls, resets and anything else that isn't a shot
		end)
	end
end

function DeathService.init(self)
	self.networker = Networker.server.new("DeathService", self, {})
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			self:prepare(character)
		end)
		if player.Character then
			task.spawn(self.prepare, self, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return DeathService
