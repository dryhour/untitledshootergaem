local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents"))
local AbilityService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("AbilityService"))

return function(context, name: string): string
	local agent = Agents.All[name]
	local player = context.Executor
	AbilityService:setAbility(player, "Q", agent.Ability.Item)
	AbilityService:setAbility(player, "E", agent.Expensive.Item)
	AbilityService:setFree(player, true)
	if player:GetAttribute("AbilityTest") then -- (in a match their agent is the match's)
		player:SetAttribute("Agent", name)
	end
	return `{agent.Name}: Q {agent.Ability.Name}, E {agent.Expensive.Name}. Free until "freeabilities false".`
end
