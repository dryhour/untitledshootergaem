-- The Play and Practice buttons. Players in this server who queue are sent together to a new server
-- of the game place; Practice sends one player alone. Teleporting doesn't work in Studio.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Config = require(ReplicatedStorage.Shared.MenuConfig)

local QueueService = {}

local queue: { Player } = {}
local counting = false

local function teleport(self, players: { Player }, mode: string)
	for _, player in players do
		self.networker:fire(player, "state", "teleporting")
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({ mode = mode })
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, Config.GamePlaceId, players, options)
	if not ok then
		warn(`Teleport failed: {err}`)
		for _, player in players do
			if player.Parent then
				self.networker:fire(player, "state", "failed")
			end
		end
	end
end

local function update(self)
	for _, player in queue do
		self.networker:fire(player, "state", "queued", #queue, Config.MaxPlayers)
	end
	if counting or #queue < Config.MinPlayers then
		return
	end
	counting = true
	task.delay(Config.Countdown, function()
		counting = false
		if #queue < Config.MinPlayers then
			return
		end
		local players = {}
		while #queue > 0 and #players < Config.MaxPlayers do
			table.insert(players, table.remove(queue, 1) :: Player)
		end
		update(self) -- whoever didn't fit
		teleport(self, players, "match")
	end)
end

local function leave(self, player: Player): boolean
	local index = table.find(queue, player)
	if index then
		table.remove(queue, index)
		update(self)
	end
	return index ~= nil
end

function QueueService.toggle(self, player: Player)
	if leave(self, player) then
		self.networker:fire(player, "state", "idle")
	else
		table.insert(queue, player)
		update(self)
	end
end

function QueueService.practice(self, player: Player)
	leave(self, player)
	teleport(self, { player }, "practice")
end

function QueueService.init(self)
	self.networker = Networker.server.new("QueueService", self, { self.toggle, self.practice })
	Players.PlayerRemoving:Connect(function(player)
		leave(self, player)
	end)
end

return QueueService
