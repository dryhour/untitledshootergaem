-- Whether two players are friends on Roblox, asked by the server: what a client says about it is never used.
local Friends = {}

-- Yields. False if it can't be found out.
function Friends.are(player: Player, userId: number): boolean
	local ok, friends = pcall(player.IsFriendsWithAsync, player, userId)
	if ok and friends then
		return true
	end
	-- that answer is kept for a while, so two who have only just become friends are looked for here as well
	local found, here = pcall(player.GetFriendsInServerAsync, player)
	if found then
		for _, friend in here :: { Player } do
			if friend.UserId == userId then
				return true
			end
		end
	end
	return false
end

return Friends
