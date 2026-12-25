-- Settings that can be watched. SettingState.new takes a table of settings and gives one back that is used the same way
-- (Sensitivity.hip, Sensitivity.hip = 2), but keeps each value in a Vide source. What SettingState.watch is given runs
-- at once, and then again each time a setting that it read is changed: nothing has to look every frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vide = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Vide")) :: any

local SettingState = {}

-- Functions among them stay as they are.
function SettingState.new<T>(values: T): T
	local sources: { [string]: any } = {}
	local others: { [string]: any } = {}
	for name, value in values :: any do
		if type(value) == "function" then
			others[name] = value
		else
			sources[name] = Vide.source(value)
		end
	end
	return setmetatable(others, {
		__index = function(_, name: string): any
			local source = sources[name]
			if source then
				return source()
			end
			return nil
		end,
		__newindex = function(_, name: string, value: any)
			local source = sources[name]
			if not source then
				error(`there is no setting called {name}`, 2)
			end
			source(value) -- (the same value again tells nobody)
		end,
		-- for name, value in settings do
		__iter = function(): any
			local now = table.clone(others)
			setmetatable(now, nil)
			for name, source in sources do
				now[name] = source()
			end
			return next, now
		end,
	} :: any) :: any
end

-- Runs `look` now and whenever a setting it read changes. It mustn't wait for anything. Returns what stops it.
function SettingState.watch(look: () -> ()): () -> ()
	return (Vide.root(function()
		Vide.effect(look)
	end))
end

return SettingState
