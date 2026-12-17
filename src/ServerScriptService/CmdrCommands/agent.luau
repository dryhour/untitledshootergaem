local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents"))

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
	Name = "agent",
	Description = "For testing: gives you an agent's two abilities on Q and E, free (see `freeabilities`).",
	Group = "Admin",
	Args = {
		{ Type = choice("agent", Agents.Order), Name = "agent", Description = "e.g. Scanner1" },
	},
}
