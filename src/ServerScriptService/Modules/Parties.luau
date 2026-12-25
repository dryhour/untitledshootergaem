-- Who came to this server as a party: the menu's QueueService says so as it sends them. Its leader, or whoever leads it
-- now that the leader has gone, is on each member as the attribute LeaderAttribute (a UserId); nobody else has it.
-- LobbyService sends a party back together, and the menu's PartyService puts it together again there.
local Players = game:GetService("Players")

local Parties = {}

Parties.LeaderAttribute = "PartyLeader"

local left: { [Player]: boolean } = {} -- of their own accord, though still here for a moment

-- Which party they came in, or nil if they came alone.
function Parties.cameIn(player: Player): number?
	local ok, data = pcall(player.GetJoinData, player)
	local teleport = if ok and data then data.TeleportData else nil
	local parties = if type(teleport) == "table" then teleport.parties else nil
	local party = if type(parties) == "table" then parties[tostring(player.UserId)] else nil
	return if type(party) == "number" then party else nil
end

-- Whoever leads their party now, or nil if they are in none.
function Parties.leader(player: Player): number?
	return player:GetAttribute(Parties.LeaderAttribute) :: number?
end

-- Everyone here in their party, themselves included; only them if they are in none.
function Parties.members(player: Player): { Player }
	local leader = Parties.leader(player)
	if not leader then
		return { player }
	end
	local list = {}
	for _, other in Players:GetPlayers() do
		if Parties.leader(other) == leader then
			table.insert(list, other)
		end
	end
	return list
end

local function refresh(without: Player?)
	local groups: { [number]: { Player } } = {}
	for _, player in Players:GetPlayers() do
		local party = if player == without or left[player] then nil else Parties.cameIn(player)
		if party then
			groups[party] = groups[party] or {}
			table.insert(groups[party], player)
		elseif player ~= without then
			player:SetAttribute(Parties.LeaderAttribute, nil)
		end
	end
	for party, members in groups do
		local leader: number? = nil
		if #members > 1 then
			leader = members[1].UserId
			for _, member in members do
				if member.UserId == party then
					leader = party
				end
			end
		end
		for _, member in members do
			member:SetAttribute(Parties.LeaderAttribute, leader)
		end
	end
end

function Parties.leave(player: Player)
	left[player] = true
	refresh()
end

-- They couldn't go after all.
function Parties.rejoin(player: Player)
	if left[player] then
		left[player] = nil
		refresh()
	end
end

function Parties.start()
	Players.PlayerAdded:Connect(function()
		refresh()
	end)
	Players.PlayerRemoving:Connect(function(player)
		left[player] = nil
		refresh(player)
	end)
	refresh()
end

return Parties
