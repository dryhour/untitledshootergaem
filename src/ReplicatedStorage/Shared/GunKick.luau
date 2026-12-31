-- How a gun bucks in the hands when it fires, in first person: ours (GunController), whoever we watch (SpectateController) and
-- the kill cam's. It is only for the eye: where the bullets and the camera go is GunConfig's Recoil.
-- Each shot shoves the gun straight back at us, which is most of what is seen of it, and tips its muzzle up, about the wrist (a pistol) or the shoulder (one with a
-- stock), and twists it a little. Most of that snaps back at once; the rest stays for a moment, so that a spray climbs and
-- leans on the shoulder until it stops. On the sights the gun turns about them instead, and far less.
local Springs = require(script.Parent:WaitForChild("Utils"):WaitForChild("Springs"))

local GunKick = {}
GunKick.__index = GunKick

-- What one shot does on a gun whose Recoil.Kick is 1 (they are weighed in GunConfig):
--   Push = how far back (studs); Rise = how far the muzzle goes up, Yaw and Roll = the most it goes to a side (degrees)
--   Right, Lean = what it always goes to the right and turns over by, on top (degrees)
--   Speed, Damping = how fast it snaps back (Springs): under 1 it dips past where it was, as a slide slamming shut makes it
--   Ride = the share of the turning that stays for a moment (of the push: BACK), and Settle = how fast that goes
--   Stock = how far behind the hand it turns (studs): the shoulder
local Kinds = {
	Pistol = { Push = 0.12, Rise = 5.2, Yaw = 0.9, Roll = 1.3, Right = 0.2, Lean = 0.3, Speed = 19, Damping = 0.6, Ride = 0.2, Settle = 8, Stock = 0 },
	SMG = { Push = 0.113, Rise = 1.2, Yaw = 0.3, Roll = 0.8, Right = 0, Lean = 0.15, Speed = 31, Damping = 0.52, Ride = 0.22, Settle = 7, Stock = 0.75 },
	Rifle = { Push = 0.16, Rise = 1.68, Yaw = 0.3, Roll = 0.9, Right = 0.05, Lean = 0.2, Speed = 26, Damping = 0.56, Ride = 0.22, Settle = 6.5, Stock = 0.9 },
	Battle = { Push = 0.202, Rise = 2.52, Yaw = 0.45, Roll = 1.2, Right = 0.1, Lean = 0.3, Speed = 21, Damping = 0.58, Ride = 0.25, Settle = 6, Stock = 0.95 },
	LMG = { Push = 0.153, Rise = 1.12, Yaw = 0.4, Roll = 1.1, Right = 0.05, Lean = 0.25, Speed = 23, Damping = 0.5, Ride = 0.24, Settle = 5, Stock = 1 },
	Shotgun = { Push = 0.27, Rise = 4.6, Yaw = 0.6, Roll = 1.8, Right = 0.2, Lean = 0.5, Speed = 13, Damping = 0.72, Ride = 0.25, Settle = 5, Stock = 0.9 },
	Sniper = { Push = 0.273, Rise = 3.2, Yaw = 0.4, Roll = 1.3, Right = 0.2, Lean = 0.6, Speed = 11.5, Damping = 0.78, Ride = 0.3, Settle = 4.5, Stock = 1 },
} :: { [string]: { [string]: number } }

