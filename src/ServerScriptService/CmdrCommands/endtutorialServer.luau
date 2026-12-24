local ServerScriptService = game:GetService("ServerScriptService")

local TutorialService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("TutorialService"))

return function(context, players: { Player }?): string
	local lines = {}
	for _, player in players or { context.Executor } do
		table.insert(lines, `{player.Name}: {if TutorialService:leave(player) then "left the tutorial" else "wasn't in it"}`)
	end
	return table.concat(lines, "\n")
end
