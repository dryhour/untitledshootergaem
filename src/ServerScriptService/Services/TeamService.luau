-- With FLAGS.TEAMS_ENABLED, makes the Attackers and Defenders teams and puts everyone who joins on the
-- smaller one. Off, nobody has a team, and everyone is everyone's enemy.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)

local SIDES = { -- in the order a tie is settled
	{ name = "Attackers", color = BrickColor.new("Bright red") },
	{ name = "Defenders", color = BrickColor.new("Bright blue") },
}

local TeamService = {}

local function assign(player: Player)
	local smallest: Team? = nil
	for _, side in SIDES do
		local team = Teams:FindFirstChild(side.name) :: Team
		if not smallest or #team:GetPlayers() < #smallest:GetPlayers() then
			smallest = team
		end
	end
	player.Neutral = false
	player.Team = smallest
end

-- Evens the teams out between rounds, after people have left: moves random players to the smaller one.
function TeamService.balance(_self)
	local a, b = Teams:FindFirstChild(SIDES[1].name) :: Team, Teams:FindFirstChild(SIDES[2].name) :: Team
	while math.abs(#a:GetPlayers() - #b:GetPlayers()) > 1 do
		local bigger, smaller = a, b
		if #b:GetPlayers() > #a:GetPlayers() then
			bigger, smaller = b, a
		end
		local players = bigger:GetPlayers()
		players[math.random(#players)].Team = smaller
	end
end

-- Whether they are on this team ("Attackers" or "Defenders").
function TeamService.isOn(_self, player: Player, side: string): boolean
	return player.Team ~= nil and player.Team.Name == side
end

-- Teammates can't hurt each other. Nobody counts as their own teammate.
function TeamService.areTeammates(_self, a: Player?, b: Player?): boolean
	return a ~= nil and b ~= nil and a ~= b and a.Team ~= nil and a.Team == b.Team
end

function TeamService.init(_self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	for _, side in SIDES do
		local team = Instance.new("Team")
		team.Name = side.name
		team.TeamColor = side.color
		team.AutoAssignable = false -- assign() does it
		team.Parent = Teams
	end
	Players.PlayerAdded:Connect(assign)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return TeamService
