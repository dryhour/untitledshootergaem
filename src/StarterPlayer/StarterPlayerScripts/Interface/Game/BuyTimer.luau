-- The buy phase's panel under the top bar (BuyCard): the round, our side and the shop's key, for as long as there is buy
-- time left (RoundController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MatchConfig"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local BuyCard = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("BuyCard"))
local Hud = require(script.Parent.Hud)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)

local GAP = 6 -- pixels, under the clock, which hangs out of the top bar

local BUYING = "BUY TIME" -- what RoundController says when there is nothing else to say

local BuyTimer = {}

local made: any = nil
local function panel(): any
	if not made then
		made = BuyCard.new()
		made.frame.Parent = Hud.gui()
	end
	return made
end

local bombNews: string? = nil
local bombColor: Color3? = nil

-- Something about the bomb (BombHud), for the panel to show while it is up. Returns whether it is.
function BuyTimer.bombNews(text: string?, color: Color3?): boolean
	bombNews, bombColor = text, color
	return panel().isOpen()
end

-- Anything but BUYING is why nothing was thrown just now, and goes in front of the rest. nil: the buy phase is over.
function BuyTimer.set(text: string?)
	local card = panel()
	local state = MatchController.current
	if not text or not Hud.picked() or (state and (state.phase ~= "playing" or state.roundOver)) then
		card.set(nil)
		return
	end
	-- right under the top bar's clock, however far down that is on this screen, and in line with it
	local top = Hud.parts().topBar
	card.frame.Position = UDim2.new(0.5, top.frame.Position.X.Offset, 0, top.foot() + GAP)

	local player = Players.LocalPlayer
	local canBuy = state ~= nil and state.me ~= nil and player:GetAttribute("Alive") == true
	if text ~= BUYING then
		card.news(text)
	else
		card.news(bombNews, bombColor)
	end
	card.set({
		round = if state then state.scores[1] + state.scores[2] + 1 else nil,
		of = if state and state.quick then Config.QuickRounds else nil,
		side = if player.Team then string.upper(player.Team.Name) else nil,
		key = if canBuy then Keybinds.label("Shop") else nil,
		touch = Keybinds.device() == "Touch",
	})
end

return BuyTimer
