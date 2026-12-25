local ServerScriptService = game:GetService("ServerScriptService")

local RestartService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("RestartService"))

return function(_context, map: string): string
	return RestartService:restart(map)
end
