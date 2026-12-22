local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))
local SkinService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("SkinService"))

return function(_context, players: { Player }, name: string): string
	local names = {}
	for id, wrap in Skins.Wraps do
		if wrap.Name == name then
			for _, player in players do
				SkinService:force(player, id)
				table.insert(names, player.Name)
			end
		end
	end
	return `{table.concat(names, ", ")}: {name}`
end
