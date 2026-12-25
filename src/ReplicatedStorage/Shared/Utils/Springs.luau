-- Damped springs for numbers, Vector2s and Vector3s. A spring chases its target, and swings past it
-- when its damping is below 1. Each step is worked out exactly rather than in small increments, so
-- it moves the same at any frame rate and never blows up.
--
--	local spring = Springs.new(Vector3.zero, 16, 0.7)
--	spring:kick(Vector3.new(0, 0, 4)) -- a push, in units per second
--	spring.target = Vector3.zero -- where it settles
--	local value = spring:step(dt) -- every frame
local Springs = {}
Springs.__index = Springs

-- This near its target and this slow (units, and units per second), it is there: it stops, until it is kicked or its target
-- moves. By itself it would only ever get closer.
local NEAR, SLOW = 1e-4, 1e-3

local function size(of: any): number
	return if type(of) == "number" then math.abs(of) else of.Magnitude
end

-- `speed`: how fast it reacts (radians per second). `damping`: 0 swings forever, 1 settles without
-- swinging past.
function Springs.new(value: any, speed: number, damping: number): any
	return setmetatable({
		value = value,
		velocity = value * 0,
		target = value,
		speed = speed,
		damping = damping,
	}, Springs)
end

-- Adds to its velocity.
function Springs.kick(self: any, velocity: any)
	self.velocity += velocity
end

-- Puts it still at `value`.
function Springs.reset(self: any, value: any)
	self.value, self.velocity, self.target = value, value * 0, value
end

-- Moves it `dt` seconds on and returns its new value.
function Springs.step(self: any, dt: number): any
	local x, v = self.value - self.target, self.velocity
	if size(x) < NEAR and size(v) < SLOW then
		self.value, self.velocity = self.target, v * 0
		return self.value
	end
	local w, d = self.speed, self.damping
	local decay = math.exp(-d * w * dt)
	if math.abs(d - 1) < 1e-3 then
		local push = v + x * w
		x, v = (x + push * dt) * decay, (v - push * (w * dt)) * decay
	else
		local root = math.sqrt(math.abs(1 - d * d))
		local angle = w * root * dt
		local c = if d < 1 then math.cos(angle) else math.cosh(angle)
		local s = if d < 1 then math.sin(angle) else math.sinh(angle)
		x, v = (x * c + (v + x * (d * w)) * (s / (w * root))) * decay, (v * c - (x * w + v * d) * (s / root)) * decay
	end
	self.value, self.velocity = self.target + x, v
	return self.value
end

return Springs
