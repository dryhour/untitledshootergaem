local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skins"))

local names = {}
for _, wrap in Skins.Wraps do
	table.insert(names, wrap.Name)
end
table.sort(names)

local function plain(text: string): string
	return string.lower((string.gsub(text, "%s", "")))
end

local conditions = {}
for _, condition in Skins.Conditions do
	table.insert(conditions, condition.Name)
end

-- One of those names, case and spaces ignored, the start is enough.
local function oneOf(what: string, choices: { string })
	return {
		DisplayName = what,
		Transform = function(text: string)
			local found = {}
			for _, name in choices do
				if plain(name) == plain(text) then
					return { name }
				elseif string.sub(plain(name), 1, #plain(text)) == plain(text) then
					table.insert(found, name)
				end
			end
			return found
		end,
		Validate = function(found: { string })
			return #found > 0, `Pick one of: {table.concat(choices, ", ")}`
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
	Name = "setskin",
	Description = "Puts a wrap on all of these players' guns and their knife (the default knife can't have one) until they leave.",
	Group = "Admin",
	Args = {
		{ Type = "players", Name = "players", Description = "who" },
		{ Type = oneOf("wrap", names), Name = "wrap", Description = `one of: {table.concat(names, ", ")}` },
		{ Type = oneOf("condition", conditions), Name = "condition", Description = `one of: {table.concat(conditions, ", ")}`, Default = conditions[1] },
	},
}
