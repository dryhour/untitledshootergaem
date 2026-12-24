local ServerScriptService = game:GetService("ServerScriptService")

local TutorialService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("TutorialService"))

return function(context, players: { Player }?): string
	local lines = {}
	for _, player in players or { context.Executor } do
		local problem = TutorialService:enter(player)
		table.insert(lines, `{player.Name}: {problem or "off to the tutorial"}`)
	end
	return table.concat(lines, "\n")
end
