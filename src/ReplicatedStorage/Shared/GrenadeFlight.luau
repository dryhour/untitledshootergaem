-- How a thrown grenade flies, bounces and comes to rest. Server and clients run the same steps, so
-- the grenade you see and the place it goes off agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))
local CoverBreak = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CoverBreak"))
local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))
local GadgetLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GadgetLooks"))

local RADIUS = 0.5
local SKIN = 0.02 -- kept off surfaces, or the next cast would start inside them

local GrenadeFlight = {}

GrenadeFlight.STEP = 1 / 60

-- gravity: what it falls at, without one workspace.Gravity (dropped weapons)
export type State = { position: Vector3, velocity: Vector3, resting: boolean, gravity: number? }

-- What a grenade bounces off: the map and the ground, not people.
function GrenadeFlight.params(): RaycastParams
	local solid: { Instance } = { workspace.Terrain }
	local map = CurrentMap.get()
	for _, name in { "Floor", "Walls", "Cover", "Ramps", "TeamWalls" } do
		local folder = map and map:FindFirstChild(name)
		if folder then
			table.insert(solid, folder)
		end
	end
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		table.insert(solid, baseplate)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = solid
	params.RespectCanCollide = true
	return params
end

-- The start of a throw.
function GrenadeFlight.launch(head: Vector3, direction: Vector3, carried: Vector3, params: RaycastParams, lob: boolean?): State
	-- out in front of the head, unless a wall is closer than that
	local wall = CoverBreak.raycast(head, direction * 2.5, params)
	return {
		position = head + direction * (if wall then math.max(wall.Distance - 0.6, 0) else 2),
		velocity = if lob
			then direction * Config.LobSpeed + Vector3.yAxis * Config.LobLift + carried
			else direction * Config.ThrowSpeed + Vector3.yAxis * Config.ThrowLift + carried,
		resting = false,
		gravity = Config.Gravity,
	}
end

-- Moves the grenade on by one STEP. Returns how hard it hit something, if it bounced.
function GrenadeFlight.step(state: State, params: RaycastParams): number?
	if state.resting then
		-- what it sits on can be blown away
		if CoverBreak.raycast(state.position, Vector3.new(0, -RADIUS - 0.2, 0), params) then
			return nil
		end
		state.resting = false
	end

	state.velocity += Vector3.new(0, -(state.gravity or workspace.Gravity) * GrenadeFlight.STEP, 0)
	local move = state.velocity * GrenadeFlight.STEP
	local hit = CoverBreak.spherecast(state.position, RADIUS, move, params)
	if not hit then
		state.position += move
		return nil
	end

	local normal = hit.Normal
	state.position += move.Unit * hit.Distance + normal * SKIN
	local into = -state.velocity:Dot(normal)
	if into <= 0 then
		return nil
	end
	local along = state.velocity + normal * into
	local onGround = normal.Y > 0.7
	local rebound = into * Config.Bounce
	-- the ground takes much more of its speed than a wall does, so it doesn't roll on
	along *= if onGround then Config.Friction else 0.8
	if onGround and rebound < Config.RestSpeed then
		state.velocity = Vector3.zero
		state.resting = true
	else
		state.velocity = along + normal * rebound
	end
	return into
end

local HEIGHT = 1.1 -- studs, of the grenade in the world
local SMOKE_COLOR = Color3.fromRGB(175, 180, 190)

-- A grenade's parts, ready to weld or anchor: the smoke's or the flashbang's own model (see GadgetLooks), or
-- Assets.Models.Grenade, with a grey body for a smoke without one. The first is its body, called Handle.
function GrenadeFlight.parts(smoke: boolean, flash: boolean?): { BasePart }
	local own = if smoke then GadgetLooks.model("Smoke") elseif flash then GadgetLooks.model("Flashbang") else nil
	if own then
		own.Name = "Handle"
		return { own }
	end
	local model = ReplicatedStorage.Assets.Models.Grenade:Clone()
	model:ScaleTo(model:GetScale() * HEIGHT / model:GetExtentsSize().Y)
	local parts: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = false
			item.Massless = true
			table.insert(parts, item)
		end
	end
	-- the body is the widest of them
	table.sort(parts, function(a, b)
		return a.Size.X * a.Size.Z > b.Size.X * b.Size.Z
	end)
	for index, part in parts do
		part.Name = if index == 1 then "Handle" else "Fitting"
		if smoke and index == 1 then
			part.Color = SMOKE_COLOR
		end
		part.Parent = nil
	end
	model:Destroy()
	return parts
end

return GrenadeFlight
