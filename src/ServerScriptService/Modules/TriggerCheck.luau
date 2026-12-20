-- Every shot has to come from a pull of the trigger. GunController says when it is pulled and let go, over the same
-- remote as the shots, so a pull always arrives before its shots: one with no pull was never lag, but a script
-- firing the remote by itself.
local CheatFlags = require(script.Parent.CheatFlags)

local MOST_PULLS = 20 -- a second: more than anyone can click

type Pull = {
	id: number,
	down: boolean,
	at: number, -- os.clock() when it was pulled
	fired: number, -- shots from it so far
	second: number, -- when the second we are counting pulls in began
	pulls: number, -- pulls in it
}
local pulls: { [Player]: Pull } = {}

local TriggerCheck = {}

local function pullOf(player: Player): Pull
	local pull = pulls[player]
	if not pull then
		pull = { id = 0, down = false, at = 0, fired = 0, second = 0, pulls = 0 }
		pulls[player] = pull
	end
	return pull
end

-- The trigger was pulled (down) or let go. `id` goes up with every pull.
function TriggerCheck.trigger(player: Player, down: any, id: any)
	if type(down) ~= "boolean" or type(id) ~= "number" or id ~= id then
		return
	end
	local pull = pullOf(player)
	if not down then
		if id == pull.id then
			pull.down = false
		end
		return
	end
	local now = os.clock()
	if now - pull.second >= 1 then
		pull.second, pull.pulls = now, 0
	end
	pull.pulls += 1
	if pull.pulls > MOST_PULLS then
		CheatFlags.count(player, "too many pulls")
		return
	end
	if id > pull.id then
		pull.id, pull.down, pull.at, pull.fired = id, true, now, 0
	end
end

-- A shot that says it belongs to pull `id`. Returns which shot of the pull it is and when that was pulled, or nil
-- if there was no such pull.
function TriggerCheck.shot(player: Player, cfg: any, id: any): (number?, number)
	local pull = pullOf(player)
	local real = id == pull.id and pull.id > 0
	if real then
		if cfg.Burst then -- a burst finishes by itself after letting go, and each pull gives just one
			real = pull.fired < cfg.Burst
		else
			real = pull.down
		end
	end
	if not real then
		return nil, 0
	end
	pull.fired += 1
	return pull.fired, pull.at
end

function TriggerCheck.forget(player: Player)
	pulls[player] = nil
end

return TriggerCheck
