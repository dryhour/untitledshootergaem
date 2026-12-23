local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local LoadoutService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("LoadoutService"))
local Held = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Held"))

return function(context, gun: string, players: { Player }?): string
	local given, without = {}, {}
	for _, player in players or { context.Executor } do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local tool = if humanoid and humanoid.Health > 0 then LoadoutService:give(player, gun) else nil
		if tool then
			Held.equip(player, tool)
		end
		table.insert(if tool then given else without, player.Name)
	end
	local lines = {}
	if #given > 0 then
		table.insert(lines, `{table.concat(given, ", ")}: {gun}`)
	end
	if #without > 0 then
		table.insert(lines, `{table.concat(without, ", ")}: couldn't get it (they have to be alive)`)
	end
	return table.concat(lines, "\n")
end
