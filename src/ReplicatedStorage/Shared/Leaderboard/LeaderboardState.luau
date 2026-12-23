export type Player = {
	id: number,
	name: string,
	team: number,
	agent: string?,
	alive: boolean,
	kills: number,
	deaths: number,
	assists: number,
	credits: number?, -- only matches have them
	ping: number?, -- a bot has none
}

export type Match = {
	mode: string,
	map: string,
	round: number?,
	scores: { number },
	endsAt: number?, -- workspace:GetServerTimeNow() when the clock runs out; nil without one
}

export type Data = {
	localId: number,
	match: Match,
	players: { Player },
}

export type View = {
	localId: number,
	match: Match,
	allyScore: number,
	enemyScore: number,
	allies: { Player },
	enemies: { Player },
}

local LeaderboardState = {}
LeaderboardState.__index = LeaderboardState

local function patched(base: any, patch: any): any
	local result = table.clone(base)
	for key, value in patch do
		result[key] = value
	end
	return result
end

local function ranksHigher(a: Player, b: Player): boolean
	if a.kills ~= b.kills then
		return a.kills > b.kills
	elseif a.deaths ~= b.deaths then
		return a.deaths < b.deaths
	elseif a.assists ~= b.assists then
		return a.assists > b.assists
	end
	return a.id < b.id
end

function LeaderboardState.new(data: Data): any
	return setmetatable({ data = data, listeners = {}, notifying = false }, LeaderboardState)
end

function LeaderboardState.notify(self: any)
	if self.notifying then
		return
	end
	self.notifying = true
	task.defer(function()
		self.notifying = false
		for listener in table.clone(self.listeners) do
			listener()
		end
	end)
end

function LeaderboardState.set(self: any, patch: any)
	self.data = patched(self.data, patch)
	self:notify()
end

function LeaderboardState.updateMatch(self: any, patch: any)
	self:set({ match = patched(self.data.match, patch) })
end

function LeaderboardState.updatePlayers(self: any, change: (Player) -> any)
	local players = {}
	for index, player in self.data.players do
		local patch = change(player)
		players[index] = if patch then patched(player, patch) else player
	end
	self:set({ players = players })
end

function LeaderboardState.updatePlayer(self: any, id: number, patch: any)
	self:updatePlayers(function(player)
		return if player.id == id then patch else nil
	end)
end

function LeaderboardState.onChanged(self: any, listener: () -> ()): () -> ()
	self.listeners[listener] = true
	return function()
		self.listeners[listener] = nil
	end
end

function LeaderboardState.view(self: any): View
	local data: Data = self.data
	local allyTeam = 1
	for _, player in data.players do
		if player.id == data.localId then
			allyTeam = player.team
		end
	end
	local allies, enemies = {}, {}
	for _, player in data.players do
		table.insert(if player.team == allyTeam then allies else enemies, player)
	end
	table.sort(allies, ranksHigher)
	table.sort(enemies, ranksHigher)
	return {
		localId = data.localId,
		match = data.match,
		allyScore = data.match.scores[allyTeam],
		enemyScore = data.match.scores[3 - allyTeam],
		allies = allies,
		enemies = enemies,
	}
end

return LeaderboardState
