-- The parked cars of a map (Nuked Town's trucks): landing on one makes it bounce on its springs, and enough landings in a row set
-- off its horn. CarService counts them, CarController moves the car and makes the noise. Only what is seen of it moves: what
-- we stand on stays where it is.
-- A car is a mesh in the map's Look named ...TruckChassis, with anything else of the same name up to there (its Tilt, its Racks).
-- What stops players and bullets is the unseen parts in Walls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared:WaitForChild("CurrentMap"))
local MovementSimulation = require(Shared:WaitForChild("MovementSimulation"))

local BODY = "Chassis"
local SIDE, UNDER, OVER = 1, 1.5, 1.2 -- studs our feet can be beside its edge, and under and over its top, to have landed on it
local LEAST = 0.35 -- times a jump's speed: coming down slower than this is no landing

local Cars = {
	Remote = "CarBounce", -- from CarService: the car's name, where on it, how hard, whose landing it was, and whether it honks

	InARow = 5, -- landings on one car, by anyone, that set off its horn
	Gap = 2.5, -- seconds between them at most
	Honks = { 0, 0.45, 0.9, 1.7, 2.15, 2.6 }, -- seconds after that
	Cooldown = 20, -- seconds after the last honk before landings count again; it still bounces
}

export type Car = { name: string, body: BasePart, looks: { BasePart }, solid: { BasePart } }

-- A car by its name, as far as it is there: far away parts of the map aren't on every client.
function Cars.get(name: string): Car?
	local map = CurrentMap.get()
	local look = map and map:FindFirstChild("Look")
	local body = look and look:FindFirstChild(name .. BODY)
	if not map or not look or not body or not body:IsA("BasePart") then
		return nil
	end
	local looks, solid = {}, {}
	for _, part in look:GetChildren() do
		if part:IsA("BasePart") and part.Name:sub(1, #name) == name then
			table.insert(looks, part)
		end
	end
	local walls = map:FindFirstChild("Walls")
	for _, part in if walls then walls:GetChildren() else {} do
		if part:IsA("BasePart") and part.Name == "Prop" then
			local at, half = body.CFrame:PointToObjectSpace(part.Position), body.Size / 2
			if math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z then
				table.insert(solid, part)
			end
		end
	end
	return { name = name, body = body, looks = looks, solid = solid }
end

-- Every car of the map that is there.
function Cars.all(): { Car }
	local map = CurrentMap.get()
	local look = map and map:FindFirstChild("Look")
	local list = {}
	for _, part in if look then look:GetChildren() else {} do
		local name = part.Name:match("^(.*Truck)" .. BODY .. "$")
		local car = name and Cars.get(name)
		if car then
			table.insert(list, car)
		end
	end
	return list
end

-- What is kept of how someone falls, from one look to the next.
export type Fall = { speed: number }

-- To be called every frame: the car they landed on since the last time, where on it (from its middle, as it faces) and how hard
-- (1: a jump on the flat).
function Cars.landed(fall: Fall, cars: { Car }, humanoid: Humanoid, root: BasePart): (Car?, Vector3, number)
	local down = -root.AssemblyLinearVelocity.Y
	if down > 1 then
		fall.speed = math.max(fall.speed, down)
		return nil, Vector3.zero, 0
	end
	local hard = fall.speed / MovementSimulation.jumpSpeed()
	fall.speed = 0
	if hard < LEAST then
		return nil, Vector3.zero, 0
	end
	local feet = root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight)
	for _, car in cars do
		for _, part in car.solid do
			local at, half = part.CFrame:PointToObjectSpace(feet), part.Size / 2
			local over = at.Y - half.Y
			if math.abs(at.X) < half.X + SIDE and math.abs(at.Z) < half.Z + SIDE and over > -UNDER and over < OVER then
				return car, car.body.CFrame:PointToObjectSpace(feet), math.min(hard, 2)
			end
		end
	end
	return nil, Vector3.zero, 0
end

return Cars
