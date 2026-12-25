-- Client: how whatever we hold in first person moves with us: trailing behind the mouse, bobbing as we
-- walk, leaning into strafes, bouncing from jumps and landings, and coming up when drawn. Standing still it is still too, so
-- that it needn't be posed again each frame (ViewmodelController); BREATH makes it breathe, and gives that up.
-- The springs are set in GunConfig (Springs); throwables use the ones in its Base.
local Look = require(script.Parent:WaitForChild("Look"))
local Movement = require(script.Parent:WaitForChild("MovementConfig"))
local Springs = require(script.Parent:WaitForChild("Utils"):WaitForChild("Springs"))

local BREATH = 0 -- how much it rises and falls while we do nothing (it used to be 1)
local LANDING_SPEED = 8 -- studs per second of falling, from which landing jolts it
-- How hard jumping and landing set it bouncing, per second: studs down, degrees of tipping, degrees of roll
local JUMP_BOUNCE = Vector3.new(-1.8, -85, 50)
local LAND_BOUNCE = Vector3.new(-3, -120, 60) -- from a long fall
local JUMP_SPEED = 12 -- studs per second upward, all of a sudden, that counts as a jump

local ViewmodelMotion = {}
ViewmodelMotion.__index = ViewmodelMotion

-- Make one each time something is drawn. `s` is a Springs table from GunConfig.
function ViewmodelMotion.new(s: any): any
	local equip = Springs.new(0, s.Equip.Speed, s.Equip.Damping) -- 0 lowered, 1 up
	equip.target = 1
	return setmetatable({
		sway = Springs.new(Vector2.zero, s.Sway.Speed, s.Sway.Damping), -- (degrees)
		move = Springs.new(Vector3.zero, s.Move.Speed, s.Move.Damping), -- our speed, -1 to 1 each way
		jump = Springs.new(Vector3.zero, s.Jump.Speed, s.Jump.Damping), -- bouncing (studs up, degrees: pitch, roll)
		walk = Springs.new(0, s.Walk.Speed, s.Walk.Damping),
		equip = equip,
		bobTime = 0,
		fallSpeed = nil, -- last frame's, to notice jumping and landing
		jumpSide = 1, -- which way it rolls; the other way each jump
	}, ViewmodelMotion)
end

-- Every frame. `root` is our root part and `aim` how far we are onto the sights (0 to 1), where it
-- holds still. Returns how far it is still lowered from being drawn, and then how it moves; put what
-- is held at camera * its place * lowered * moved.
function ViewmodelMotion.step(self: any, dt: number, root: BasePart?, aim: number): (CFrame, CFrame)
	local mouse = Look.mouse() / (math.max(dt, 0.001) * 60) -- per 60th of a second, whatever the frame rate
	self.sway.target = Vector2.new(math.clamp(mouse.X, -40, 40), math.clamp(mouse.Y, -40, 40)) * 0.07
	local speed, moving = 0, Vector3.zero
	if root then
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		speed = flat.Magnitude
		local right = workspace.CurrentCamera.CFrame.RightVector
		moving = Vector3.new(flat:Dot(right), v.Y, flat:Dot(Vector3.yAxis:Cross(right))) / Movement.RunSpeed
		local fallSpeed = self.fallSpeed or -v.Y
		-- landing drops it, harder after a longer fall
		if fallSpeed > LANDING_SPEED and v.Y > -1 then
			local hit = math.min(fallSpeed / 40, 1)
			self.jump:kick(LAND_BOUNCE * Vector3.new(1, 1, -self.jumpSide) * hit)
		end
		-- jumping leaves it behind for a moment, and it bounces back up (bhopping does both at once)
		if v.Y > JUMP_SPEED and v.Y + fallSpeed > JUMP_SPEED * 0.6 then
			self.jumpSide = -self.jumpSide
			self.jump:kick(JUMP_BOUNCE * Vector3.new(1, 1, self.jumpSide))
		end
		self.fallSpeed = -v.Y
	end
	self.move.target = Vector3.new(math.clamp(moving.X, -1, 1), math.clamp(moving.Y, -1, 1), math.clamp(moving.Z, -1, 1))
	self.walk.target = math.clamp(speed / Movement.RunSpeed, 0, 1)
	self.bobTime += dt * speed * 0.55

	local now = os.clock()
	local loose = 1 - aim -- still on the sights, or they would drift off where the bullets go
	local sway, move = self.sway:step(dt), self.move:step(dt)
	local bounce = self.jump:step(dt) * (1 - 0.8 * aim)
	local bob = self.walk:step(dt) * loose
	local moved = CFrame.new(math.sin(self.bobTime) * 0.035 * bob, math.abs(math.cos(self.bobTime)) * -0.03 * bob, 0)
		* CFrame.Angles(math.rad(-sway.Y * loose), math.rad(-sway.X * loose), math.rad(-sway.X * 0.6 * loose))
		-- breathing
		* CFrame.new(0, math.sin(now * 1.7) * 0.006 * loose * BREATH, 0)
		* CFrame.Angles(math.rad(math.sin(now * 0.85) * 0.3 * loose * BREATH), math.rad(math.cos(now * 0.6) * 0.25 * loose * BREATH), 0)
		-- lagging behind our own movement, and leaning into a strafe
		* CFrame.new(move * Vector3.new(-0.05, -0.08, -0.04) * loose)
		* CFrame.Angles(math.rad(-move.Y * 3 * loose), 0, math.rad(-move.X * 4 * loose))
		-- bouncing from jumps and landings
		* CFrame.new(0, bounce.X, 0)
		* CFrame.Angles(math.rad(bounce.Y), 0, math.rad(bounce.Z))

	local down = 1 - self.equip:step(dt)
	local lowered = CFrame.new(0, -0.55 * down, 0) * CFrame.Angles(math.rad(-28 * down), 0, 0)
	return lowered, moved
end

return ViewmodelMotion
