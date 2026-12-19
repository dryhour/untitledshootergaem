-- Passes what MinimapService says our side can see on to the Minimap screen, and what CoverController
-- breaks, so the map shows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Minimap = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Minimap"))
local CoverController = require(script.Parent.CoverController)

local MinimapController = {}

-- Called by MinimapService.
function MinimapController.seen(_self, allies: { any }, enemies: { any }, bomb: Vector3?, abilities: { any }?)
	Minimap.set(allies, enemies, bomb, abilities or {})
end

function MinimapController.init(self)
	Networker.client.new("MinimapService", self)
	CoverController:onChanged(Minimap.cover)
end

return MinimapController
