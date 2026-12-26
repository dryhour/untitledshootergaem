-- Coffin, Graverobber's cheap ability: a wall of grave dirt with a coffin, bones and skulls in it, that comes up out of the
-- floor. It stops people, bullets, grenades and sight as the map's own walls do, until enemies have shot it to pieces or
-- something blows up beside it.
-- Here is only an unseen block, among the map's walls so that everything takes it for one; every screen draws the wall over it
-- (CoffinController, by the tag CoffinWall).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aim = require(Shared.AbilityAim)
local Config = require(Shared.AbilityConfig).Coffin
local CurrentMap = require(Shared.CurrentMap)

local GrenadeService = require(script.Parent.Parent:WaitForChild("Services").GrenadeService)
local AgentAbilities = require(script.Parent.AgentAbilities)

local TAG = "CoffinWall"
local DIRT = Color3.fromRGB(86, 64, 46)
local MAX_ORIGIN_DISTANCE = 8
local ROOM = 1.3 -- studs round someone the wall keeps clear of

local CoffinWall = {}

local kit: any
local walls: { [BasePart]: any } = {} -- and whose each is
local count = 0

-- Whether anyone stands where the wall is or goes.
local function occupied(frame: CFrame, size: Vector3): boolean
	for _, target in AgentAbilities.bodies() do
		local at = frame:PointToObjectSpace(target.root.Position)
		if math.abs(at.X) < size.X / 2 + ROOM and math.abs(at.Z) < size.Z / 2 + ROOM and at.Y > -2 and at.Y < size.Y + 2 then
			return true
		end
	end
	return false
end

-- It is gone: in pieces, or (its owner has left) down into the ground again.
local function drop(body: BasePart, how: string)
	if walls[body] == nil then
		return
	end
	walls[body] = nil
	kit.devices[body] = nil
	kit.networker:fireAll("fx", how, body.CFrame, body.Size)
	body:Destroy()
end

AgentAbilities.handlers.Coffin = function(phase: string, cast: AgentAbilities.Cast)
	if phase ~= "use" or not cast.ready() then
		return
	end
	local origin, direction = cast.a, cast.b
	if
		typeof(origin) ~= "Vector3"
		or typeof(direction) ~= "Vector3"
		or not (math.abs(direction.Magnitude - 1) < 0.01)
		or not ((origin - cast.head.Position).Magnitude < MAX_ORIGIN_DISTANCE)
	then
		return
	end
	local frame, size = Aim.coffinSpot(origin, direction, cast.root.CFrame.LookVector)
	if not frame or occupied(frame, size) then
		return
	end
	local player = cast.player
	cast.spend(nil)
	local body: BasePart
	body = kit.device(player, frame * CFrame.new(0, size.Y / 2, 0), size, DIRT, Config.Health, function()
		drop(body, "coffinBreak")
	end)
	body.Name = "CoffinWall"
	body.Material = Enum.Material.Ground
	body.Transparency = 1
	body.CanQuery = false
	body:SetAttribute("RisenAt", workspace:GetServerTimeNow())
	local seen = kit.devices[body]
	if seen then
		seen.sees = false
	end
	walls[body] = player
	count += 1
	body:SetAttribute("MapId", `coffin{count}`)
	local map = CurrentMap.get()
	local home = map and map:FindFirstChild("Walls")
	if home then
		body.Parent = home
	end
	CollectionService:AddTag(body, TAG)
	-- in the way once it is halfway up, and nobody is left where it stands
	task.spawn(function()
		task.wait(Config.Rise / 2)
		while walls[body] ~= nil and occupied(frame, size) do
			task.wait(0.1)
		end
		if walls[body] ~= nil then
			body.CanCollide, body.CanQuery = true, true
		end
	end)
end

-- Something blew up at `position` (GrenadeService).
local function blasted(position: Vector3)
	for body in walls do
		local at, half = body.CFrame:PointToObjectSpace(position), body.Size / 2
		if (at - at:Max(-half):Min(half)).Magnitude <= Config.Blast then
			task.defer(drop, body, "coffinBreak") -- (whoever was behind it has been safe from this one)
		end
	end
end

-- For the minimap (AbilityService.markers): each as a line as wide as it is.
function CoffinWall.mapMarks(list: { any })
	for body, owner in walls do
		local half = body.CFrame.RightVector * body.Size.X / 2
		table.insert(list, { id = body:GetAttribute("MapId"), kind = "Coffin", owner = owner, position = body.Position, points = { body.Position - half, body.Position + half } })
	end
end

-- A new round: all of them go.
function CoffinWall.reset()
	for body in walls do
		body:Destroy()
	end
	table.clear(walls)
end

function CoffinWall.forget(who: any)
	for body, owner in table.clone(walls) do
		if owner == who then
			drop(body, "coffinSink")
		end
	end
end

function CoffinWall.init(given: any)
	kit = given
	GrenadeService.blasted = blasted
end

return CoffinWall
