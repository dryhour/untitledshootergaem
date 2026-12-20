local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")
local CmdrService = require(Services:WaitForChild("CmdrService"))
local PunishService = require(Services:WaitForChild("PunishService"))

return function(context, userId: number): string
	if CmdrService.isGranted(context.Executor) then
		return "Only the game's own admins can unban: it reaches beyond this server."
	end
	return PunishService:unban(userId)
end
