-- Gives each bot a play style (BotConfig.Styles), and works out what its level comes to with it.
local BotConfig = require(script.Parent.BotConfig)

local BotStyles = {}

-- Never changed by a style: how good a bot is (the difficulty), and what its team does together.
local FIXED = {
	"reaction", "headChance", "aimError", "spray", "aimTime", "turnSpeed", "tracking", "fireCone", "trackLag", "vision", "fov", "hearSteps", "stepBlur",
	"teamRetake", "trade", "callOff", "lurkChance", "executeDelay", "rotateDelay",
}
-- The ones that are chances: a style takes them no higher than this (unless the level does already).
local CHANCES = { "checkCorner", "ratChance", "lastRat", "flankChance", "utility", "swapSidearm", "coverReload", "backOff" }
local HIGHEST = 0.95

-- The name of a style for a new bot: one of those the fewest of `others` (styles of the bots on its team) have.
function BotStyles.deal(others: { string }, rng: Random): string
	local counts, fewest = {}, math.huge
	for name in BotConfig.Styles do
		counts[name] = 0
	end
	for _, name in others do
		counts[name] = (counts[name] or 0) + 1
	end
	for name in BotConfig.Styles do
		fewest = math.min(fewest, counts[name])
	end
	local options = {}
	for name in BotConfig.Styles do
		if counts[name] == fewest then
			table.insert(options, name)
		end
	end
	table.sort(options)
	return options[rng:NextInteger(1, #options)]
end

-- `level` (one of BotConfig.Levels) as a bot with that style plays it.
function BotStyles.apply(level: any, name: string): any
	local mine = table.clone(level)
	for key, times in BotConfig.Styles[name].Level do
		local base = level[key]
		if type(base) ~= "number" or table.find(FIXED, key) then
			warn(`BotStyles: {name} can't change {key}`)
			continue
		end
		mine[key] = base * times
		if table.find(CHANCES, key) then
			mine[key] = math.min(mine[key], math.max(HIGHEST, base))
		elseif key == "burst" then
			mine[key] = math.max(math.round(mine[key]), 1)
		end
	end
	return mine
end

return BotStyles
