local ServerScriptService = game:GetService("ServerScriptService")

local DataService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("DataService"))

local MOST = 1_000_000_000 -- that anyone can have: an IntValue holds twice this

return function(context, amount: number, players: { Player }?): string
	local lines = {}
	local who: { Player } = players or { context.Executor }
	for _, player in who do
		if not DataService:skins(player) then
			table.insert(lines, `{player.Name}'s data hasn't loaded yet, try again.`)
			continue
		end
		local have = DataService:get(player, "SeigePoints")
		DataService:add(player, "SeigePoints", math.clamp(amount, 0, math.max(MOST - have, 0)))
		local saved = DataService:saveNow(player)
		table.insert(lines, `{player.Name} has {DataService:get(player, "SeigePoints")} SP{if saved then "" else " (not saved)"}.`)
	end
	return table.concat(lines, "\n")
end
