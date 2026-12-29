-- Who won the round and how, across the upper part of the screen as it ends (BombController): blue when we did, red when
-- they did. The end of the match has a screen of its own (MatchScreens), which takes this one down.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Banner = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Banner"))

local TIME = 3.5 -- seconds it stays up (less than RoundConfig.NextRound)
local ORDER = 26 -- over the HUD and the kill cam

local RoundResult = {}

local banner: any = nil
local current = 0
local sound: AudioPlayer? = nil

local function build()
	if banner then
		return
	end
	local gui = UI.gui("RoundResult", ORDER, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.None
	banner = Banner.new(gui, { Position = 0.25, Height = 132, Title = 60, Line = 19 })
end

-- `won`: nil for someone on neither team.
function RoundResult.show(won: boolean?, title: string, reason: string)
	build()
	current += 1
	local this = current
	banner:show(title, reason, if won == false then UI.Theirs else UI.Ours)
	sound = Audio.play(if won == false then "RoundLost" else "RoundWon", nil, { Longest = TIME })
	task.delay(TIME, function()
		if current == this then
			banner:hide()
		end
	end)
end

-- `silence`: with its sound, for the match's own to take over.
function RoundResult.hide(silence: boolean?)
	if not banner then
		return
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
