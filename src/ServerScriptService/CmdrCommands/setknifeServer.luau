local ServerScriptService = game:GetService("ServerScriptService")

local KnifeService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("KnifeService"))

return function(_context, players: { Player }, knife: string): string
	local names = {}
	for _, player in players do
		KnifeService.force(player, knife)
		table.insert(names, player.Name)
	end
	return `{table.concat(names, ", ")}: {knife}`
end
