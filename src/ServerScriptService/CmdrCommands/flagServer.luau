local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared.FLAGS)

local AT_ONCE = { FOG_OF_WAR = true, SERVER_AUTHORITY = true } -- read again many times a second
local AT_START = { TEAMS_ENABLED = true, MATCHES_ENABLED = true, ABILITY_TEST_MODE = true, TUTORIAL_TEST_MODE = true } -- only read as the server starts

return function(_context, name: string, text: string): string
	name = string.upper(name)
	if FLAGS.DEFAULTS[name] == nil then
		return `There is no flag called {name}. Try "flags".`
	end
	if AT_START[name] then
		return `{name} is only read when the server starts; change it in Shared/FLAGS.`
	end
	local default = FLAGS.DEFAULTS[name]
	local value: any
	if type(default) == "number" then
		value = tonumber(text)
		if not value then
			return `{name} takes a number.`
		end
	else
		local word = string.lower(text)
		if word ~= "true" and word ~= "false" then
			return `{name} takes true or false.`
		end
		value = word == "true"
	end
	Shared.FLAGS:SetAttribute(name, value)
	return `{name} = {tostring(value)} ({if AT_ONCE[name] then "at once" else "takes effect from the next spawn"})`
end
