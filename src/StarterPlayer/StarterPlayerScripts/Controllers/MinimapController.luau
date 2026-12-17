-- Passes what MinimapService says our side can see on to the Minimap screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Minimap = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Minimap"))

local MinimapController = {}

-- Called by MinimapService.
function MinimapController.seen(_self, allies: { any }, enemies: { any }, bomb: Vector3?)
	Minimap.set(allies, enemies, bomb)
end

function MinimapController.init(self)
	Networker.client.new("MinimapService", self)
end

return MinimapController
