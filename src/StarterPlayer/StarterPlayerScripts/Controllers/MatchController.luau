-- With FLAGS.MATCHES_ENABLED: hears the match's state from MatchService and passes it to the other match
-- screens (AgentSelectController, TopBarController and ShopController). Shows the lobby, who
-- won at the end, and anything the server refuses. Typing the start word in chat in the lobby starts a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MatchConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local MatchScreens = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("MatchScreens"))

local player = Players.LocalPlayer

local MatchController = {
	current = nil :: any, -- the last state from MatchService (see its snapshot)
	networker = nil :: any,
}

local listeners: { (any) -> () } = {}

local function enabled(): boolean
	return FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED
end

-- Calls `listener(state)` with every new state, and right away with the one we have.
function MatchController.onChanged(self, listener: (any) -> ())
	table.insert(listeners, listener)
	if self.current then
		task.spawn(listener, self.current)
	end
end

-- Asks MatchService for something: "hover", "lock" or "buy".
function MatchController.send(self, method: string, ...: any)
	if self.networker then
		self.networker:fire(method, ...)
	end
end

-- Our team: 1 or 2.
function MatchController.squad(self): number
	local me = self.current and self.current.me
	return if me then me.squad else (player:GetAttribute("Squad") or 1)
end

-- Shows a short message near the bottom of the screen.
function MatchController.say(_self, text: string)
	MatchScreens.say(text)
end

-- Called by MatchService.
function MatchController.refused(self, text: string)
	self:say(text)
end

-- Called by MatchService whenever something changes.
function MatchController.changed(self, state: any)
	self.current = state
	MatchScreens.lobby(if state.phase == "lobby" then state.players else nil)
	if state.phase == "ended" then
		local mine = self:squad()
		local won = state.winner == mine
		local title = if not state.me then "MATCH OVER" elseif won then "VICTORY" else "DEFEAT"
		MatchScreens.ending(title, won, `{state.scores[mine]}  –  {state.scores[3 - mine]}`)
	else
		MatchScreens.ending(nil)
	end
	for _, listener in listeners do
		task.spawn(listener, state)
	end
end

function MatchController.init(self)
	if not enabled() then
		return
	end
	self.networker = Networker.client.new("MatchService", self)
end

function MatchController.start(self)
	if not enabled() then
		return
	end
	TextChatService.MessageReceived:Connect(function(message: TextChatMessage)
		local source = message.TextSource
		local said = string.lower(string.match(message.Text, "^%s*(.-)%s*$") or "")
		if source and source.UserId == player.UserId and said == Config.StartWord then
			self:send("start")
		end
	end)
	self.networker:fire("ready")
end

return MatchController
