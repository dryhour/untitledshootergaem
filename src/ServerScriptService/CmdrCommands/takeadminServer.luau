local ServerScriptService = game:GetService("ServerScriptService")

local CmdrService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("CmdrService"))

return function(context, player: Player): string
	if CmdrService.isGranted(context.Executor) then
		return "Only the game's own admins can take access."
	end
	if not CmdrService.isGranted(player) then
		return if player:GetAttribute("Admin") == true
			then `{player.Name} is one of the game's own admins: that can't be taken here.`
			else `{player.Name} wasn't given access.`
	end
	CmdrService.revoke(player)
	return `{player.Name} can't use commands any more.`
end
