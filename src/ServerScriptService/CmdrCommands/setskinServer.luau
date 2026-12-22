local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))
local SkinService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("SkinService"))

return function(_context, players: { Player }, name: string, conditionName: string): string
	local names = {}
	local condition = 1
	for id, each in Skins.Conditions do
		if each.Name == conditionName then
			condition = id
		end
	end
	for id, wrap in Skins.Wraps do
		if wrap.Name == name then
			for _, player in players do
				SkinService:force(player, id, condition)
				table.insert(names, player.Name)
			end
		end
	end
	return `{table.concat(names, ", ")}: {conditionName} {name}`
end
