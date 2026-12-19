-- The door at the top of the screen (LobbyController): sends whoever presses it back to the main menu place.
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

-- Called by LobbyController.
function LobbyService.leave(self, player: Player)
	if leaving[player] then
		return
	end
	leaving[player] = true
	local ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, MENU_PLACE, { player })
	if not ok then
		warn(`Couldn't send {player.Name} to the lobby: {problem}`)
		failed(self, player)
		return
	end
	task.delay(GIVE_UP, failed, self, player)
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
