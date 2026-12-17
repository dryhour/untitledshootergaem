-- All the UI. Each module in StarterPlayerScripts.Interface is one screen component: Interface.Game in the
-- game place, Interface.Lobby in the main menu. A component may have init() and start(), like a controller.
local MENU_PLACE = 90881652790568

local folder = script.Parent.Parent:WaitForChild("Interface")
local screens = {}
for _, module in folder:WaitForChild(if game.PlaceId == MENU_PLACE then "Lobby" else "Game"):GetChildren() do
	table.insert(screens, require(module) :: any)
end

local InterfaceController = {}

function InterfaceController.init(_self)
	for _, screen in screens do
		if screen.init then
			screen:init()
		end
	end
end

function InterfaceController.start(_self)
	for _, screen in screens do
		if screen.start then
			task.spawn(screen.start, screen)
		end
	end
end

return InterfaceController
