local ServerScriptService = game:GetService("ServerScriptService")

local AbilityService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("AbilityService"))

return function(context, on: boolean): string
	AbilityService:setFree(context.Executor, on)
	return if on then "Abilities are free: no charges or cooldowns." else "Abilities count again."
end
