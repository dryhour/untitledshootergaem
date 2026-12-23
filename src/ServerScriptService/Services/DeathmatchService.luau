-- Deathmatch: no teams, no matches and no gun game (the menu's Practice). Everyone's kills are counted, and the first to
-- DeathmatchConfig.Target wins. From then on nobody can be hurt or comes back; jets fly over and bomb the whole map
-- (AgentAbilities.finale), killing everyone but the winner, who won is shown, and everyone goes back to the menu.
-- Clients read how it is going (DeathmatchController): each player's or bot's DeathmatchKills, and on the folder
-- Phase ("playing", "finale" or "ended"), Target, Leader and LeaderKills, and WinnerId.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.DeathmatchConfig)
local FLAGS = require(Shared.FLAGS)
local Modules = script.Parent.Parent.Modules
local AgentAbilities = require(Modules.AgentAbilities)
local Roster = require(Modules.Roster)
local Spawner = require(Modules.Spawner)
local AbilityService = require(script.Parent.AbilityService)
local DamageService = require(script.Parent.DamageService)
local GrenadeService = require(script.Parent.GrenadeService)
local KillFeedService = require(script.Parent.KillFeedService)
local LobbyService = require(script.Parent.LobbyService)

local COUNTED = "DeathmatchKills"
local STATS = { "Kills", "Deaths", "Assists" } -- ReplayService's

local DeathmatchService = {}

local state: Configuration
local over = false -- someone has won, until the next one starts

local function killsOf(who: any): number
	return (who:GetAttribute(COUNTED) or 0) :: number
end

local function showLeader()
	local leader: any, most = nil, 0
	for _, who in Roster.all() do
		if killsOf(who) > most then
			leader, most = who, killsOf(who)
		end
	end
	state:SetAttribute("Leader", if leader then leader.DisplayName else nil)
	state:SetAttribute("LeaderId", if leader then leader.UserId else nil)
	state:SetAttribute("LeaderKills", most)
end

-- Everyone from none again, in one piece, on a whole map.
local function start()
	for _, who in Roster.all() do
		who:SetAttribute(COUNTED, 0)
		local stats = who:FindFirstChild("leaderstats")
		for _, name in STATS do
			who:SetAttribute(name, 0)
			local value = stats and stats:FindFirstChild(name)
			if value and value:IsA("IntValue") then
				value.Value = 0
			end
		end
	end
	showLeader()
	state:SetAttribute("WinnerId", nil)
	state:SetAttribute("Phase", "playing")
	DamageService.ceasefire = false
	Spawner.held = false
	over = false
end

local function finish(winner: any)
	over = true
	DamageService.ceasefire = true
	Spawner.held = true
	state:SetAttribute("WinnerId", winner.UserId)
	state:SetAttribute("Phase", "finale")
	AgentAbilities.finale(winner) -- (until the last bomb has landed)
	task.wait(Config.Settle)
	state:SetAttribute("Phase", "ended")
	task.wait(Config.EndTime)
	if not RunService:IsStudio() then
		LobbyService:send(Players:GetPlayers())
		task.wait(Config.Restart)
	end
	if #Players:GetPlayers() == 0 then
		return
	end
	GrenadeService:reset() -- cover whole again
	AbilityService:reset()
	start()
	for _, who in Roster.all() do
		task.spawn(Spawner.spawn, who)
	end
end

function DeathmatchService.init(_self)
	if FLAGS.TEAMS_ENABLED or FLAGS.MATCHES_ENABLED or FLAGS.GUN_GAME or FLAGS.testing() then
		return
	end
	state = Instance.new("Configuration")
	state.Name = Config.FolderName
	state:SetAttribute("Target", Config.Target)
	state:SetAttribute("LeaderKills", 0)
	state:SetAttribute("Phase", "playing")
	state.Parent = ReplicatedStorage
	KillFeedService:onKilled(function(victim: any, killer: any)
		if over or not victim or not killer or killer == victim or not killer.Parent then
			return
		end
		killer:SetAttribute(COUNTED, killsOf(killer) + 1)
		showLeader()
		if killsOf(killer) >= Config.Target then
			finish(killer)
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(showLeader)
	end)
end

return DeathmatchService
