-- With FLAGS.GUN_GAME (the menu's gun game 1v1): everyone has one gun, and every kill moves them to the next gun of a
-- ladder (the same for everyone, in a random order that is drawn again each game). A kill with the last gun wins; then it starts over. The level is on the player as
-- GunGameLevel / GunGameMax (GunGameController shows it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared.Held)
local FLAGS = require(Shared.FLAGS)
local GunConfig = require(Shared.GunConfig)
local GunModels = require(Shared.GunModels)
local Roster = require(script.Parent.Parent.Modules.Roster)
local KillFeedService = require(script.Parent.KillFeedService)
local LoadoutService = require(script.Parent.LoadoutService)

local MAINS = 8 -- guns of the ladder that are main weapons, then the sidearms
local RESTART_TIME = 7 -- seconds the winner is shown before it starts over

local GunGameService = {
	onWon = nil :: ((Player) -> ())?, -- set by HistoryService: this player has won
	onRestart = nil :: (() -> ())?, -- and everyone is about to start over
}

local ladder: { string } = {}
local level: { [any]: number } = {}
local rng = Random.new()

local function build()
	local mains, sidearms = {}, {}
	for _, model in ReplicatedStorage.Assets.Models.Guns:GetDescendants() do
		local cfg = model:IsA("Model") and GunModels.Categories[model.Parent.Name] and GunConfig[model.Name]
		if cfg then
			table.insert(if cfg.Slot == "Main" then mains else sidearms, model.Name)
		end
	end
	local function shuffle(list: { string })
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
	end
	shuffle(mains)
	shuffle(sidearms)
	ladder = {}
	for i = 1, math.min(MAINS, #mains) do
		table.insert(ladder, mains[i])
	end
	for _, gun in sidearms do
		table.insert(ladder, gun)
	end
	shuffle(ladder) -- mains and sidearms in any order
end

local function show(player: any)
	player:SetAttribute("GunGameLevel", level[player])
	player:SetAttribute("GunGameMax", #ladder)
end

-- Gives them the gun of their level, in their hands.
local function arm(player: any)
	local gunType = ladder[level[player]]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not gunType or not humanoid or humanoid.Health <= 0 then
		return
	end
	local tool = LoadoutService:give(player, gunType)
	if tool then
		Held.equip(player, tool)
	end
end

function GunGameService.init(self)
	if not FLAGS.GUN_GAME then
		return
	end
	build()
	self.networker = Networker.server.new("GunGameService", self, {})
	-- what a new life starts with (LoadoutService asks)
	LoadoutService.ladderGun = function(player: any): string?
		level[player] = level[player] or 1
		show(player)
		return ladder[level[player]]
	end
	KillFeedService:onKilled(function(_victim: any, killer: any, _body: Model)
		if not killer or killer == _victim or not level[killer] then
			return
		end
		if level[killer] >= #ladder then
			self.networker:fireAll("won", killer.DisplayName)
			if self.onWon then
				self.onWon(killer)
			end
			task.wait(RESTART_TIME)
			if self.onRestart then
				self.onRestart()
			end
			build() -- a new order every game
			for _, player in Roster.all() do
				level[player] = 1
				show(player)
				arm(player)
			end
			return
		end
		level[killer] += 1
		show(killer)
		arm(killer)
	end)
	Players.PlayerRemoving:Connect(function(player)
		level[player] = nil
	end)
end

return GunGameService
