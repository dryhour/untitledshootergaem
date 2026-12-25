-- The map's cars (Shared/Cars) rocking on their springs when someone lands on them, and honking when CarService says so. Our own
-- landings are seen here at once; everyone else's come from the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Cars = require(Shared:WaitForChild("Cars"))

-- The springs. Each push is for an ordinary jump, in studs or radians a second.
local RATE = 2 * math.pi * 2 -- swings a second
local DAMPING = 0.17 -- 1: no swinging
local DOWN, NOD, ROLL = 5, 0.4, 0.75
local MOST = Vector3.new(0.5, 0.04, 0.08) -- studs down, radians nodding and rolling
local LOOK_EVERY = 1 -- seconds between looks at which cars there are: they come and go with streaming

-- How it is off its place, and how fast that changes: X studs up, Y nodding, Z rolling.
type Rocking = { off: Vector3, speed: Vector3, pivot: CFrame, rest: { [BasePart]: CFrame } }

local player = Players.LocalPlayer
local rocking: { [string]: Rocking } = {}

local CarController = {}

local function pose(rock: Rocking)
	local off = rock.off
	local moved = rock.pivot * CFrame.new(0, off.X, 0) * CFrame.Angles(off.Z, 0, off.Y) * rock.pivot:Inverse()
	for part, rest in rock.rest do
		part.CFrame = moved * rest
	end
end

local function bounce(name: string, at: Vector3, hard: number)
	local car = Cars.get(name)
	if not car then
		return
	end
	local rock = rocking[name]
	if not rock then
		local rest = {}
		for _, part in car.looks do
			rest[part] = part.CFrame
		end
		local half = car.body.Size / 2
		rock = { off = Vector3.zero, speed = Vector3.zero, pivot = car.body.CFrame * CFrame.new(0, -half.Y, 0), rest = rest }
		rocking[name] = rock
	end
	-- the end and the side they land on go down most
	local half = car.body.Size / 2
	local along, across = math.clamp(at.X / half.X, -1, 1), math.clamp(at.Z / half.Z, -1, 1)
	rock.speed += Vector3.new(-DOWN, -NOD * along, ROLL * across) * hard
	Audio.play("CarCreak", car.body.CFrame:PointToWorldSpace(at), { Volume = math.clamp(hard, 0.5, 1.5) })
end

local function honk(name: string)
	for _, after in Cars.Honks do
		task.delay(after, function()
			local car = Cars.get(name)
			if car then
				Audio.play("CarHorn", car.body.Position)
			end
		end)
	end
end

local function update(dt: number)
	for name, rock in rocking do
		local left = math.min(dt, 0.1)
		while left > 0 do -- in small steps, so that a slow frame doesn't throw it
			local step = math.min(left, 1 / 120)
			left -= step
			rock.speed += (-rock.off * RATE * RATE - rock.speed * 2 * DAMPING * RATE) * step
			rock.off = (rock.off + rock.speed * step):Max(-MOST):Min(MOST)
		end
		if rock.off.Magnitude < 0.002 and rock.speed.Magnitude < 0.02 then
			rock.off = Vector3.zero
			rocking[name] = nil
		end
		pose(rock)
	end
end

function CarController.start(_self)
	local remote = ReplicatedStorage:WaitForChild(Cars.Remote) :: RemoteEvent
	remote.OnClientEvent:Connect(function(name: string, at: Vector3, hard: number, userId: number, honks: boolean)
		if userId ~= player.UserId then
			bounce(name, at, hard)
		end
		if honks then
			honk(name)
		end
	end)

	local cars: { Cars.Car } = {}
	local looked = -math.huge
	local fall: Cars.Fall = { speed = 0 }
	RunService.PostSimulation:Connect(function()
		if os.clock() - looked > LOOK_EVERY and next(rocking) == nil then -- (where a car is counts while it is still)
			looked = os.clock()
			cars = Cars.all()
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if #cars == 0 or not root or not humanoid or humanoid.Health <= 0 or root:GetAttribute("Flying") then
			return
		end
		local car, at, hard = Cars.landed(fall, cars, humanoid, root)
		if car then
			bounce(car.name, at, hard)
		end
	end)
	RunService.PreRender:Connect(update)
end

return CarController
