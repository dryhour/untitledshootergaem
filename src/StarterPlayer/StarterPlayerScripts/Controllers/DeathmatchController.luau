-- Deathmatch on the player's screen (DeathmatchService): under the top edge how many kills we have of the ones it takes and
-- who leads, the warning once someone has them all, and who won.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Bots = require(Shared:WaitForChild("Bots"))
local Config = require(Shared:WaitForChild("DeathmatchConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Interface = script.Parent.Parent:WaitForChild("Interface")
local Hud = require(Interface:WaitForChild("Game"):WaitForChild("Hud"))
local MatchScreens = require(Interface:WaitForChild("Game"):WaitForChild("MatchScreens"))
local Notice = require(Interface:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("Notice"))

local COUNTED = "DeathmatchKills"
local CLOSE = 3 -- kills from the end, the score turns red

local player = Players.LocalPlayer

local DeathmatchController = {}

local function kills(who: Instance): number
	return (who:GetAttribute(COUNTED) or 0) :: number
end

-- The most anyone but `me` has.
local function bestOther(): number
	local best = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			best = math.max(best, kills(other))
		end
	end
	for _, bot in Bots.folders() do
		best = math.max(best, kills(bot))
	end
	return best
end

function DeathmatchController.start(_self)
	if FLAGS.TEAMS_ENABLED or FLAGS.MATCHES_ENABLED or FLAGS.GUN_GAME or FLAGS.testing() then
		return
	end
	local state = ReplicatedStorage:WaitForChild(Config.FolderName)
	local score = Notice.new("DeathmatchScore", 0)
	score.frame.Parent = Hud.gui()

	local function refresh()
		local phase, target = state:GetAttribute("Phase"), state:GetAttribute("Target")
		if phase == "ended" then
			score.set(nil)
			return
		elseif phase == "finale" then
			score.set("INCOMING AIRSTRIKE", UI.Theirs)
			return
		end
		local most = (state:GetAttribute("LeaderKills") or 0) :: number
		local leader = state:GetAttribute("Leader")
		local ahead = if state:GetAttribute("LeaderId") == player.UserId then "YOU LEAD"
			elseif leader then `{string.upper(leader)} LEADS WITH {most}`
			else `FIRST TO {target}`
		score.set(`{kills(player)} / {target}   ·   {ahead}`, if target - most <= CLOSE then UI.Theirs else nil)
	end

	local function phaseChanged()
		refresh()
		local phase = state:GetAttribute("Phase")
		if phase == "finale" then
			Audio.play("AirstrikeStart")
		elseif phase == "ended" then
			local won = state:GetAttribute("WinnerId") == player.UserId
			MatchScreens.ending(if won then "VICTORY" else "DEFEAT", won, kills(player), bestOther(), `FIRST TO {state:GetAttribute("Target")} KILLS`)
		else
			MatchScreens.ending(nil)
		end
	end

	for _, name in { "Leader", "LeaderId", "LeaderKills", "Target" } do
		state:GetAttributeChangedSignal(name):Connect(refresh)
	end
	player:GetAttributeChangedSignal(COUNTED):Connect(refresh)
	state:GetAttributeChangedSignal("Phase"):Connect(phaseChanged)
	phaseChanged()
end

return DeathmatchController
