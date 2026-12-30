-- In Studio's test mode (FLAGS.ABILITY_TEST_MODE): a group of dummies that stand still, in rows before wherever each player spawns
-- and turned to them. When the player spawns again somewhere else, so does their group. They have no armor, and come back a
-- moment after they die like all dummies (DummyService, which starts this; the ones all over the map are its own).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)

local HOW_MANY = 12
local COLUMNS = 4 -- side by side in a row
local ROWS = 3
local SPACE = 6 -- studs between them
local NEAREST = 15 -- studs from the player to the first row
local WAYS = 16 -- directions that are tried; the one with the most room is taken, and what doesn't fit goes to the next best
local SAME_FLOOR = 3 -- studs higher or lower that they may stand
local WATCH = 10 -- seconds after spawning in which the player may still be put somewhere else (SpawnService)
local MOVED = 40 -- studs at once: put somewhere else, not walked

local StillDummies = {}

local groups: { [Player]: Folder } = {}

local function remove(player: Player)
	local group = groups[player]
	groups[player] = nil
	if group then
		group:Destroy()
	end
end

-- The floor at `at` (or a little over or under it), if someone can stand there and be seen from `eye`.
local function room(at: Vector3, eye: Vector3, rays: RaycastParams, boxes: OverlapParams): Vector3?
	local hit = workspace:Raycast(at + Vector3.yAxis * (SAME_FLOOR + 1), Vector3.yAxis * -(SAME_FLOOR * 2 + 1), rays)
	if not hit or hit.Normal.Y < 0.95 then
		return nil
	end
	local feet = hit.Position
	if workspace:Raycast(eye, feet + Vector3.yAxis * 3 - eye, rays) then
		return nil
	end
	if #workspace:GetPartBoundsInBox(CFrame.new(feet + Vector3.yAxis * 3.3), Vector3.new(4, 5, 4), boxes) > 0 then
		return nil
	end
	return feet
end

-- Where the group of someone standing at `from` (their feet) goes.
function StillDummies.places(map: Instance, from: Vector3): { Vector3 }
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances = { map }
	rays.RespectCanCollide = true
	local boxes = OverlapParams.new()
	boxes.FilterType = Enum.RaycastFilterType.Include
	boxes.FilterDescendantsInstances = { map }
	boxes.RespectCanCollide = true
	local eye = from + Vector3.yAxis * 5
	local ways: { { Vector3 } } = {}
	for way = 1, WAYS do
		local facing = CFrame.new(from) * CFrame.Angles(0, way / WAYS * math.pi * 2, 0)
		local fits = {}
		for row = 0, ROWS - 1 do
			for column = 0, COLUMNS - 1 do
				local at = facing * Vector3.new((column - (COLUMNS - 1) / 2) * SPACE, 0, -NEAREST - row * SPACE)
				table.insert(fits, room(at, eye, rays, boxes))
			end
		end
		ways[way] = fits
	end
	table.sort(ways, function(a, b)
		return #a > #b
	end)
	local places: { Vector3 } = {}
	for _, fits in ways do
		for _, feet in fits do
			local free = #places < HOW_MANY
			for _, taken in places do
				free = free and (taken - feet).Magnitude > SPACE - 1
			end
			if free then
				table.insert(places, feet)
			end
		end
	end
	return places
end

local function place(player: Player, from: Vector3)
	remove(player)
	local map = CurrentMap.get()
	local stored = ServerStorage:FindFirstChild("Dummies")
	local source = stored and stored:FindFirstChildWhichIsA("Model")
	if not map or not source then
		return -- (DummyService says so)
	end
	local box, size = source:GetBoundingBox()
	local lift = source:GetPivot().Position.Y - (box.Position.Y - size.Y / 2) + 0.05 -- from its feet to its pivot
	local group = Instance.new("Folder")
	group.Name = "StillDummies"
	groups[player] = group
	for index, feet in StillDummies.places(map, from) do
		local dummy = source:Clone()
		dummy.Name = `Still Dummy {index}`
		dummy:SetAttribute("DummyReady", nil)
		dummy:SetAttribute("WalkTo", nil)
		dummy:SetAttribute("Armored", nil)
		dummy:AddTag("Dummy")
		dummy:PivotTo(CFrame.lookAt(feet, Vector3.new(from.X, feet.Y, from.Z)) + Vector3.yAxis * lift)
		dummy.Parent = group
	end
	group.Parent = workspace
end

local function spawned(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local last: Vector3? = nil
	local finish = os.clock() + WATCH
	while root and os.clock() < finish do
		task.wait(0.25)
		if player.Character ~= character or not root:IsDescendantOf(workspace) or not FLAGS.testing() then
			return
		end
		local at = root.Position
		if not last or (at - last).Magnitude > MOVED then
			place(player, at - Vector3.yAxis * 3)
		end
		last = at
	end
end

function StillDummies.init()
	local function add(player: Player)
		player.CharacterAdded:Connect(function(character)
			spawned(player, character)
		end)
		if player.Character then
			task.spawn(spawned, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(remove)
	for _, player in Players:GetPlayers() do
		add(player)
	end
	Shared.FLAGS:GetAttributeChangedSignal("ABILITY_TEST_MODE"):Connect(function() -- (it can be changed while we play)
		for _, player in Players:GetPlayers() do
			if not FLAGS.testing() then
				remove(player)
			elseif player.Character and not groups[player] then
				task.spawn(spawned, player, player.Character)
			end
		end
	end)
end

return StillDummies
