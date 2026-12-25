-- Sees who lands on the map's cars (Shared/Cars) and tells every client, so that they all see it bounce. Enough landings in a row
-- on one set off its horn, and then not again for a while.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Cars)
local CurrentMap = require(Shared.CurrentMap)
local byInstance = require(Shared.Utils.byInstance)
local Roster = require(script.Parent.Parent.Modules.Roster)

type Count = { row: number, last: number, rests: number } -- landings in a row, when the last was, and until when they don't count

local CarService = {}

function CarService.init(_self)
	local remote = Instance.new("RemoteEvent")
	remote.Name = Cars.Remote
	remote.Parent = ReplicatedStorage

	local map: Instance? = nil
	local cars: { Cars.Car } = {}
	local counts: { [string]: Count } = {}
	local falls: { [Model]: Cars.Fall } = byInstance()

	-- Whether this landing sets off the horn.
	local function honks(name: string): boolean
		local now = os.clock()
		local count = counts[name] or { row = 0, last = 0, rests = 0 }
		counts[name] = count
		if now < count.rests then
			return false
		end
		count.row = if now - count.last > Cars.Gap then 1 else count.row + 1
		count.last = now
		if count.row < Cars.InARow then
			return false
		end
		count.row = 0
		count.rests = now + Cars.Honks[#Cars.Honks] + Cars.Cooldown
		return true
	end

	RunService.Heartbeat:Connect(function()
		if CurrentMap.get() ~= map then
			map = CurrentMap.get()
			cars, counts = Cars.all(), {}
		end
		if #cars == 0 then
			return
		end
		for _, who in Roster.all() do
			local character = who.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not root or not humanoid or humanoid.Health <= 0 or root:GetAttribute("Flying") then
				continue
			end
			local fall = falls[character]
			if not fall then
				fall = { speed = 0 }
				falls[character] = fall
			end
			local car, at, hard = Cars.landed(fall, cars, humanoid, root)
			if car then
				remote:FireAllClients(car.name, at, hard, who.UserId, honks(car.name))
			end
		end
	end)
end

return CarService
