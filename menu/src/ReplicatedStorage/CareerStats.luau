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

-- { agent (their id), matches, wins, kills, deaths } of the one played most, in the matches that are kept, or nil.
function CareerStats.most(modes: any): any
	local by: { [string]: any } = {}
	local best: any = nil
	for _, mode in modes do
		for _, match in mode.matches or {} do
			local id = match.agent and ids[match.agent]
			if not id then
				continue -- (a gun game has none)
			end
			local own = by[id] or { agent = id, matches = 0, wins = 0, kills = 0, deaths = 0 }
			by[id] = own
			own.matches += 1
			own.wins += if match.result == "win" then 1 else 0
			own.kills += match.kills or 0
			own.deaths += match.deaths or 0
		end
	end
	for _, own in by do
		if not best or own.matches > best.matches or own.matches == best.matches and own.kills > best.kills then
			best = own
		end
	end
	return best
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
