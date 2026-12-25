local ServerScriptService = game:GetService("ServerScriptService")

local FlyService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("FlyService"))

return function(context): string
	return FlyService:toggle(context.Executor)
end
