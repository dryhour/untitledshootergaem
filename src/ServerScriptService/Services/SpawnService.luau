-- With FLAGS.TEAMS_ENABLED, each team spawns on its own pad in Map.Spawns.
-- Otherwise, with FLAGS.RANDOM_SPAWNS_ENABLED, moves each new character to a random spot on the map's floor that
-- has room to stand, can be walked to from a spawn and, where possible, is away from other players.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared").CurrentMap)
local Roster = require(script.Parent.Parent.Modules.Roster)

local TRIES = 40
local AWAY = 40 -- studs from other players, given up on for the last half of the tries
local APART_ENOUGH = 90 -- with SPAWN_APART, far enough to stop looking
local STAND_HEIGHT = 3 -- from the floor to the middle of the root part

local rng = Random.new()

local SpawnService = {
	placed = nil :: ((Model) -> ())?, -- set by DeathmatchService: a new body is where it starts
}

-- How far the nearest other living player is.
local function nearest(position: Vector3, player: Player): number
	local best = math.huge
	for _, other in Roster.all() do
		local character = other.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if other ~= player and character and humanoid and humanoid.Health > 0 then
			best = math.min(best, (character:GetPivot().Position - position).Magnitude)
		end
	end
	return best
end

local function crowded(position: Vector3, player: Player): boolean
	return nearest(position, player) < AWAY
end

local function findSpot(player: Player): Vector3?
	local map = CurrentMap.get()
	local floor = map and map:FindFirstChild("Floor")
	local spawn = map and map:FindFirstChildWhichIsA("SpawnLocation", true)
	if not floor or not spawn then
		return nil
	end
	local parts = {}
	for _, d in floor:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		return nil
	end

	local rayParams = RaycastParams.new()
	rayParams.RespectCanCollide = true
	local boxParams = OverlapParams.new()
	boxParams.RespectCanCollide = true
	local from = spawn.Position + Vector3.new(0, STAND_HEIGHT, 0)

	-- FLAGS.SPAWN_APART (1v1s): never settle for a spot near someone; of the ones that work, the farthest wins
	local apart = FLAGS.SPAWN_APART
	local farthest: Vector3? = nil
	local farthestAway = -1
	for try = 1, if apart then TRIES * 2 else TRIES do
		local part = parts[rng:NextInteger(1, #parts)]
		local at = part.CFrame
			* Vector3.new(part.Size.X * rng:NextNumber(-0.5, 0.5), 0, part.Size.Z * rng:NextNumber(-0.5, 0.5))
		-- the first thing under a point high above has to be the floor, not a wall or a box
		local hit = workspace:Raycast(at + Vector3.new(0, 100, 0), Vector3.new(0, -200, 0), rayParams)
		if not hit or not hit.Instance:IsDescendantOf(floor) then
			continue
		end
		local position = hit.Position + Vector3.new(0, STAND_HEIGHT, 0)
		local room = workspace:GetPartBoundsInBox(
			CFrame.new(hit.Position + Vector3.new(0, 3.5, 0)),
			Vector3.new(4, 6, 4),
			boxParams
		)
		local away = if apart then nearest(position, player) else math.huge
		if #room > 0 or (not apart and try <= TRIES / 2 and crowded(position, player)) or (apart and away <= farthestAway) then
			continue
		end
		local path = PathfindingService:CreatePath()
		local ok = pcall(path.ComputeAsync, path, from, position)
		if ok and path.Status == Enum.PathStatus.Success then
			if not apart then
				return position
			end
			farthest, farthestAway = position, away
			if away >= APART_ENOUGH then
				return position
			end
		end
	end
	if farthest then
		return farthest
	end
	return nil -- leaves them at the SpawnLocation
end

-- A spot on their team's pad, looking toward the other team's.
local function teamSpot(player: Player): CFrame?
	local deadline = os.clock() + 5
	while not player.Team and os.clock() < deadline do
		task.wait() -- TeamService may not have got to them yet
	end
	local map = CurrentMap.get()
	local spawns = map and map:FindFirstChild("Spawns")
	if not spawns or not player.Team then
		return nil
	end
	local attacking = player.Team.Name == "Attackers"
	local own = spawns:FindFirstChild(if attacking then "AttackerSpawn" else "DefenderSpawn") :: BasePart?
	local other = spawns:FindFirstChild(if attacking then "DefenderSpawn" else "AttackerSpawn") :: BasePart?
	if not own or not other then
		return nil
	end
	local offset = Vector3.new(own.Size.X * rng:NextNumber(-0.4, 0.4), own.Size.Y / 2 + STAND_HEIGHT, own.Size.Z * rng:NextNumber(-0.4, 0.4))
	local position = own.Position + offset
	return CFrame.lookAt(position, Vector3.new(other.Position.X, position.Y, other.Position.Z))
end

local function place(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or player:GetAttribute("InTutorial") then
		return -- TutorialService puts them where they belong
	end
	if FLAGS.TEAMS_ENABLED then
		local spot = teamSpot(player)
		if spot and player.Character == character then
			character:PivotTo(spot)
		end
		return
	end
	local position = findSpot(player)
	if position and player.Character == character then
		character:PivotTo(CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(-math.pi, math.pi), 0))
	end
	if SpawnService.placed and player.Character == character then
		SpawnService.placed(character)
	end
end

function SpawnService.init(_self)
	if not FLAGS.RANDOM_SPAWNS_ENABLED and not FLAGS.TEAMS_ENABLED then
		return
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			task.defer(place, player, character) -- after Roblox has put it on a SpawnLocation
		end)
		if player.Character then
			task.spawn(place, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	Roster.onAdded(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return SpawnService
