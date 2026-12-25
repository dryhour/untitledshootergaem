-- What an agent can do without buying anything (Agents, their Passive). Their tuning is in AbilityConfig.
local Agents = require(script.Parent:WaitForChild("Agents"))

local Passives = {}

-- Whether `who` (a player, a bot or a bot's folder) has the passive called `id`.
function Passives.has(who: any, id: string): boolean
	local agent = who and Agents.All[who:GetAttribute("Agent") or ""]
	return agent ~= nil and agent.Passive ~= nil and agent.Passive.Id == id
end

-- Whether they are a machine, which electricity is harder on (AbilityConfig.Shock.OnMetal).
function Passives.isMetal(who: any): boolean
	local agent = who and Agents.All[who:GetAttribute("Agent") or ""]
	return agent ~= nil and agent.Metal == true
end

return Passives
