-- How far off the aim bullets go. The client works it out to draw its shot at once and the server does the same
-- sums to check it (Modules/SpreadCheck), so this is the only place they are written down.
local Shared = script.Parent
local Movement = require(Shared:WaitForChild("MovementConfig"))

local GunSpread = {}

export type Stance = {
	aim: number, -- how far into aiming down the sights, 0 to 1
	speed: number, -- along the ground, studs/second
	landed: number, -- seconds since last off the ground (0 in the air)
	bloom: number, -- shots fired in this spray so far, 0 for a new one
	crouched: boolean,
}

-- Half the angle of the cone bullets go into, in degrees.
function GunSpread.amount(cfg: any, stance: Stance): number
	local aim = stance.aim
	local spread = cfg.HipSpread + (cfg.AimSpread - cfg.HipSpread) * aim
	-- stopping (or counter-strafing) gets accuracy back before you are fully still
	-- Aiming slows you below the hip-fire allowance, so it is judged against the aimed speed
	local free = Movement.RunSpeed * Movement.AccurateSpeed
	free += (Movement.AimAccurateSpeed - free) * aim
	local full = Movement.RunSpeed + (cfg.AimWalkSpeed - Movement.RunSpeed) * aim
	local moving = (stance.speed - free) / math.max(full - free, 1)
	local aimed = if cfg.Scope then 1 else 0.5
	spread += cfg.MoveSpread * math.clamp(moving, 0, 1) * (1 - (1 - aimed) * aim)
	spread += cfg.JumpSpread * math.clamp(1 - stance.landed / cfg.LandRecoverTime, 0, 1)
	spread += math.min(stance.bloom * cfg.HipBloomPerShot, cfg.HipBloomMax) * (1 - aim)
	if stance.crouched then
		spread *= Movement.CrouchSpread
	end
	return spread
end

-- How far into aiming (0 to 1) `dt` seconds on from `from`.
function GunSpread.aiming(from: number, aiming: boolean, dt: number, cfg: any): number
	return from + ((if aiming then 1 else 0) - from) * (1 - math.exp(-dt * 4 / cfg.AimTime))
end

-- Which way a bullet goes, somewhere in the cone around `aim`. It looks random, but the same four values always
-- give the same way: `seed` is the player's (their SpreadSeed attribute) and `shot` counts up by one with every shot.
function GunSpread.direction(aim: Vector3, spread: number, seed: number, shot: number): Vector3
	local rng = Random.new((seed * 1000003 + shot * 7919) % 2 ^ 31)
	local radius = math.tan(math.rad(spread)) * math.sqrt(rng:NextNumber())
	local angle = rng:NextNumber() * math.pi * 2
	local frame = CFrame.lookAlong(Vector3.zero, aim, if math.abs(aim.Y) > 0.999 then Vector3.xAxis else Vector3.yAxis)
	return (aim + frame.RightVector * math.cos(angle) * radius + frame.UpVector * math.sin(angle) * radius).Unit
end

return GunSpread
