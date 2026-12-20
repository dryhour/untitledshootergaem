local ServerScriptService = game:GetService("ServerScriptService")

local CmdrService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("CmdrService"))

return function(context, player: Player): string
	if CmdrService.isGranted(context.Executor) then
		return "Only the game's own admins can give access."
	end
	if player:GetAttribute("Admin") == true then
		return `{player.Name} can already use commands.`
	end
	CmdrService.grant(player)
	return `{player.Name} can use commands until they leave this server ("takeadmin" to stop it sooner).`
end
