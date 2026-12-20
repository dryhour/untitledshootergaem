-- The line saying how much buy time is left (RoundController), and who won the round.
local Hud = require(script.Parent.Hud)

local BuyTimer = {}

local resultText: string? = nil -- a round won or lost, in front of everything else for a while
local resultColor = Color3.new(1, 1, 1)
local resultUntil = 0

-- ROUND WON / ROUND LOST (BombController) in this same line, for `seconds`.
function BuyTimer.result(text: string, color: Color3, seconds: number)
	resultText, resultColor, resultUntil = text, color, os.clock() + seconds
end

-- nil hides it.
function BuyTimer.set(text: string?)
	local notice = Hud.parts().buyTime
	if resultText and os.clock() < resultUntil then
		notice.set(resultText, resultColor)
		return
	end
	resultText = nil
	notice.set(text)
end

return BuyTimer
