local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KnifeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KnifeConfig"))

local names = {}
for _, skin in KnifeConfig.Skins do
	table.insert(names, skin.Name)
end

-- One of the knives, case ignored, the start is enough.
local knife = {
	DisplayName = "knife",
	Transform = function(text: string)
		local found = {}
		for _, name in names do
			if string.lower(name) == string.lower(text) then
				return { name }
			elseif string.sub(string.lower(name), 1, #text) == string.lower(text) then
				table.insert(found, name)
			end
		end
		return found
	end,
	Validate = function(found: { string })
		return #found > 0, `Pick one of: {table.concat(names, ", ")}`
	end,
	Autocomplete = function(found: { string })
		return found
	end,
	Parse = function(found: { string })
		return found[1]
	end,
}

return {
	Name = "setknife",
	Description = "Gives players a knife skin now and on every life, until they pick one in Settings themselves.",
	Group = "Admin",
	Args = {
		{ Type = "players", Name = "players", Description = "who" },
		{ Type = knife, Name = "knife", Description = `one of: {table.concat(names, ", ")}` },
	},
}
