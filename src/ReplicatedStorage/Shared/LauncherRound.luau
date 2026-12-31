-- The small grenade a gun with a Launcher in GunConfig (the Kastet) fires instead of a bullet: how it flies until it hits
-- something, and what it looks like. The server (GunService) and every screen run the same steps, so the one you see
-- ends where the blast is. It stops at whatever stops a bullet.
local RunService = game:GetService("RunService")

local Shared = script.Parent
local Ballistics = require(Shared:WaitForChild("Ballistics"))

local STEP = 1 / 60
local LIFE = 5 -- seconds it flies at most
local CLEAR = 0.3 -- studs off what it hit, so that the blast isn't inside it
local LEAD = 0.25 -- seconds the one on screen takes from the muzzle to the line it really flies along
local STAYS = 0.25 -- seconds it stays on screen where it hit, until the server's blast is there

local OLIVE, DARK, GOLD = Color3.fromRGB(74, 82, 56), Color3.fromRGB(38, 40, 38), Color3.fromRGB(176, 142, 62)

local LauncherRound = {}

-- How it flies, in GunConfig: Speed (studs/second) and Gravity (studs/second/second)
export type Launcher = { Speed: number, Gravity: number }
export type State = { position: Vector3, velocity: Vector3, gravity: number, age: number, waiting: number }

function LauncherRound.start(origin: Vector3, direction: Vector3, launcher: Launcher): State
	return { position = origin, velocity = direction * launcher.Speed, gravity = launcher.Gravity, age = 0, waiting = 0 }
end

-- Flies it on by `dt`. Returns whether it is over, with what it hit and where it goes off if it hit something.
function LauncherRound.step(state: State, dt: number, ignore: { Instance }): (boolean, RaycastResult?, Vector3?)
	state.waiting = math.min(state.waiting + dt, 0.25)
	while state.waiting >= STEP do
		state.waiting -= STEP
		state.age += STEP
		state.velocity -= Vector3.yAxis * state.gravity * STEP
		local move = state.velocity * STEP
		local hit = Ballistics.cast(state.position, move.Unit, move.Magnitude, ignore)
		if hit then
			state.position = hit.Position + hit.Normal * CLEAR
			return true, hit, state.position
		end
		state.position += move
		if state.age > LIFE then
			return true, nil, nil
		end
	end
	return false, nil, nil
end

-- Which way to point it so that it comes down on something `way` from here (bots).
function LauncherRound.aimAt(way: Vector3, launcher: Launcher): Vector3
	local time = way.Magnitude / launcher.Speed
	if time < 1e-3 then
		return Vector3.zAxis
	end
	return (way / time + Vector3.yAxis * 0.5 * launcher.Gravity * time).Unit
end

local function piece(model: Model, shape: Enum.PartType, size: Vector3, back: number, color: Color3, material: Enum.Material): BasePart
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	-- (a cylinder lies along its X)
	part.CFrame = CFrame.new(0, 0, back) * CFrame.Angles(0, math.pi / 2, 0)
	part.Parent = model
	return part
end

-- One of them, nose along -Z: an olive body with a dark band and a brass nose, and a thin trail of smoke.
function LauncherRound.build(): Model
	local model = Instance.new("Model")
	model.Name = "LauncherRound"
	local body = piece(model, Enum.PartType.Cylinder, Vector3.new(0.42, 0.26, 0.26), 0, OLIVE, Enum.Material.Metal)
	piece(model, Enum.PartType.Cylinder, Vector3.new(0.07, 0.28, 0.28), 0.12, DARK, Enum.Material.Metal)
	piece(model, Enum.PartType.Ball, Vector3.one * 0.25, -0.21, GOLD, Enum.Material.Metal)
	model.PrimaryPart = body
	body.PivotOffset = CFrame.Angles(0, -math.pi / 2, 0)

	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 0.08, 0), Vector3.new(0, -0.08, 0)
	top.Parent, bottom.Parent = body, body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(190, 188, 182))
	trail.LightInfluence = 1
	trail.Lifetime = 0.35
	trail.Transparency = NumberSequence.new(0.55, 1)
	trail.WidthScale = NumberSequence.new(1, 2.6)
	trail.Parent = body
	return model
end

-- Client: shows one flying, out of the gun's muzzle at `from` if that is known.
function LauncherRound.show(origin: Vector3, velocity: Vector3, gravity: number, from: Vector3?, ignore: { Instance })
	local state: State = { position = origin, velocity = velocity, gravity = gravity, age = 0, waiting = 0 }
	local aside = if from then from - origin else Vector3.zero -- how far off its line it starts
	local model = LauncherRound.build()
	model:PivotTo(CFrame.lookAlong(origin + aside, velocity))
	model.Parent = workspace
	local flown = 0
	local flying: RBXScriptConnection
	flying = RunService.RenderStepped:Connect(function(dt)
		flown += dt
		local over, hit = LauncherRound.step(state, dt, ignore)
		local left = 1 - math.clamp(flown / LEAD, 0, 1)
		-- between two steps it is a little further on already
		local at = if over then state.position else state.position + state.velocity * state.waiting
		model:PivotTo(CFrame.lookAlong(at + aside * left * left, state.velocity))
		if over then
			flying:Disconnect()
			task.delay(if hit then STAYS else 0, model.Destroy, model)
		end
	end)
end

return LauncherRound
