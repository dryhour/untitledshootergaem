-- How a drone walks: across the floor at a speed, up small steps, down slopes and off edges under gravity,
-- and jumping. AbilityService moves the real drone with this; its pilot's camera (AbilityController) runs
-- the same steps ahead of it, so it answers the keys at once.
local DroneWalk = {}

export type State = { position: Vector3, fall: number, grounded: boolean }

local HALF = 0.3 -- its middle is this far above the floor
local RADIUS = 0.7 -- how close it gets to a wall
local STEP = 0.45 -- the highest lip it walks up
local CLING = 0.6 -- walking down, how far it stays stuck to the floor below

DroneWalk.HALF = HALF

function DroneWalk.new(position: Vector3): State
	return { position = position, fall = 0, grounded = false }
end

-- Along the floor: stops at walls, sliding along them.
local function across(state: State, step: Vector3, params: RaycastParams)
	local lift = Vector3.yAxis * (RADIUS - HALF + STEP) -- the sphere's bottom clears small lips
	for _ = 1, 2 do
		if step.Magnitude < 1e-4 then
			return
		end
		local hit = workspace:Spherecast(state.position + lift, RADIUS, step, params)
		if not hit then
			state.position += step
			return
		end
		local moved = math.max(hit.Distance - 0.05, 0)
		state.position += step.Unit * moved
		local rest = step - step.Unit * moved
		local normal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		if normal.Magnitude < 1e-3 then
			return
		end
		normal = normal.Unit
		step = rest - normal * rest:Dot(normal) -- the rest of the way, along the wall
	end
end

-- One step of `dt` seconds, `move` (flat, at most 1 long) the way they want to go.
function DroneWalk.step(state: State, move: Vector3, speed: number, gravity: number, dt: number, params: RaycastParams)
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude > 1 then
		flat = flat.Unit
	end
	across(state, flat * speed * dt, params)
	state.fall -= gravity * dt
	local drop = state.fall * dt
	if state.fall > 0 then
		-- going up: a ceiling stops it
		local above = workspace:Raycast(state.position, Vector3.yAxis * (drop + HALF), params)
		if above then
			state.fall = 0
			drop = math.max(above.Distance - HALF - 0.05, 0)
		end
		state.position += Vector3.yAxis * drop
		state.grounded = false
		return
	end
	local reach = 1 + HALF + math.max(-drop, 0) + (if state.grounded then CLING else 0)
	local below = workspace:Raycast(state.position + Vector3.yAxis, Vector3.yAxis * -reach, params)
	if below and below.Normal.Y > 0.5 then
		state.position = Vector3.new(state.position.X, below.Position.Y + HALF, state.position.Z)
		state.fall = 0
		state.grounded = true
	else
		state.position += Vector3.yAxis * drop
		state.grounded = false
	end
end

-- A ghost (AbilityConfig.Experience) always heads forward: its heading comes round to `want` (both flat), late and slowly.
-- Returns the new heading and how fast it is turning now.
function DroneWalk.haunt(heading: Vector3, turning: number, want: Vector3, info: { Turn: number, Lag: number }, dt: number): (Vector3, number)
	local angle = math.atan2(heading:Cross(want).Y, heading:Dot(want))
	local wish = math.clamp(angle * 4, -info.Turn, info.Turn)
	turning += (wish - turning) * math.min(dt * info.Lag, 1)
	return CFrame.Angles(0, turning * dt, 0):VectorToWorldSpace(heading), turning
end

-- One step of a ghost's: on along `heading`, floating. `up`: how far up it looks (-1 to 1), which takes it higher
-- (AbilityConfig.Experience). state.fall is how fast it is rising.
local FALL = 16 -- studs a second at most, down from higher than it can climb
local LEVEL = 0.08 -- looking up less than this is looking ahead
type Floats = { Hover: number, Rise: number, Climb: number, Sink: number, Eyes: number }
function DroneWalk.float(state: State, heading: Vector3, speed: number, up: number, info: Floats, dt: number, params: RaycastParams)
	local tall = info.Eyes - HALF + 0.5 -- from its middle here to the top of its head
	local down = workspace:Raycast(state.position + Vector3.yAxis, Vector3.yAxis * -60, params)
	local height = if down then state.position.Y - HALF - down.Position.Y else info.Rise -- (over nothing it stays as high)
	local step = heading * speed * dt
	-- its head meets something it could go under: it waits there while it sinks
	local duck = false
	if height > 0.05 then
		local head = workspace:Spherecast(state.position + Vector3.yAxis * (tall - 0.4), 0.4, step + heading * 0.6, params)
		if head and not workspace:Spherecast(state.position + Vector3.yAxis * (RADIUS - HALF + STEP), RADIUS, step + heading * 0.6, params) then
			duck = true
			step = Vector3.zero
		end
	end
	across(state, step, params)
	local wish
	if duck then
		wish = -FALL * 1.5
	elseif height < info.Hover then
		wish = (info.Hover - height) * 10 + math.max(up, 0) * info.Climb
	elseif up > LEVEL or height > info.Rise then
		wish = math.clamp((info.Rise - height) * 6, -FALL, math.max(up, 0) * info.Climb)
	else
		wish = -math.min(info.Sink + math.max(-up, 0) * info.Climb, (height - info.Hover) * 6)
	end
	state.fall += (wish - state.fall) * math.min(dt * (if duck then 30 else 10), 1)
	local rise = state.fall * dt
	local above = workspace:Raycast(state.position, Vector3.yAxis * (tall + math.max(rise, 0)), params)
	if above then
		rise = math.min(rise, above.Distance - tall)
		state.fall = math.min(state.fall, 0)
	end
	local to = state.position.Y + rise
	-- never into the floor (there may be another under it by now)
	local floor = workspace:Raycast(state.position + Vector3.yAxis, Vector3.yAxis * -(1 + HALF + math.max(-rise, 0)), params)
	if floor and floor.Normal.Y > 0.5 then
		to = math.max(to, floor.Position.Y + HALF)
	end
	state.position = Vector3.new(state.position.X, to, state.position.Z)
	state.grounded = false
end

-- A jump, if it is on the floor. Whether it jumped.
function DroneWalk.jump(state: State, speed: number): boolean
	if not state.grounded then
		return false
	end
	state.fall = speed
	state.grounded = false
	return true
end

return DroneWalk