-- Which of them each gun is, and what is its own about it.
local Guns: { [string]: { [string]: any } } = {
	-- small calibres flip lightly and are back at once
	["Wolfram PP7"] = { Kind = "Pistol", Push = 0.096, Rise = 4.6, Speed = 23 }, -- tiny and snappy
	["Makarova"] = { Kind = "Pistol", Push = 0.136, Rise = 4.2, Speed = 21 }, -- blowback: straight back
	["Geist 17"] = { Kind = "Pistol", Rise = 4.4, Speed = 21, Damping = 0.68 }, -- a low bore, hardly any flip
	["Bloxxing Hi-Power"] = { Kind = "Pistol" },
	["XRK Blox-Kite"] = { Kind = "Pistol", Rise = 4.8, Speed = 21 },
	["Hawk & Little PX9109L"] = { Kind = "Pistol", Rise = 4.8 },
	["AM D151"] = { Kind = "Pistol", Roll = 1.8 },
	["Hawk & Little P226"] = { Kind = "Pistol", Rise = 5.4 }, -- a high bore
	["Bernadetta M92FS"] = { Kind = "Pistol", Rise = 4.4, Push = 0.112, Damping = 0.66 }, -- heavy and smooth
	["L35"] = { Kind = "Pistol", Rise = 5.6, Push = 0.096, Speed = 20 }, -- a long thin barrel: more flip than shove
	["Kastet (One Hand)"] = { Kind = "Pistol", Push = 0.2, Rise = 7.2, Yaw = 1.6, Roll = 2.6, Speed = 13, Damping = 0.66 }, -- a grenade launcher in one hand
	["CGS Takedown .30"] = { Kind = "Pistol", Rise = 5.8, Speed = 21, Damping = 0.52 }, -- a sharp crack
	-- .45: a slower, heavier shove
	["Charlie and Satina USP .45"] = { Kind = "Pistol", Push = 0.152, Rise = 4.8, Speed = 16.5 },
	["Klobb M1911"] = { Kind = "Pistol", Push = 0.168, Rise = 5, Speed = 16, Lean = 0.6 },
	["Singuard Arms PBX-45"] = { Kind = "Pistol", Push = 0.152, Rise = 4.8, Speed = 16.5 },
	["AceShot .45"] = { Kind = "Pistol", Push = 0.208, Rise = 7.6, Roll = 1.8, Lean = 0.8, Speed = 12.5, Damping = 0.66, Ride = 0.3 }, -- a hand cannon

	["Charlie and Satina MP-5"] = { Kind = "SMG", Rise = 0.96, Damping = 0.62 }, -- the smoothest of them
	["Charlie & Satina MP-7"] = { Kind = "SMG", Push = 0.088, Speed = 36 }, -- a fast light buzz
	["Bernadetta KPX"] = { Kind = "SMG" },
	["Charlie and Satina UMP-45 LW"] = { Kind = "SMG", Push = 0.164, Rise = 1.44, Speed = 25 }, -- .45: slower and heavier
	["Uzi"] = { Kind = "SMG", Push = 0.139, Rise = 2.2, Yaw = 0.65, Roll = 1.7, Damping = 0.44, Stock = 0 }, -- in one fist, no shoulder behind it: its heavy bolt shakes it about
	["Tecci"] = { Kind = "SMG", Push = 0.125, Rise = 4.2, Yaw = 1.6, Roll = 3, Right = 0.35, Lean = 0.6, Speed = 21, Damping = 0.46, Ride = 0.3, Settle = 6, Stock = 0 }, -- far too much for one fist: every burst drives it back and throws it about

	["C8-Tactical"] = { Kind = "Rifle" },
	["Klobb M4-A1 TACTICAL"] = { Kind = "Rifle" },
	["Klobb POLICE M4-A1"] = { Kind = "Rifle", Speed = 28, Rise = 1.84 }, -- short and light
	["E22"] = { Kind = "Rifle", Rise = 1.36, Damping = 0.62 }, -- the weight is at the back: it stays level
	["KPFD-408"] = { Kind = "Rifle", Rise = 1.52, Roll = 1.2, Speed = 24 },
	["Forge Tac SCAR L"] = { Kind = "Rifle", Push = 0.182, Speed = 23 }, -- a slower, rounder shove
	["Kalash-200"] = { Kind = "Rifle", Push = 0.194, Rise = 2.16, Yaw = 0.45, Roll = 1.5, Right = 0.22, Lean = 0.45, Speed = 23, Damping = 0.5 }, -- hard, up and to the right

	["FAL"] = { Kind = "Battle", Push = 0.23, Rise = 3.08 }, -- light for what it fires
	["Forge Tac SCAR H"] = { Kind = "Battle", Rise = 2.38, Damping = 0.64 },
	["Bernadetta LK-160"] = { Kind = "Battle" },
	["Klobb M-16-A1"] = { Kind = "Battle", Push = 0.163, Rise = 1.96, Speed = 24 }, -- a long rifle, a small round
	["Klobb XR177"] = { Kind = "Battle", Push = 0.173, Rise = 2.1, Speed = 23 },

	["M-60"] = { Kind = "LMG", Push = 0.173, Speed = 20 }, -- a slow heavy chug
	["U-100 MK II"] = { Kind = "LMG" },

	["AWPer"] = { Kind = "Sniper", Rise = 3.6 },
	["RC BALLISTA"] = { Kind = "Sniper" },
	["Forge Tac Inception"] = { Kind = "Sniper", Push = 0.26, Rise = 2.8 },
	["M-82"] = { Kind = "Sniper", Push = 0.325, Rise = 3.4, Roll = 1.8, Speed = 9.5, Damping = 0.66 }, -- .50, on a recoiling barrel

	["1887"] = { Kind = "Shotgun", Rise = 5.4, Speed = 12 }, -- light and short: it jumps
	["M1014"] = { Kind = "Shotgun", Push = 0.23, Rise = 4, Speed = 15 }, -- gas takes the edge off
	["Bloxchester 1894"] = { Kind = "Shotgun", Push = 0.162, Rise = 3.2, Roll = 1.2, Speed = 15 },
}

