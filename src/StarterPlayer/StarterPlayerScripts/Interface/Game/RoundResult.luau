-- Who won the round and how, across the upper part of the screen as it ends (BombController): blue when we did, red when
-- they did. The end of the match has a screen of its own (MatchScreens), which takes this one down.
-- When someone had five kills, it says that, with their name, over who won.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Banner = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Banner"))

local TIME = 3.5 -- seconds it stays up (less than RoundConfig.NextRound)
local ORDER = 26 -- over the HUD and the kill cam
local ACE = "PENTAKILL" -- the name of the fifth kill (MultiKill)

local RoundResult = {}

local banner: any = nil
local current = 0
local sound: AudioPlayer? = nil
local ace: string? = nil -- who has five kills this round
local shown: { won: boolean?, title: string, reason: string }? = nil -- what the banner says, while it is up

local function build()
	if banner then
		return
	end
	local gui = UI.gui("RoundResult", ORDER, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	banner = Banner.new(gui, { Position = 0.25, Height = 132, Title = 60, Line = 19 })
end

local function write()
	local now = shown
	if not now then
		return
	end
	local title, line = now.title, now.reason
	if ace then
		local name = ace:gsub("[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }) -- (the labels are rich text)
		title, line = ACE, `{name}  ·  {now.title}  ·  {now.reason}`
	end
	banner:show(title, line, if now.won == false then UI.Theirs else UI.Ours)
end

-- `name` has had their fifth kill of the round. It is usually the one that ends it, and may be told after its end.
function RoundResult.ace(name: string)
	ace = name
	write()
end

-- `won`: nil for someone on neither team.
function RoundResult.show(won: boolean?, title: string, reason: string)
	build()
	current += 1
	local this = current
	shown = { won = won, title = title, reason = reason }
	write()
	sound = Audio.play(if won == false then "RoundLost" else "RoundWon", nil, { Longest = TIME })
	task.delay(TIME, function()
		if current == this then
			shown, ace = nil, nil
			banner:hide()
		end
	end)
end

-- `silence`: with its sound, for the match's own to take over.
function RoundResult.hide(silence: boolean?)
	if not banner then
		return
	end
	if shown then -- (this is called all through a round, so not before its end)
		shown, ace = nil, nil
	end
	current += 1
	banner:hide()
	local playing = sound
	if silence and playing and playing.Parent then
		Audio.fade(playing, 0.3)
	end
	sound = nil
end

function RoundResult.init(_self)
	build()
end

return RoundResult
