-- The door at the top of the screen (LobbyController): sends whoever presses it back to the main menu place.
-- MatchService sends everyone there when someone doesn't load in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local MENU_PLACE = 90881652790568
local GIVE_UP = 20 -- seconds after which someone who is still here may try again

local leaving: { [Player]: boolean } = {} -- on their way already

local LobbyService = { networker = nil :: any }

local function failed(self, player: Player)
	if leaving[player] then
		leaving[player] = nil
		self.networker:fire(player, "failed")
	end
end

-- Sends these players, together, to the same server of the menu.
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
	local ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, MENU_PLACE, going)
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

-- Called by LobbyController.
function LobbyService.leave(self, player: Player)
	self:send({ player })
end

function LobbyService.init(self)
	self.networker = Networker.server.new("LobbyService", self, { self.leave })
	TeleportService.TeleportInitFailed:Connect(function(player, _result, message)
		if leaving[player] then
			warn(`Couldn't send {player.Name} to the lobby: {message}`)
			failed(self, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
	end)
end

return LobbyService
