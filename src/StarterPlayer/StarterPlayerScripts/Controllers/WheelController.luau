-- Turns the wheels of what drives (the Dropcam, a drone) as far as it has moved, on every screen. The server tags each
-- wheel and holds it with an "Axle" weld (GadgetLooks.axle); only that weld is turned here, by the distance rolled.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GadgetLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GadgetLooks"))

local JUMP = 6 -- studs in one frame: put somewhere else, not driven
local CATCH_UP = 18 -- how quickly a wheel turns through what it has still to roll: movement comes from the server in steps

type Wheel = { weld: Weld, host: BasePart, rest: CFrame, radius: number, last: Vector3, left: number, angle: number }
local wheels: { [BasePart]: Wheel } = {}

local WheelController = {}

local function begin(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local weld = part:WaitForChild("Axle", 5) :: Weld?
	local host = weld and weld.Part0
	if weld and host and part.Parent then
		wheels[part] = {
			weld = weld,
			host = host,
			rest = weld.C0,
			radius = math.max(part.Size.Y, part.Size.Z, 0.1) / 2,
			last = host.Position,
			left = 0,
			angle = 0,
		}
	end
end

local function update(dt: number)
	for part, wheel in wheels do
		if not part.Parent or not wheel.host.Parent then
			wheels[part] = nil
			continue
		end
		local at = wheel.host.Position
		local moved = (at - wheel.last) * Vector3.new(1, 0, 1)
		wheel.last = at
		local far = moved.Magnitude
		if far < JUMP then
			-- backwards when it backs up; sideways counts as forwards
			local back = moved:Dot(wheel.host.CFrame.LookVector) < -0.3 * far
			wheel.left += if back then -far else far
		end
		if math.abs(wheel.left) < 1e-3 then
			continue
		end
		local roll = wheel.left * math.min(dt * CATCH_UP, 1)
		wheel.left -= roll
		wheel.angle = (wheel.angle - roll / wheel.radius) % (2 * math.pi)
		wheel.weld.C0 = CFrame.new(wheel.rest.Position) * CFrame.Angles(wheel.angle, 0, 0) * wheel.rest.Rotation
	end
end

function WheelController.start(_self)
	CollectionService:GetInstanceAddedSignal(GadgetLooks.WHEEL):Connect(begin)
	CollectionService:GetInstanceRemovedSignal(GadgetLooks.WHEEL):Connect(function(part)
		wheels[part :: BasePart] = nil
	end)
	for _, part in CollectionService:GetTagged(GadgetLooks.WHEEL) do
		task.spawn(begin, part)
	end
	RunService.PreRender:Connect(update)
end

return WheelController
