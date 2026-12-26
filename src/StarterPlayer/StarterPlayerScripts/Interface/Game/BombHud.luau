-- What BombController shows: the notice near the top, and in the middle the plant or defuse prompt and its bar.
local BuyTimer = require(script.Parent.BuyTimer)
local Hud = require(script.Parent.Hud)

local BombHud = {}

-- Seconds until the planted bomb goes off, or nil without one (BombController sets it; TopBar shows it).
BombHud.left = nil :: number?

-- nil hides it. In the buy phase it is said in that panel, which is where the notice goes.
function BombHud.banner(message: string?, color: Color3?)
	local inPanel = BuyTimer.bombNews(message, color)
	Hud.parts().bombNotice.set(if inPanel then nil else message, color)
end

-- nil hides it.
function BombHud.prompt(message: string?)
	Hud.parts().bombPrompt.set(message)
end

-- 0 to 1; nil hides it.
function BombHud.progress(alpha: number?)
	Hud.parts().bombProgress.set(alpha)
end

return BombHud
