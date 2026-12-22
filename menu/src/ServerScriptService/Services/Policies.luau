-- What Roblox's rules for a player's region allow. Until it is known (or if asking fails), nothing is.
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")

local Policies = {}

local known: { [Player]: { random: boolean, trade: boolean } } = {}

Players.PlayerRemoving:Connect(function(player)
	known[player] = nil
end)

-- Finds out, if it isn't known yet. Yields.
function Policies.load(player: Player)
	if known[player] then
		return
	end
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not ok then
		warn(`Couldn't get {player.Name}'s policy: {info}`)
	elseif player.Parent then
		known[player] = {
			random = info.ArePaidRandomItemsRestricted == false,
			trade = info.IsPaidItemTradingAllowed == true,
		}
	end
end

-- Whether they may buy crates.
function Policies.randomItems(player: Player): boolean
	return known[player] ~= nil and known[player].random
end

-- Whether they may trade what came out of one.
function Policies.trading(player: Player): boolean
	return known[player] ~= nil and known[player].trade
end

return Policies
