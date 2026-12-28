-- What the menu makes of the matches the game wrote down (its HistoryService): the agent someone plays most, and their last
-- match. `modes` is what is saved: { [mode] = { totals, matches = { newest first } } }.
local Agents = require(script.Parent:WaitForChild("Agents")) :: any

-- The matches say an agent's name; these had another one before.
local ids: { [string]: string } = {
	Dude = "Striker1",
	Cameraman = "Fragger1",
	["Burning Guy"] = "Fragger2",
	Reze = "Anchor1",
	Lady = "Scanner1",
	Puffo = "Smokes1",
}
for id, agent in Agents.All do
	ids[agent.Name] = id
end

local CareerStats = {}

-- The id in Agents of a name in the matches, or nil.
function CareerStats.agent(name: string?): string?
	return if name then ids[name] else nil
end

-- { agent (their id), matches, wins, kills, deaths } of each one played in the matches that are kept, the most first.
function CareerStats.agents(modes: any): { any }
	local by: { [string]: any } = {}
	local list = {}
	for _, mode in modes do
		for _, match in mode.matches or {} do
			local id = match.agent and ids[match.agent]
			if not id then
				continue -- (a gun game has none)
			end
			local own = by[id]
			if not own then
				own = { agent = id, matches = 0, wins = 0, kills = 0, deaths = 0 }
				by[id] = own
				table.insert(list, own)
			end
			own.matches += 1
			own.wins += if match.result == "win" then 1 else 0
			own.kills += match.kills or 0
			own.deaths += match.deaths or 0
		end
	end
	table.sort(list, function(a, b)
		if a.matches ~= b.matches then
			return a.matches > b.matches
		end
		return if a.kills ~= b.kills then a.kills > b.kills else a.agent < b.agent
	end)
	return list
end

-- The one played most, or nil.
function CareerStats.most(modes: any): any
	return CareerStats.agents(modes)[1]
end

function CareerStats.last(modes: any): any
	local latest: any = nil
	for _, mode in modes do
		local match = mode.matches and mode.matches[1]
		if match and (not latest or match.at > latest.at) then
			latest = match
		end
	end
	return latest
end

return CareerStats
