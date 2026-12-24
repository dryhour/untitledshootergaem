-- Hands out guns. Nothing sits in StarterPack: players get Modules/Loadout when they spawn, and any
-- server script can call LoadoutService:give(player, "Uzi") or LoadoutService:take(player, "Uzi").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = script.Parent.Parent:WaitForChild("Modules")
local GunBuilder = require(Modules.GunBuilder)
local Loadout = require(Modules.Loadout)
local SkinLook = require(Modules.SkinLook)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attachments = require(Shared.Attachments)
local FLAGS = require(Shared.FLAGS)
local GunConfig = require(Shared.GunConfig)
local GunModels = require(Shared.GunModels)
local GrenadeService = require(script.Parent.GrenadeService)
local SkinService = require(script.Parent.SkinService)
local Roster = require(Modules.Roster)

local RANDOM_SLOTS = { "Main", "Sidearm" } -- one random gun of each, in hotbar order (see Slot in GunConfig)
local rng = Random.new()

local LoadoutService = {
	kit = nil :: ((any) -> ())?, -- set by MatchService: what they have bought
	ladderGun = nil :: ((any) -> string?)?, -- set by GunGameService
	main = nil :: ((any) -> string?)?, -- set by DeathmatchService: the main gun they chose, if they did
	knife = nil :: ((any) -> ())?, -- set by KnifeService: gives them theirs
}

local built: { [string]: Tool } = {} -- finished guns, ready to copy

local function find(place: Instance?, gunType: string): Tool?
	if place then
		for _, tool in place:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("GunType") == gunType then
				return tool
			end
		end
	end
	return nil
end

local function owned(player: Player, gunType: string): Tool?
	return find(player:FindFirstChildOfClass("Backpack"), gunType) or find(player.Character, gunType)
end

-- The guns for a new life: the Loadout, or with RANDOM_GUNS_ENABLED a random one for each slot.
local function spawnGuns(): { string }
	if not FLAGS.RANDOM_GUNS_ENABLED then
		return Loadout
	end
	local choices: { [string]: { string } } = {}
	for _, slot in RANDOM_SLOTS do
		choices[slot] = {}
	end
	for _, model in ReplicatedStorage.Assets.Models.Guns:GetDescendants() do
		local cfg = model:IsA("Model") and GunModels.Categories[model.Parent.Name] and GunConfig[model.Name]
		if cfg then
			table.insert(choices[cfg.Slot], model.Name)
		end
	end
	local guns = {}
	for _, slot in RANDOM_SLOTS do
		if #choices[slot] > 0 then
			table.insert(guns, choices[slot][rng:NextInteger(1, #choices[slot])])
		end
	end
	return guns
end

-- Puts a gun in the player's backpack and returns it. They never get the same gun twice. To put
-- attachments on it, see AttachmentService. It has their skin for it on; `skin` is another one instead (one picked up
-- keeps its own), or false for none.
function LoadoutService.give(_self, player: Player, gunType: string, skin: (number | false)?): Tool?
	local existing = owned(player, gunType)
	if existing then
		return existing
	end
	local source = built[gunType] or GunBuilder:build(gunType)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not source or not backpack then
		return nil
	end
	built[gunType] = source
	-- one main weapon and one sidearm: this one takes the old one's place
	local slot = GunConfig[gunType].Slot
	for _, place in { backpack, player.Character :: any } :: { Instance } do
		for _, other in place:GetChildren() do
			local kind = other:IsA("Tool") and other:GetAttribute("GunType")
			if kind and GunConfig[kind].Slot == slot then
				other:Destroy()
			end
		end
	end
	local tool = source:Clone()
	local on = if skin == nil then SkinService:gun(player, gunType) else skin
	if on then
		SkinLook.apply(tool, on)
	end
	tool.Parent = backpack
	return tool
end

function LoadoutService.take(_self, player: Player, gunType: string)
	local tool = owned(player, gunType)
	if tool then
		tool:Destroy()
	end
end

function LoadoutService.init(self)
	local function giveGuns(player: Player)
		if self.kit then
			self.kit(player) -- in a match, what they have bought (MatchService), instead of all this
			return
		end
		local ladderGun = if FLAGS.GUN_GAME and LoadoutService.ladderGun then (LoadoutService.ladderGun :: any)(player) else nil
		local guns: { string } = if ladderGun then { ladderGun } else spawnGuns()
		local main = if not ladderGun and self.main then self.main(player) else nil
		if main then
			guns = table.clone(guns)
			for index, gunType in guns do
				if GunConfig[gunType].Slot == GunConfig[main].Slot then
					guns[index] = main
				end
			end
		end
		for _, gunType in guns do
			self:give(player, gunType)
		end
		local shield = tonumber(FLAGS.SPAWN_SHIELD) or 0
		if shield > 0 and player.Character then
			player.Character:SetAttribute("Shield", shield) -- every life
		end
		if not ladderGun then
			GrenadeService:give(player) -- after the guns, so it comes last on the hotbar
		end
	end
	local function onSpawn(player: Player)
		player:WaitForChild("Backpack")
		giveGuns(player)
		if LoadoutService.knife then
			(LoadoutService.knife :: any)(player)
		end
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			onSpawn(player)
		end)
		if player.Character then
			task.spawn(onSpawn, player)
		end
	end
	-- their skins came after their guns did: put on the ones they have already
	table.insert(SkinService.changed, function(player: Player)
		for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } :: { any } do
			for _, tool in if place then place:GetChildren() else {} do
				local gunType = tool:IsA("Tool") and tool:GetAttribute("GunType")
				local skin = gunType and SkinService:gun(player, gunType)
				if skin and tool:GetAttribute(SkinLook.Attribute) ~= skin then
					tool:SetAttribute(SkinLook.Attribute, skin)
					GunBuilder:refit(tool, Attachments.on(tool)) -- made again, so that whoever shows it does too
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	Roster.onAdded(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return LoadoutService
