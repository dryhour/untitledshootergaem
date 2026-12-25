-- What a dart from the Stim Pistol does besides healing: for AbilityConfig.Soothe.BoostTime seconds whoever it hit walks and
-- shoots a little faster. The server gives it (AgentAbilities); server and client both read it off the root part.
-- Being caught by Zemlya's Scan is the opposite, for AbilityConfig.Scan.SlowTime (StimBoost.hinder).
local AbilityConfig = require(script.Parent:WaitForChild("AbilityConfig"))

local HINDERED = "HinderedUntil" -- the same, for the opposite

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
	root:SetAttribute(HINDERED, nil)
end

-- Server: slows how they move and shoot, or starts that over.
function StimBoost.hinder(root: BasePart)
	root:SetAttribute(HINDERED, workspace:GetServerTimeNow() + AbilityConfig.Scan.SlowTime)
end

-- `slack`: seconds from its start that it doesn't count yet.
local function hindered(root: BasePart?, slack: number): boolean
	local ends = root and root:GetAttribute(HINDERED)
	if type(ends) ~= "number" then
		return false
	end
	local left = ends - workspace:GetServerTimeNow()
	return left > 0 and left < AbilityConfig.Scan.SlowTime - slack
end

-- How many times as fast they move.
function StimBoost.speed(root: BasePart?): number
	local speed = if StimBoost.left(root) > 0 then AbilityConfig.Soothe.BoostSpeed else 1
	return if hindered(root, 0) then speed * AbilityConfig.Scan.SlowMove else speed
end

-- How many times as fast their gun fires. `slack`: seconds after the end that it still counts (the server's, as shots
-- fired just before it arrive just after; and being slowed only counts that much after it begins).
function StimBoost.fire(root: BasePart?, slack: number?): number
	local ends = root and root:GetAttribute(ATTRIBUTE)
	local on = type(ends) == "number" and workspace:GetServerTimeNow() < ends + (slack or 0)
	local rate = if on then AbilityConfig.Soothe.BoostFire else 1
	return if hindered(root, slack or 0) then rate * AbilityConfig.Scan.SlowFire else rate
end

return StimBoost
