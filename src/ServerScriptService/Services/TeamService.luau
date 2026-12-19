-- With FLAGS.TEAMS_ENABLED, makes the Attackers and Defenders teams and puts everyone who joins on the
-- smaller one. Off, nobody has a team, and everyone is everyone's enemy.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local Roster = require(script.Parent.Parent.Modules.Roster)

local SIDES = { -- in the order a tie is settled
	{ name = "Attackers", color = BrickColor.new("Bright red") },
	{ name = "Defenders", color = BrickColor.new("Bright blue") },
}

local TeamService = {}

-- Everyone on a team, bots too (Team:GetPlayers() only knows players).
local function onTeam(team: Team): { any }
	local list = {}
	for _, who in Roster.all() do
		if who.Team == team then
			table.insert(list, who)
		end
	end
	return list
end
TeamService.members = function(_self, team: Team): { any }
	return onTeam(team)
end

local function assign(player: Player)
	if Roster.isBot(player) and player.Team then
		return -- BotService put it where a slot was free
	end
	local smallest: Team? = nil
	for _, side in SIDES do
		local team = Teams:FindFirstChild(side.name) :: Team
		if not smallest or #onTeam(team) < #onTeam(smallest) then
			smallest = team
		end
	end
	player.Neutral = false
	player.Team = smallest
end

-- Evens the teams out between rounds, after people have left: moves random players to the smaller one.
function TeamService.balance(_self)
	local a, b = Teams:FindFirstChild(SIDES[1].name) :: Team, Teams:FindFirstChild(SIDES[2].name) :: Team
	while math.abs(#onTeam(a) - #onTeam(b)) > 1 do
		local bigger, smaller = a, b
		if #onTeam(b) > #onTeam(a) then
			bigger, smaller = b, a
		end
		-- a bot moves before a person does
		local players = onTeam(bigger)
		local moved = players[math.random(#players)]
		for _, who in players do
			if Roster.isBot(who) then
				moved = who
				break
			end
		end
		moved.Team = smaller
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
	Roster.onAdded(assign)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return TeamService
