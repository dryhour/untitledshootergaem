-- Starts every controller: all the init()s first, then all the start()s.
local controllers = {}
for _, module in script.Parent:WaitForChild("Controllers"):GetChildren() do
	table.insert(controllers, require(module))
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
