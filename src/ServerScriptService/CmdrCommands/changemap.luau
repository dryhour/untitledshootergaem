local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrentMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CurrentMap"))

-- Only its letters and numbers, small.
local function plain(text: string): string
	return string.lower((string.gsub(text, "[^%w]", "")))
end

-- One of the maps, case and spaces ignored, the start is enough. Looked up as it is typed: they may not be here yet when
-- this loads.
local map = {
	DisplayName = "map",
	Transform = function(text: string): { string }
		local found = {}
		for _, name in CurrentMap.names() do
			if plain(name) == plain(text) then
				return { name }
			elseif string.sub(plain(name), 1, #plain(text)) == plain(text) then
				table.insert(found, name)
			end
		end
		return found
	end,
	Validate = function(found: { string })
		return #found > 0, `Pick one of: {table.concat(CurrentMap.names(), ", ")}`
	end,
	Autocomplete = function(found: { string })
		return found
	end,
	Parse = function(found: { string })
		return found[1]
	end,
}

return {
	Name = "changemap",
	Description = "Restarts the game for everyone here, on another map: a new server, from the beginning.",
	Group = "Admin",
	Args = {
		{ Type = map, Name = "map", Description = "e.g. Oilrig" },
	},
}
