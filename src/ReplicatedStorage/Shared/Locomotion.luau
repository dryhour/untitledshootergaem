-- The walking and running of a body that has no Animate script of its own (bots, the kill cam's dummy): the same
-- animations players have for each direction, blended the way Roblox's Animate does it by which way the body is
-- going compared with where it faces. Standing and falling are up to whoever uses it.
type Gait = { id: string, velocity: Vector2, speed: number, track: AnimationTrack? }

local WALK = "rbxassetid://10921541949"
-- What each is made for, in studs/second: right, and forward. (The two each for left and right are for the
-- forward and the backward half.)
local SET: { [string]: { id: string, velocity: Vector2 } } = {
	walk = { id = WALK, velocity = Vector2.new(0, 6.4) },
	walkBack = { id = "rbxassetid://10358505520", velocity = Vector2.new(0, -6.4) },
	walkBackwardLeft = { id = "rbxassetid://10382771806", velocity = Vector2.new(-4.526, -4.526) },
	walkBackwardRight = { id = "rbxassetid://10382635795", velocity = Vector2.new(4.526, -4.526) },
	walkForwardLeft = { id = "rbxassetid://10404251500", velocity = Vector2.new(-4.526, 4.526) },
	walkForwardRight = { id = "rbxassetid://10404269576", velocity = Vector2.new(4.526, 4.526) },
	walkLeft = { id = "rbxassetid://10404377900", velocity = Vector2.new(-6.4, 0.0001) },
	walkLeft2 = { id = "rbxassetid://10847061332", velocity = Vector2.new(-6.4, -0.0001) },
	walkRight = { id = "rbxassetid://10404404615", velocity = Vector2.new(6.4, 0.0001) },
	walkRight2 = { id = "rbxassetid://10847107747", velocity = Vector2.new(6.4, -0.0001) },
	run = { id = "rbxassetid://10899968825", velocity = Vector2.new(0, 12.8) },
	runBack = { id = "rbxassetid://10358526981", velocity = Vector2.new(0, -12.8) },
	runBackwardLeft = { id = "rbxassetid://10382960556", velocity = Vector2.new(-9.052, -9.052) },
	runBackwardRight = { id = "rbxassetid://10382949241", velocity = Vector2.new(9.052, -9.052) },
	runForwardLeft = { id = "rbxassetid://10319903622", velocity = Vector2.new(-9.052, 9.052) },
	runForwardRight = { id = "rbxassetid://10319882993", velocity = Vector2.new(9.052, 9.052) },
	runLeft = { id = "rbxassetid://10404604071", velocity = Vector2.new(-12.8, 0.0001) },
	runLeft2 = { id = "rbxassetid://10847298457", velocity = Vector2.new(-12.8, -0.0001) },
	runRight = { id = "rbxassetid://10404627994", velocity = Vector2.new(12.8, 0.0001) },
	runRight2 = { id = "rbxassetid://10847291554", velocity = Vector2.new(12.8, -0.0001) },
}

local FADE = 0.2 -- seconds to change from one to another
local INTERVAL = 0.1 -- between changes at least: bots' are sent to everyone
local ANGLE_WEIGHT = 2 -- how much direction counts against speed
local TINY = 0.0001

local Locomotion = {}
Locomotion.__index = Locomotion

-- `walkAhead`: going straight on it walks, however fast, rather than runs.
function Locomotion.new(animator: Animator, humanoid: Humanoid, walkAhead: boolean?): any
	local gaits: { [string]: Gait } = {}
	for name, entry in SET do
		local animation = Instance.new("Animation")
		animation.AnimationId = if walkAhead and name == "run" then WALK else entry.id
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if ok and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Movement
			gaits[name] = { id = entry.id, velocity = entry.velocity, speed = entry.velocity.Magnitude, track = track }
		end
	end
	return setmetatable({
		gaits = gaits,
		scale = if humanoid.AutomaticScalingEnabled then math.max(humanoid.HipHeight / 2, 0.1) else 1, -- long legs take fewer steps
		playing = false,
		direction = Vector2.yAxis,
		speed = 0,
		at = 0,
	}, Locomotion)
end

local function signedAngle(a: Vector2, b: Vector2): number
	return -math.atan2(a.X * b.Y - a.Y * b.X, a.X * b.X + a.Y * b.Y)
end

-- How much of `one` there should be at `direction` and `speed`, with `two` as the alternative: 1 to 0.
local function share(direction: Vector2, speed: number, one: Gait, two: Gait): number
	local average = 0.5 * (one.speed + two.speed)
	local x, y = (speed - one.speed) / average, ANGLE_WEIGHT * signedAngle(one.velocity, direction)
	local toX, toY = (two.speed - one.speed) / average, ANGLE_WEIGHT * signedAngle(one.velocity, two.velocity)
	return math.clamp(1 - (x * toX + y * toY) / (TINY + toX * toX + toY * toY), 0, 1)
end

-- Every frame that it is moving: `velocity` in the world, for a body facing along `facing`.
function Locomotion.update(self: any, velocity: Vector3, facing: Vector3)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local ahead = Vector3.new(facing.X, 0, facing.Z)
	local speed = flat.Magnitude
	local direction: Vector2 = self.direction
	if speed > 0.1 and ahead.Magnitude > 1e-3 then
		local way, look = flat.Unit, ahead.Unit
		local forward = way:Dot(look)
		if forward <= 0 and forward > -0.05 then
			forward = TINY -- straight to the side: the forward half's
		end
		direction = Vector2.new(look.X * way.Z - look.Z * way.X, forward)
	end
	local now = os.clock()
	local changed = (direction - self.direction).Magnitude > 0.08 or math.abs(speed - self.speed) > 0.75
	if self.playing and (now - self.at < INTERVAL or not changed) then
		return
	end
	self.direction, self.speed, self.at = direction, speed, now

	local gaits: { [string]: Gait } = self.gaits
	speed /= self.scale
	-- only the ones for the same quarter it is going in
	local near: { [string]: Gait } = {}
	for name, gait in gaits do
		if direction.X * gait.velocity.X >= 0 and direction.Y * gait.velocity.Y >= 0 then
			near[name] = gait
		end
	end
	local shares: { [string]: number } = {}
	local sum = 0
	for name, gait in near do
		local least = 1
		for other, against in near do
			if other ~= name then
				least = math.min(least, share(direction, speed, gait, against))
			end
		end
		shares[name] = least
		sum += least
	end
	local kept, made = 0, Vector2.zero
	for name, amount in shares do
		if sum > 0 and amount / sum > 0.1 then
			kept += amount
			made += gaits[name].velocity * amount
		else
			shares[name] = nil
		end
	end
	if kept <= 0 then
		return
	end
	local rate = speed / math.max((made / kept).Magnitude, 0.1)
	-- one that starts joins in step with those already going
	local phase = 0
	for _, gait in gaits do
		local track = gait.track :: AnimationTrack
		if track.IsPlaying and track.Length > 0 then
			phase = track.TimePosition / track.Length
			break
		end
	end
	for name, gait in gaits do
		local track = gait.track :: AnimationTrack
		local amount = shares[name]
		if amount then
			local weight = math.max(amount / kept, TINY)
			if track.IsPlaying then
				track:AdjustWeight(weight, FADE)
			else
				track:Play(FADE, weight)
				track.TimePosition = phase * track.Length
			end
			track:AdjustSpeed(rate)
		elseif track.IsPlaying then
			track:Stop(FADE)
		end
	end
	self.playing = true
end

function Locomotion.stop(self: any)
	if not self.playing then
		return
	end
	self.playing = false
	for _, gait in self.gaits :: { [string]: Gait } do
		(gait.track :: AnimationTrack):Stop(FADE)
	end
end

return Locomotion
