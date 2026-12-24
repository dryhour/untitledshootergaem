-- What a dart from the Stim Pistol does besides healing: for AbilityConfig.Soothe.BoostTime seconds whoever it hit walks and
-- shoots a little faster. The server gives it (AgentAbilities); server and client both read it off the root part.
local AbilityConfig = require(script.Parent:WaitForChild("AbilityConfig"))

local StimBoost = {}

local ATTRIBUTE = "BoostUntil" -- on the root part: server time

-- Seconds of it left, or 0.
function StimBoost.left(root: BasePart?): number
	local ends = root and root:GetAttribute(ATTRIBUTE)
	return if type(ends) == "number" then math.max(ends - workspace:GetServerTimeNow(), 0) else 0
end

-- Server: starts it, or starts it over. It is never stronger for a second dart.
function StimBoost.give(root: BasePart)
	root:SetAttribute(ATTRIBUTE, workspace:GetServerTimeNow() + AbilityConfig.Soothe.BoostTime)
end

function StimBoost.clear(root: BasePart)
	root:SetAttribute(ATTRIBUTE, nil)
end

-- How many times as fast they move.
function StimBoost.speed(root: BasePart?): number
	return if StimBoost.left(root) > 0 then AbilityConfig.Soothe.BoostSpeed else 1
end

-- How many times as fast their gun fires. `slack`: seconds after the end that it still counts (the server's, as shots
-- fired just before it arrive just after).
function StimBoost.fire(root: BasePart?, slack: number?): number
	local ends = root and root:GetAttribute(ATTRIBUTE)
	local on = type(ends) == "number" and workspace:GetServerTimeNow() < ends + (slack or 0)
	return if on then AbilityConfig.Soothe.BoostFire else 1
end

return StimBoost
