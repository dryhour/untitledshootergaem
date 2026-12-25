-- What the bots decide together (BotService): the decisions only, nothing here touches the game. How they are tuned is in
-- BotConfig.Retake, Trade and CallOff.
local Modules = script.Parent
local BotConfig = require(Modules.BotConfig)

local BotTeam = {}

export type Retake = {
	now: number,
	since: number, -- when they began to gather
	latest: number, -- when they have to go in to still have time to defuse
	alive: number, -- bots left on the team
	there: number, -- how many of them have gathered
	enemies: number, -- attackers left
	joined: boolean, -- a person on their team is already going for the bomb
}

-- The last moment a retake can go in: time to get there from `distance` studs at `speed`, to clear the place and to defuse.
function BotTeam.latestRetake(explodeAt: number, defuseTime: number, distance: number, speed: number): number
	return explodeAt - defuseTime - distance / speed - BotConfig.Retake.ClearTime
end

-- Whether the defenders stop waiting for each other and go in.
function BotTeam.goesIn(state: Retake): boolean
	return state.alive <= 1 -- nobody to wait for
		or state.enemies == 0
		or state.joined
		or state.there >= state.alive
		or state.now >= state.latest
		or state.now - state.since >= BotConfig.Retake.Wait
end

export type Push = {
	lost: number, -- attackers killed since they went in
	won: number, -- defenders killed since
	alive: number,
	enemies: number,
	left: number, -- seconds left in the round
}

-- Whether attackers going in are losing it badly enough to pull out, with the time and the people to try again.
function BotTeam.callsOff(state: Push): boolean
	local config = BotConfig.CallOff
	return state.lost - state.won >= config.Behind
		and state.alive >= config.Least
		and state.enemies >= state.alive -- with more of them left than defenders, they may as well go on
		and state.left >= config.TimeLeft
end

return BotTeam
