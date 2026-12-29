-- With FLAGS.TEAMS_ENABLED, makes the Attackers and Defenders teams and puts everyone who joins on the
-- smaller one. Off, nobody has a team, and everyone is everyone's enemy.
-- People who came as a party (the menu's QueueService says so as it sends them) are kept on one team.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared").FLAGS)
local Parties = require(script.Parent.Parent.Modules.Parties)
local Roster = require(script.Parent.Parent.Modules.Roster)

local SIDES = { -- in the order a tie is settled
	{ name = "Attackers", color = BrickColor.new("Bright red") },
	{ name = "Defenders", color = BrickColor.new("Bright blue") },
}

local TEAM_SIZE = 5 -- people a party can fill a team up to

local TeamService = {
	sideFor = nil :: ((Player) -> string?)?, -- set by MatchService: the side someone who is coming back to the match was on
}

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

local partyOf = Parties.cameIn

-- The people on a team, without its bots.
local function people(team: Team): { Player }
	local list = {}
	for _, who in onTeam(team) do
		if not Roster.isBot(who) then
			table.insert(list, who)
		end
	end
	return list
end

-- The team the rest of their party is on, if it has room for them.
local function partyTeam(player: Player): Team?
	local party = if Roster.isBot(player) then nil else partyOf(player)
	if not party then
		return nil
	end
	for _, other in Players:GetPlayers() do
		local team = other.Team
		if other ~= player and team and partyOf(other) == party and #people(team) < TEAM_SIZE then
			return team
		end
	end
	return nil
end

local function assign(player: Player)
	if Roster.isBot(player) and player.Team then
		return -- BotService put it where a slot was free
	end
	if FLAGS.MODE == "quickplay" and not Roster.isBot(player) then
		return -- they choose one (MatchService.side)
	end
	local side = TeamService.sideFor and not Roster.isBot(player) and TeamService.sideFor(player)
	local before = side and Teams:FindFirstChild(side) :: Team?
	if before then
		player.Neutral = false
		player.Team = before
		return
	end
	local friends = partyTeam(player)
	if friends then
		player.Neutral = false
		player.Team = friends
		return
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

-- Before a match, and before its bots: deals everyone out again with each party on one team, the biggest first. Only a
-- party that fits on neither team is split. With no parties, the teams stay as they are.
function TeamService.gather(_self)
	local groups: { { Player } } = {}
	local byParty: { [number]: { Player } } = {}
	local any = false
	for _, player in Players:GetPlayers() do
		local party = partyOf(player)
		local group = party and byParty[party]
		if group then
			table.insert(group, player)
			any = true
		else
			group = { player }
			table.insert(groups, group)
			if party then
				byParty[party] = group
			end
		end
	end
	if not any then
		return
	end
	table.sort(groups, function(a, b)
		return #a > #b
	end)
	local teams = {
		{ team = Teams:FindFirstChild(SIDES[1].name) :: Team, count = 0 },
		{ team = Teams:FindFirstChild(SIDES[2].name) :: Team, count = 0 },
	}
	if math.random(2) == 1 then -- so the biggest party doesn't always attack first
		teams[1], teams[2] = teams[2], teams[1]
	end
	local function smaller(): any
		return if teams[2].count < teams[1].count then teams[2] else teams[1]
	end
	for _, group in groups do
		local side = smaller()
		local fits = side.count + #group <= TEAM_SIZE
		for _, player in group do
			side = if fits then side else smaller()
			side.count += 1
			player.Neutral = false
			player.Team = side.team
		end
	end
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
	if not FLAGS.TEAMS_ENABLED and FLAGS.MODE ~= "tutorial" then
		return
	end
	for _, side in SIDES do
		local team = Instance.new("Team")
		team.Name = side.name
		team.TeamColor = side.color
		team.AutoAssignable = false -- assign() does it
		team.Parent = Teams
	end
	if not FLAGS.TEAMS_ENABLED then
		return -- TutorialService puts them on the attackers
	end
	Players.PlayerAdded:Connect(assign)
	Roster.onAdded(assign)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return TeamService
