local LeaderboardState = require(script.Parent.LeaderboardState)

local TICK = 1.5
local ROUND_TIME = 100
local KILL_REWARD = 75
local ROUND_REWARD = 800
local MAX_CREDITS = 3800

local LeaderboardMock = {}

local function row(id, name, team, agent, alive, kills, deaths, assists, credits, ping): LeaderboardState.Player
	return {
		id = id,
		name = name,
		team = team,
		agent = agent,
		alive = alive,
		kills = kills,
		deaths = deaths,
		assists = assists,
		credits = credits,
		ping = ping,
	}
end

local function roundEnd(): number
	return workspace:GetServerTimeNow() + ROUND_TIME
end

function LeaderboardMock.new(localName: string): any
	return LeaderboardState.new({
		localId = 1,
		match = { mode = "Mock Match", map = "Test Map", round = 8, scores = { 4, 3 }, endsAt = roundEnd() },
		players = {
			row(1, localName, 1, "Fragger1", true, 11, 6, 3, 1450, 32),
			row(2, "Quillon", 1, "Fragger2", true, 14, 5, 2, 2100, 48),
			row(3, "mossbyte", 1, "Scanner1", false, 6, 7, 9, 650, 71),
			row(4, "Tarrow", 1, "Smokes1", true, 8, 6, 7, 1200, 24),
			row(5, "pineveil", 1, "Anchor1", false, 4, 8, 4, 375, 164),
			row(6, "Vexley", 2, "Fragger1", true, 13, 7, 1, 1825, 55),
			row(7, "nullhare", 2, "Anchor1", false, 9, 9, 3, 900, 41),
			row(8, "Oskarine", 2, "Fragger2", true, 7, 8, 5, 1100, 93),
			row(9, "dunewick", 2, "Scanner1", false, 2, 10, 8, 225, 138),
			row(10, "Halberry", 2, "Smokes1", true, 5, 9, 6, 1575, 18),
		},
	})
end

local function living(state: any, team: number): { LeaderboardState.Player }
	local list = {}
	for _, player in state.data.players do
		if player.team == team and player.alive then
			table.insert(list, player)
		end
	end
	return list
end

local function nextRound(state: any, winner: number)
	local match = state.data.match
	local scores = table.clone(match.scores)
	scores[winner] += 1
	state:updateMatch({ scores = scores, round = match.round + 1, endsAt = roundEnd() })
	state:updatePlayers(function(player)
		return { alive = true, credits = math.min(player.credits + ROUND_REWARD, MAX_CREDITS) }
	end)
end

local function playKill(state: any, rng: Random)
	local team = rng:NextInteger(1, 2)
	local killers, victims = living(state, team), living(state, 3 - team)
	local killer = killers[rng:NextInteger(1, #killers)]
	local victim = victims[rng:NextInteger(1, #victims)]
	state:updatePlayers(function(player)
		if player.id == killer.id then
			return {
				kills = player.kills + 1,
				credits = math.min(player.credits + KILL_REWARD, MAX_CREDITS),
			}
		elseif player.id == victim.id then
			return { deaths = player.deaths + 1, alive = false }
		end
		return nil
	end)
	if #victims == 1 then
		nextRound(state, team)
	end
end

function LeaderboardMock.run(state: any): () -> ()
	local rng = Random.new()
	local thread = task.spawn(function()
		while true do
			task.wait(TICK)
			playKill(state, rng)
			state:updatePlayers(function(player)
				return { ping = math.clamp(player.ping + rng:NextInteger(-4, 4), 8, 220) }
			end)
			if workspace:GetServerTimeNow() >= state.data.match.endsAt then
				nextRound(state, rng:NextInteger(1, 2))
			end
		end
	end)
	return function()
		task.cancel(thread)
	end
end

return LeaderboardMock
