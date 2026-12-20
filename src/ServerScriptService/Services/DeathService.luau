-- Tells every client when a body dies and how hard it was knocked. The fall itself, and the gun dropping
-- out of the hand, happen on each client (DeathController), so they are smooth. Here the body just stops.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Ragdoll = require(ReplicatedStorage:WaitForChild("Shared").Utils.Ragdoll)
local Bodies = require(ReplicatedStorage:WaitForChild("Shared").Bodies)

local KillFeedService = require(script.Parent.KillFeedService)
local Roster = require(script.Parent.Parent.Modules.Roster)
local byInstance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("byInstance"))

local DeathService = {
	onDie = nil :: ((Model) -> ())?, -- InventoryService
}

export type Blown = { limbs: { string }, from: Vector3, speed: number }

local dead: { [Model]: boolean } = byInstance()

-- Call as soon as a humanoid is out of health; `part` and `knock` are what a shot hit and the velocity
-- it gives. A second call for the same body does nothing. `blown` names limbs an explosion takes off,
-- and where it went off. `kill` says who did it, for the kill feed.
function DeathService.die(self, character: Model, part: BasePart?, knock: Vector3?, blown: Blown?, kill: KillFeedService.Kill?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if dead[character] or not root then
		return
	end
	dead[character] = true
	if self.onDie then
		self.onDie(character) -- InventoryService: their gun falls to the ground
	end
	local player = Roster.fromCharacter(character)
	local backpack = player and player:FindFirstChildOfClass("Backpack")
	if backpack then
		backpack:ClearAllChildren() -- nothing left to take out (onDie dropped the gun in hand first)
	end
	local velocity = root.AssemblyLinearVelocity
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.CollisionGroup = Ragdoll.CollisionGroup -- out of the way of people and bullets
		end
	end
	-- by id (Shared/Bodies); a dummy, nobody's, is sent itself
	self.networker:fireAll("died", Bodies.idOfBody(character) or character, velocity, part and part.Name, knock, blown)
	KillFeedService:report(character, kill)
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
	Roster.onAdded(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return DeathService
