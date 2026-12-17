-- With FLAGS.MATCHES_ENABLED: hears the match's state from MatchService and passes it to the other match
-- screens (AgentSelectController, TopBarController and ShopController). Shows the lobby, who
-- won at the end, and anything the server refuses. Typing the start word in chat in the lobby starts a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MatchConfig"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local MatchScreens = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("MatchScreens"))

local player = Players.LocalPlayer

local MatchController = {
	current = nil :: any, -- the last state from MatchService (see its snapshot)
	networker = nil :: any,
}

local listeners: { (any) -> () } = {}
local shownReceipt = 0 -- the last round whose receipt has been put up
local RECEIPT_TIME = 7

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

-- What the last round paid, in one line: "SAVED 0  ·  LOSS +800  ·  PLANT +125  ·  NEXT ROUND 925".
function MatchController.receiptText(_self, receipt: any): string
	local parts = { `SAVED {UI.credits(receipt.saved)}`, `{receipt.result} +{UI.credits(receipt.amount)}` }
	if receipt.plant > 0 then
		table.insert(parts, `PLANT +{UI.credits(receipt.plant)}`)
	end
	if receipt.kills > 0 then
		table.insert(parts, `KILLS +{UI.credits(receipt.kills)}`)
	end
	if receipt.reset then
		table.insert(parts, `{receipt.reset}: NEXT ROUND {UI.credits(receipt.next)}`)
	else
		table.insert(parts, `NEXT ROUND {UI.credits(receipt.next)}{if receipt.capped then " (MAX)" else ""}`)
	end
	return table.concat(parts, "  ·  ")
end

-- The least we will have next round (what we have, plus what a loss pays, without kills or a plant), and
-- why it is a fresh amount instead when it is ("SIDE SWITCH", "OVERTIME").
function MatchController.minNext(_self, state: any): (number, string?)
	local me = state.me
	local pay = Config.Credits
	local mine, theirs = state.scores[me.squad], state.scores[3 - me.squad]
	local last = Config.RoundsToWin - 1
	if state.overtime or (mine >= last and theirs + 1 >= last) then
		return pay.Overtime, "OVERTIME"
	end
	if #state.history + 1 == Config.HalfTime then
		return pay.Start, "SIDE SWITCH"
	end
	local loss = pay.Loss[math.min((me.streak or 0) + 1, #pay.Loss)]
	return math.min(me.credits + loss, pay.Max), nil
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
	-- what the round that just ended paid us, for a few seconds (kept up to date, as a side switch changes it)
	local receipt = state.me and state.me.receipt
	if receipt and state.phase == "playing" then
		if receipt.id ~= shownReceipt then
			shownReceipt = receipt.id
			MatchScreens.receipt(self:receiptText(receipt), RECEIPT_TIME)
		else
			MatchScreens.receipt(self:receiptText(receipt), nil)
		end
	elseif state.phase ~= "playing" then
		shownReceipt = 0
		MatchScreens.receipt(nil, nil)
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
