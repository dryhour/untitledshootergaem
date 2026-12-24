-- Deathmatch on the player's screen (DeathmatchService): under the top edge how many kills we have of the ones it takes and
-- who leads, the warning once someone has them all, and who won.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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

local ContentController = require(script.Parent.ContentController)
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local player = Players.LocalPlayer

local DeathmatchController = {
	networker = nil :: any, -- the DeathmatchService's, in deathmatch (the Shop screen picks guns through it)
}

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

-- The others' spawn force fields, on the bodies we draw for them.
local function showFields()
	for _, body in Bots.allCharacters() do
		if body == player.Character then
			continue
		end
		local field = body:FindFirstChildOfClass("ForceField")
		if body:GetAttribute(Config.FieldAttribute) then
			if not field then
				Instance.new("ForceField").Parent = body
			end
		elseif field then
			field:Destroy()
		end
	end
end

function DeathmatchController.start(_self)
	if FLAGS.TEAMS_ENABLED or FLAGS.MATCHES_ENABLED or FLAGS.GUN_GAME or FLAGS.testing() or FLAGS.MODE == "tutorial" then
		return
	end
	local state = ReplicatedStorage:WaitForChild(Config.FolderName)
	DeathmatchController.networker = Networker.client.new("DeathmatchService", DeathmatchController)
	task.spawn(function()
		ContentController:wait()
		DeathmatchController.networker:fire("ready")
	end)
	local count = Notice.new("DeathmatchCountdown", 0.3)
	local over = Instance.new("ScreenGui") -- of its own: the armory hides the HUD, and this shows over it
	over.Name = "DeathmatchCountdown"
	over.DisplayOrder = 30
	over.ResetOnSpawn = false
	over.IgnoreGuiInset = true
	over.ZIndexBehavior = Enum.ZIndexBehavior.Global
	over.Parent = player:WaitForChild("PlayerGui")
	count.frame.Parent = over
	local shown: string? = nil
	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute("Phase")
		local text: string? = nil
		if phase == "waiting" then
			text = "WAITING FOR PLAYERS"
		elseif phase == "countdown" then
			local starts = (state:GetAttribute("Starts") or 0) :: number
			text = `STARTING IN {math.clamp(math.ceil(starts - workspace:GetServerTimeNow()), 1, Config.Countdown)}`
		end
		if text ~= shown then
			shown = text
			count.set(text)
		end
	end)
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
	RunService.Heartbeat:Connect(showFields)
end

return DeathmatchController
