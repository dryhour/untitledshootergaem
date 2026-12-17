local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared.FLAGS)

local AT_START = { TEAMS_ENABLED = true, MATCHES_ENABLED = true, ABILITY_TEST_MODE = true } -- only read as the server starts

return function(_context, name: string, on: boolean): string
	name = string.upper(name)
	if FLAGS.DEFAULTS[name] == nil then
		return `There is no flag called {name}. Try "flags".`
	end
	if AT_START[name] then
		return `{name} is only read when the server starts; change it in Shared/FLAGS.`
	end
	Shared.FLAGS:SetAttribute(name, on)
	return `{name} = {tostring(on)} (takes effect from the next spawn)`
end
