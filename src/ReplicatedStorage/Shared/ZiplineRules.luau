-- The ziplines of a map and who may ride them, for the server (ZiplineService) and the player on one (ZiplineController).
-- A map's are in its Ziplines folder: one folder each, with a part at either end of the cable, From and To. They go one way.
local Teams = game:GetService("Teams")

local CurrentMap = require(script.Parent:WaitForChild("CurrentMap"))

export type Cable = { name: string, from: Vector3, to: Vector3 }

local Rules = {}

Rules.Attribute = "Zip" -- on a character: the name of the cable it is riding
Rules.Speed = 78 -- studs/second
Rules.EaseIn = 0.7 -- seconds to reach it
Rules.EaseOut = 26 -- studs from the end it starts to slow
Rules.Arrive = 24 -- studs/second at the end
Rules.Hang = 4.6 -- studs the root part hangs under the cable
Rules.Reach = 9 -- studs from under the start it can be taken from
Rules.Slack = 9 -- more on the server, for what the connection hides
Rules.Drop = 25 -- studs one may let go over a floor from
Rules.SoftLanding = 2.5 -- seconds after it a landing doesn't hurt

function Rules.all(): { Cable }
	local map = CurrentMap.get()
	local folder = map and map:FindFirstChild("Ziplines")
	local list = {}
	for _, cable in if folder then folder:GetChildren() else {} do
		local from, to = cable:FindFirstChild("From"), cable:FindFirstChild("To")
		if from and to and from:IsA("BasePart") and to:IsA("BasePart") then
			table.insert(list, { name = cable.Name, from = from.Position, to = to.Position })
		end
	end
	return list
end

function Rules.named(name: any): Cable?
	for _, cable in Rules.all() do
		if cable.name == name then
			return cable
		end
	end
	return nil
end

-- Only the attackers may, where there are sides.
function Rules.allowed(player: Player): boolean
	return Teams:FindFirstChild("Attackers") == nil or (player.Team ~= nil and player.Team.Name == "Attackers")
end

function Rules.length(cable: Cable): number
	return (cable.to - cable.from).Magnitude
end

-- Where the root part of whoever has come `along` studs is.
function Rules.hanging(cable: Cable, along: number): Vector3
	return cable.from + (cable.to - cable.from).Unit * along - Vector3.yAxis * Rules.Hang
end

-- Whether there is something of the map to stand on under a rider at `position`: nobody lets go over the sea.
function Rules.floor(position: Vector3): boolean
	local map = CurrentMap.get()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local floors = {}
	for _, name in { "Floor", "Ramps" } do
		table.insert(floors, map and map:FindFirstChild(name))
	end
	params.FilterDescendantsInstances = floors
	return #floors > 0 and workspace:Raycast(position, Vector3.yAxis * -Rules.Drop, params) ~= nil
end

-- How far along the cable `position` is.
function Rules.along(cable: Cable, position: Vector3): number
	return math.clamp((position - cable.from):Dot((cable.to - cable.from).Unit), 0, Rules.length(cable))
end

-- The cable that starts within `reach` of `position`.
function Rules.near(position: Vector3, reach: number): Cable?
	for _, cable in Rules.all() do
		if (Rules.hanging(cable, 0) - position).Magnitude < reach then
			return cable
		end
	end
	return nil
end

-- The longest a ride can take.
function Rules.seconds(cable: Cable): number
	return Rules.length(cable) / Rules.Speed + 2.5
end

return Rules
