-- Starts every controller: all the init()s first, then all the start()s.
-- The main menu place has no Assets or Map, so the game's controllers would error there. Only the menu's own run.
local MENU_PLACE = 90881652790568
local MENU_MODULES = { InterfaceController = true, CmdrController = true, AnnounceController = true, BlinkController = true }

-- phones and tablets are held sideways, whichever way round (the project sets it for StarterGui too, from the start)
local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local controllers = {}
for _, module in script.Parent:WaitForChild("Controllers"):GetChildren() do
	if game.PlaceId ~= MENU_PLACE or MENU_MODULES[module.Name] then
		table.insert(controllers, require(module))
	end
end

for _, controller in controllers do
	if controller.init then
		controller:init()
	end
end
-- Each start() runs on its own thread, so one that waits on something can't hold up the rest.
for _, controller in controllers do
	if controller.start then
		task.spawn(controller.start, controller)
	end
end
