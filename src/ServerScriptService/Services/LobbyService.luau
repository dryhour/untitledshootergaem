-- The door at the top of the screen (LobbyController): sends whoever presses it back to the main menu place.
-- The leader of a party takes all of it along; anyone else in one leaves it, and goes alone (Modules/Parties).
-- MatchService sends everyone there when someone doesn't load in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Parties = require(script.Parent.Parent.Modules.Parties)

local MENU_PLACE = 90881652790568
local GIVE_UP = 20 -- seconds after which someone who is still here may try again

local leaving: { [Player]: boolean } = {} -- on their way already

local LobbyService = { networker = nil :: any }

local function failed(self, player: Player)
	if leaving[player] then
		leaving[player] = nil
		Parties.rejoin(player)
		self.networker:fire(player, "failed")
	end
end

-- Sends these players, together, to the same server of the menu. Parties among them are still parties there.
function LobbyService.send(self, players: { Player })
	local going: { Player } = {}
	for _, player in players do
		if player.Parent and not leaving[player] then
			leaving[player] = true
			table.insert(going, player)
		end
	end
	if #going == 0 then
		return
	end
	local parties: { [string]: number } = {} -- by UserId, whose party they are in (the menu's PartyService)
	for _, player in going do
		self.networker:fire(player, "going")
		local leader = Parties.leader(player)
		if leader then
			parties[tostring(player.UserId)] = leader
		end
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ parties = parties })
	local ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, MENU_PLACE, going, options)
	if not ok then
		warn(`Couldn't send {#going} to the lobby: {problem}`)
	end
	for _, player in going do
		if ok then
			task.delay(GIVE_UP, failed, self, player)
		else
			failed(self, player)
		end
	end
end

-- Whether they are on their way to the menu, which isn't losing their connection (MatchService).
function LobbyService.isLeaving(_self, player: Player): boolean
	return leaving[player] == true
end

-- Called by LobbyController.
function LobbyService.leave(self, player: Player)
	if leaving[player] then
		return
	end
	local leader = Parties.leader(player)
	if leader == player.UserId then
		self:send(Parties.members(player))
		return
	end
	if leader then
		Parties.leave(player)
	end
	self:send({ player })
end

function LobbyService.init(self)
	self.networker = Networker.server.new("LobbyService", self, { self.leave })
	Parties.start()
	TeleportService.TeleportInitFailed:Connect(function(player, _result, message)
		if leaving[player] then
			warn(`Couldn't send {player.Name} to the lobby: {message}`)
			failed(self, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		task.delay(1, function() -- not at once: MatchService asks about it as they go
			leaving[player] = nil
		end)
	end)
end

return LobbyService
