local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local GunModels = require(Shared:WaitForChild("GunModels"))

-- Every gun there is, by the name of its model. Looked up as it is typed: the models may not be here yet when this loads.
local function guns(): { string }
	local names = {}
	local folder = GunModels.folder()
	for _, model in if folder then folder:GetDescendants() else {} do
		if model:IsA("Model") and GunModels.Categories[(model.Parent :: Instance).Name] and GunConfig[model.Name] then
			table.insert(names, model.Name)
		end
	end
	table.sort(names)
	return names
end

-- Only its letters and numbers, small.
local function plain(text: string): string
	return string.lower((string.gsub(text, "[^%w]", "")))
end

-- Any part of a gun's name will do ("usp"); those that start with it come first.
local gun = {
	DisplayName = "gun",
	Transform = function(text: string): { string }
		local typed = plain(text)
		local starts, has = {}, {}
		for _, name in guns() do
			local at = string.find(plain(name), typed, 1, true)
			if plain(name) == typed then
				return { name }
			elseif at then
				table.insert(if at == 1 then starts else has, name)
			end
		end
		return table.move(has, 1, #has, #starts + 1, starts)
	end,
	Validate = function(found: { string })
		return #found > 0, "There is no gun called that."
	end,
	Autocomplete = function(found: { string })
		return found
	end,
	Parse = function(found: { string })
		return found[1]
	end,
}

return {
	Name = "givegun",
	Description = "Gives you a gun, in your hands, in place of the one in its slot. Name players to give it to them instead.",
	Group = "Admin",
	Args = {
		{ Type = gun, Name = "gun", Description = "any part of its name, e.g. usp" },
		{ Type = "players", Name = "players", Description = "who gets it: you, if left out", Optional = true },
	},
}
