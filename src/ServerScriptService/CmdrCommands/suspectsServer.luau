local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local CheatFlags = require(ServerScriptService:WaitForChild("Modules"):WaitForChild("CheatFlags"))
local CheatWatchService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("CheatWatchService"))

return function(_context): string
	local lines = {}
	for _, player in Players:GetPlayers() do
		for _, line in CheatFlags.describe(player) do
			table.insert(lines, line)
		end
		local reactions = CheatWatchService:describe(player)
		if reactions then
			table.insert(lines, "  " .. reactions)
		end
	end
	return table.concat(lines, "\n")
end
