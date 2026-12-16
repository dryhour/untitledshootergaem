-- Starts every service in the Services folder.
local services = {}
for _, module in script.Parent:WaitForChild("Services"):GetChildren() do
	table.insert(services, require(module))
end

for _, service in services do
	if service.init then
		service:init()
	end
end
