local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents"))

-- Every ability an agent has, by the name AbilityService knows it by.
local names = {}
for _, id in Agents.Order do
	local agent = Agents.All[id]
	for _, entry in { agent.Ability, agent.Expensive } do
		if not table.find(names, entry.Item) then
			table.insert(names, entry.Item)
		end
	end
end

for _, entry in Agents.Unassigned do
	table.insert(names, entry.Item)
end

-- One of a fixed list, case ignored, the start is enough.
local function choice(name: string, values: { string })
	return {
		DisplayName = name,
		Transform = function(text: string)
			local found = {}
			for _, value in values do
				if string.lower(value) == string.lower(text) then
					return { value }
				elseif string.sub(string.lower(value), 1, #text) == string.lower(text) then
					table.insert(found, value)
				end
			end
			return found
		end,
		Validate = function(found: { string })
			return #found > 0, `Pick one of: {table.concat(values, ", ")}`
		end,
		Autocomplete = function(found: { string })
			return found
		end,
		Parse = function(found: { string })
			return found[1]
		end,
	}
end

return {
	Name = "ability",
	Description = "For testing: puts one ability on Q or E, free (see `freeabilities`).",
	Group = "Admin",
	Args = {
		{ Type = choice("key", { "Q", "E" }), Name = "key", Description = "Q or E" },
		{ Type = choice("ability", names), Name = "ability", Description = table.concat(names, ", ") },
	},
}