local WEIGH = 0.7 -- how much the gun's Recoil.Kick counts for: twice the kick isn't seen as twice the jump
local SPRAY = 0.35 -- seconds without a shot after which the next is the first again
local SETTLED = 0.72 -- and of how much of it every later shot of a spray adds: the hands are set by then
local BACK = 0.4 -- the share of the push that stays for a moment: a spray holds the gun back against us
local SWAY = 0.6 -- how far the side it goes to moves on with every shot (radians)

local rng = Random.new()

-- How hard to kick a spring of that speed and damping for it to get to 1.
local function toReach(speed: number, damping: number): number
	if damping >= 0.999 then
		return speed * math.exp(1)
	end
	local root = math.sqrt(1 - damping * damping)
	return speed * math.exp(damping / root * math.acos(damping))
end

-- One for each gun that is drawn. `kick`: its Recoil.Kick. `hand`: where the right hand is, as the gun's rear sight sees it.
function GunKick.new(gunType: string?, kick: number, hand: Vector3?): any
	local own = gunType and Guns[gunType] or { Kind = "Rifle" }
	local p = table.clone(Kinds[own.Kind])
	for key, value in own do
		p[key] = value
	end
	local at = hand or Vector3.new(0, -0.3, 0.2)
	return setmetatable({
		p = p,
		kick = kick ^ WEIGH,
		about = at + Vector3.new(0, 0, p.Stock),
		snap = Springs.new(Vector3.zero, p.Speed, p.Damping), -- degrees: up, left, over to the left
		shove = Springs.new(0, p.Speed * 1.25, math.min(p.Damping + 0.2, 0.95)), -- studs back: ahead of the muzzle's rise
		ride = Springs.new(Vector3.zero, p.Settle, 1), -- what stays for a moment
		lean = Springs.new(0, p.Settle, 1),
		shots = 0,
		since = math.huge,
	}, GunKick)
end

-- A shot has just been fired, `aim` (0 to 1) of the way up at the sights.
function GunKick.fire(self: any, aim: number)
	local p = self.p
	self.shots = if self.since > SPRAY then 1 else self.shots + 1
	self.since = 0
	local hard = self.kick * (if self.shots > 1 then SETTLED else 1)
	local up = p.Rise * rng:NextNumber(0.88, 1.12) * (1 - 0.68 * aim)
	local off = 1 - 0.9 * aim
	local side = math.sin(self.shots * SWAY + 0.4)
	local yaw = -(p.Right + p.Yaw * (side * 0.7 + rng:NextNumber(-0.4, 0.4))) * off
	local roll = -(p.Lean + p.Roll * rng:NextNumber(-0.7, 0.7)) * off
	local turn = Vector3.new(up, yaw, roll) * hard
	local push = p.Push * rng:NextNumber(0.92, 1.08) * (1 - 0.5 * aim) * hard
	self.snap:kick(turn * (1 - p.Ride) * toReach(p.Speed, p.Damping))
	self.shove:kick(push * (1 - BACK) * toReach(self.shove.speed, self.shove.damping))
	self.ride:kick(turn * p.Ride * toReach(p.Settle, 1))
	self.lean:kick(push * BACK * toReach(p.Settle, 1))
end

-- Where that has the gun `dt` seconds on, at its rear sight.
function GunKick.step(self: any, dt: number, aim: number): CFrame
	self.since += dt
	local turn = self.snap:step(dt) + self.ride:step(dt)
	local back = self.shove:step(dt) + self.lean:step(dt)
	local about = self.about * (1 - aim)
	return CFrame.new(about + Vector3.new(0, 0, back)) * CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z)) * CFrame.new(-about)
end

return GunKick
