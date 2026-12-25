local ServerScriptService = game:GetService("ServerScriptService")

local RestartService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("RestartService"))

return function(_context): string
	return RestartService:restart()
end
