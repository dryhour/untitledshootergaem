-- Starts every service in the Services folder.
-- The main menu place has no Assets or Map, so the game's services would error there. Only the menu's own run.
local MENU_PLACE = 90881652790568
local MENU_MODULES = { DataService = true, QueueService = true, MarketService = true, CharacterService = true }
local services = {}
for _, module in script.Parent:WaitForChild("Services"):GetChildren() do
	if game.PlaceId ~= MENU_PLACE or MENU_MODULES[module.Name] then
		table.insert(services, require(module))
	end
end

for _, service in services do
	if service.init then
		service:init()
	end
end
