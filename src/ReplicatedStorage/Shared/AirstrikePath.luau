-- Where an Airstrike's jet and its bombs are at any moment. The server (AgentAbilities) moves what is shot at along
-- this, unseen by clients, and every screen (AirstrikeController) flies its own jet on it, so only the start has to be sent.
-- The jet comes down out of the sky in a shallow swoop, is lowest over the target, and climbs away again: slowly until its bombs are away, then as fast as it goes.
local Config = require(script.Parent:WaitForChild("AbilityConfig")).Airstrike

local AirstrikePath = {}

-- What bullets hit: the jet's body and the inner half of its wings
AirstrikePath.HitSize = Vector3.new(6.5, 4.4, 15.5) * Config.Scale

export type Run = {
	target: Vector3, -- the marked spot, on the floor
	way: Vector3, -- flat, the way it flies
	low: number, -- how high it is over the target
	starts: number, -- workspace:GetServerTimeNow() it comes into being, Approach studs short
	many: boolean?, -- one of a lot of them (AgentAbilities.finale): no warning of its own, and quieter
	silent: boolean?, -- its engine isn't heard at all: the others' are enough
	empty: boolean?, -- it only flies over: no bombs
	rate: number?, -- times as fast as an Airstrike, bombs and all (none: 1): seconds here are then that much shorter
}

-- Shot down: from where (going at `speed`), and where it hits the ground, `seconds` later (or something on the way there, after `ends`).
export type Fall = { from: Vector3, way: Vector3, distance: number, ground: number, starts: number, seconds: number, turn: number, ends: number, speed: number }

AirstrikePath.Arrive = Config.Approach / Config.Slow -- seconds from the start until it is over the target
AirstrikePath.Release = AirstrikePath.Arrive - Config.Lead -- and until the first bomb leaves it
AirstrikePath.Away = AirstrikePath.Release + (Config.Bombs - 1) * Config.Stagger -- the last one has, and it speeds off

-- How far it is past the target, and how fast it goes, `t` seconds after its start.
local function along(t: number): (number, number)
	local slow = Config.Slow * t - Config.Approach
	local since = t - AirstrikePath.Away
	if since <= 0 then
		return slow, Config.Slow
	end
	local gain = Config.Fast - Config.Slow
	local boost = math.min(since, Config.Boost)
	return slow + gain * boost * boost / (2 * Config.Boost) + gain * (since - boost), Config.Slow + gain * boost / Config.Boost
end

function AirstrikePath.speed(t: number): number
	return (select(2, along(t)))
end

AirstrikePath.Finish = AirstrikePath.Away
	+ Config.Boost
	+ math.max(Config.Exit - (along(AirstrikePath.Away + Config.Boost)), 0) / Config.Fast

-- The jet `t` seconds after its start, its nose along -Z.
function AirstrikePath.jet(run: Run, t: number): CFrame
	local past = along(t)
	local share = past / Config.Approach
	local flat = Vector3.new(run.target.X, 0, run.target.Z) + run.way * past
	local position = flat + Vector3.yAxis * (run.low + Config.High * share * share)
	local slope = 2 * Config.High * share / Config.Approach
	local bank = math.clamp(past / Config.Exit, 0, 1) -- it rolls away as it leaves
	bank = bank * bank * (3 - 2 * bank)
	return CFrame.lookAlong(position, run.way + Vector3.yAxis * slope) * CFrame.Angles(0, 0, math.rad(50) * bank)
end

-- Where each bomb lands, round the spot: the middle one first.
function AirstrikePath.spots(target: Vector3): { Vector3 }
	local spots = { target }
	for i = 1, Config.Bombs - 1 do
		local angle = i * math.pi * 2 / (Config.Bombs - 1) + math.pi / 4
		table.insert(spots, target + Vector3.new(math.cos(angle), 0, math.sin(angle)) * Config.Radius * 0.55)
	end
	return spots
end

-- When bomb `i` lands, seconds from the start.
function AirstrikePath.lands(i: number): number
	return AirstrikePath.Release + Config.Fall + (i - 1) * Config.Stagger
end

-- Bomb `i` on its way from the jet to `spot`.
function AirstrikePath.bomb(run: Run, i: number, spot: Vector3, t: number): CFrame
	local left = AirstrikePath.lands(i) - Config.Fall
	local from = AirstrikePath.jet(run, left).Position
	local u = math.clamp((t - left) / Config.Fall, 0, 1)
	local flat = from:Lerp(spot, u)
	local drop = (spot.Y - from.Y) * u * u
	local slope = (spot.Y - from.Y) * 2 * u
	local across = Vector3.new(spot.X - from.X, 0, spot.Z - from.Z)
	return CFrame.lookAlong(Vector3.new(flat.X, from.Y + drop, flat.Z), across + Vector3.yAxis * (slope - 0.01))
end

-- The jet `t` seconds after it was shot down: on the way it was going, rolling over and dropping.
function AirstrikePath.fall(fall: Fall, t: number): CFrame
	local u = math.clamp(t / fall.seconds, 0, 1)
	-- as fast as it was going at first, faster as it falls (or slower, if it was speeding off)
	local first = math.clamp(fall.speed * fall.seconds / fall.distance, 0, 2)
	local gone = first * u + (1 - first) * u * u
	local drop = fall.ground - fall.from.Y
	local flat = fall.from + fall.way * fall.distance * gone
	local position = Vector3.new(flat.X, fall.from.Y + drop * gone * gone, flat.Z)
	local look = fall.way * fall.distance + Vector3.yAxis * drop * 2 * gone
	return CFrame.lookAlong(position, look) * CFrame.Angles(0, 0, fall.turn * u * u)
end

return AirstrikePath
