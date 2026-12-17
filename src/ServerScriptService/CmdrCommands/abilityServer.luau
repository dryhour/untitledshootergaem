local ServerScriptService = game:GetService("ServerScriptService")

local AbilityService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("AbilityService"))

return function(context, key: string, name: string): string
	AbilityService:setAbility(context.Executor, key, name)
	AbilityService:setFree(context.Executor, true)
	return `{key} is now {name}. Free until "freeabilities false".`
end
