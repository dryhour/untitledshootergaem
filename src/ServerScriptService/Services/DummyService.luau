-- Target dummies: anything tagged "Dummy" falls limp when it dies and comes back a moment later. One with a
-- WalkTo attribute (a Vector3) walks there and back again, over and over; the rest stand still.
-- In Studio's test mode (FLAGS.ABILITY_TEST_MODE) copies of a dummy from ServerStorage.Dummies are put around
-- the map, about half of them walking; a group that only stands is before whoever spawns (Modules/StillDummies).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrentMap = require(Shared.CurrentMap)
local FLAGS = require(Shared.FLAGS)

local DeathService = require(script.Parent.DeathService)
local StillDummies = require(script.Parent.Parent.Modules.StillDummies)

local RESPAWN_TIME = 3
local TEST_DUMMIES = 14
local WALK_SPEED = 9
local WALK = NumberRange.new(10, 26) -- how far a walking one goes
local ARMORED_EVERY = 3 -- in test mode every third dummy wears Flame Armor
local REARM_TIME = 5 -- seconds after its armor breaks before an armored dummy lights it again

local DummyService = {}

local rng = Random.new()

-- An armored dummy (its Armored attribute): Flame Armor on, taking a hit in its place like a player's, and lit again
-- a little after it breaks, until it dies.
local function wearArmor(dummy: Model, humanoid: Humanoid)
	while dummy.Parent and humanoid.Health > 0 do
		if not dummy:GetAttribute("FlameArmor") then
			dummy:SetAttribute("FlameArmor", true)
			CollectionService:AddTag(dummy, "FireArmored") -- each screen shows its flames
		end
		dummy:GetAttributeChangedSignal("FlameArmor"):Wait()
		task.wait(REARM_TIME)
	end
end

-- Back and forth between where it stands and `to`, until it dies.
local function pace(humanoid: Humanoid, root: BasePart, to: Vector3)
	local home = root.Position
	humanoid.WalkSpeed = WALK_SPEED
	pcall(root.SetNetworkOwner, root, nil) -- the server walks it
	local going = true
	while humanoid.Parent and humanoid.Health > 0 do
		humanoid:MoveTo(if going then to else home)
		humanoid.MoveToFinished:Wait()
		going = not going
		task.wait(rng:NextNumber(0.3, 1))
	end
end

local function setup(dummy)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or dummy:GetAttribute("DummyReady") then
		return
	end
	dummy:SetAttribute("DummyReady", true)
	local walkTo = dummy:GetAttribute("WalkTo")
	root.Anchored = typeof(walkTo) ~= "Vector3" -- stays put while being shot
	local template = dummy:Clone()
	template:SetAttribute("DummyReady", nil)
	local parent = dummy.Parent
	DeathService:prepare(dummy)
	humanoid.Died:Once(function()
		task.wait(RESPAWN_TIME)
		dummy:Destroy()
		template.Parent = parent -- the tag on the copy runs setup again
	end)
	if typeof(walkTo) == "Vector3" then
		task.spawn(pace, humanoid, root, walkTo)
	end
	if dummy:GetAttribute("Armored") then
		task.spawn(wearArmor, dummy, humanoid)
	end
end

---------------------------------------------------------------------
-- Test mode
---------------------------------------------------------------------
-- Where on the map's floor there is room to stand, if this try finds somewhere.
local function spot(map: Instance, params: RaycastParams): Vector3?
	local floor = map:FindFirstChild("Floor")
	local parts = {}
	for _, item in if floor then floor:GetDescendants() else {} do
		if item:IsA("BasePart") then
			table.insert(parts, item)
		end
	end
	if #parts == 0 then
		return nil
	end
	local part = parts[rng:NextInteger(1, #parts)]
	local top = part.CFrame:PointToWorldSpace(Vector3.new(
		rng:NextNumber(-0.45, 0.45) * part.Size.X,
		part.Size.Y / 2,
		rng:NextNumber(-0.45, 0.45) * part.Size.Z
	))
	-- the highest thing there has to be floor, not a roof or a box
	local hit = workspace:Raycast(top + Vector3.yAxis * 80, Vector3.yAxis * -100, params)
	if not hit or not hit.Instance:IsDescendantOf(floor :: Instance) then
		return nil
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { map }
	if #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.yAxis * 3.3), Vector3.new(4, 5, 4), overlap) > 0 then
		return nil
	end
	return hit.Position
end

-- Somewhere along the floor from `from` that it can walk to in a straight line, if this try finds one.
local function walkEnd(from: Vector3, params: RaycastParams): Vector3?
	local angle = rng:NextNumber(0, math.pi * 2)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local length = rng:NextNumber(WALK.Min, WALK.Max)
	local blocked = workspace:Raycast(from + Vector3.yAxis * 2.5, direction * (length + 2), params)
	if blocked then
		length = blocked.Distance - 2.5
	end
	if length < WALK.Min then
		return nil
	end
	local finish = from + direction * length
	local ground = workspace:Raycast(finish + Vector3.yAxis * 2, Vector3.yAxis * -4, params)
	if not ground or math.abs(ground.Position.Y - from.Y) > 0.6 then
		return nil
	end
	return ground.Position
end

local function placeTestDummies()
	local map = CurrentMap.get()
	local stored = ServerStorage:FindFirstChild("Dummies")
	local source = (stored and stored:FindFirstChildWhichIsA("Model")) or workspace:FindFirstChild("Dummy")
	if not map or not source then
		warn("Test mode: no map or no dummy (ServerStorage.Dummies) to place")
		return
	end
	local box, size = source:GetBoundingBox()
	local lift = source:GetPivot().Position.Y - (box.Position.Y - size.Y / 2) -- from its feet to its pivot
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local folder = Instance.new("Folder")
	folder.Name = "TestDummies"
	folder.Parent = workspace
	local placed = 0
	for _ = 1, TEST_DUMMIES * 30 do
		if placed >= TEST_DUMMIES then
			break
		end
		local at = spot(map, params)
		if not at then
			continue
		end
		local dummy = source:Clone()
		dummy.Name = `Test Dummy {placed + 1}`
		dummy:SetAttribute("DummyReady", nil)
		dummy:SetAttribute("WalkTo", if placed % 2 == 1 then walkEnd(at, params) else nil)
		dummy:SetAttribute("Armored", if placed % ARMORED_EVERY == 0 then true else nil)
		dummy:PivotTo(CFrame.new(at + Vector3.yAxis * (lift + 0.05)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		dummy.Parent = folder
		placed += 1
	end
end

function DummyService.init(_self)
	CollectionService:GetInstanceAddedSignal("Dummy"):Connect(function(dummy)
		task.defer(setup, dummy)
	end)
	for _, dummy in CollectionService:GetTagged("Dummy") do
		setup(dummy)
	end
	StillDummies.init()
	if FLAGS.testing() then
		task.defer(placeTestDummies)
	end
end

return DummyService
