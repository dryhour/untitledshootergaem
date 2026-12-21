-- Keeps each player's settings (the Settings panel: volume and mouse sensitivities) in a data store, so they
-- come back next time. The client sends them when they change and asks for them when it starts.
-- Without data stores (Studio with API access off) they last only as long as the session.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local CrosshairSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrosshairSettings"))
local MinimapSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MinimapSettings"))
local KnifeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KnifeConfig"))
local Networker = require(ReplicatedStorage.Packages.Networker)

local STORE = "PlayerSettings"
local WRITE_AFTER = 6 -- seconds after the last change before it is written
local LIMITS = {
	volume = { 0, 1 },
	hip = { Sensitivity.MinHip, Sensitivity.MaxHip },
	aim = { Sensitivity.MinAim, Sensitivity.MaxAim },
	map = { Sensitivity.MinMap, Sensitivity.MaxMap },
	mapzoom = { MinimapSettings.MinZoom, MinimapSettings.MaxZoom },
	mapmode = { 0, 1 }, -- 1 zoomed, 0 fixed
	mapsize = { MinimapSettings.MinSize, MinimapSettings.MaxSize },
	xlength = { CrosshairSettings.MinLength, CrosshairSettings.MaxLength },
	xthick = { CrosshairSettings.MinThickness, CrosshairSettings.MaxThickness },
	xgap = { CrosshairSettings.MinGap, CrosshairSettings.MaxGap },
	xalpha = { 0, 1 },
	xdot = { 0, 1 },
	vignette = { 0, 1 }, -- 1 on
	xcolor = { 1, #CrosshairSettings.COLORS },
	knife = { 1, #KnifeConfig.Skins }, -- which of KnifeConfig.Skins
}

local SettingsService = {
	networker = nil :: any,
	changed = nil :: ((player: Player, name: string) -> ())?, -- called when one of their settings changes or is loaded
}

local store: DataStore? = nil
local values: { [Player]: { [string]: number } } = {} -- once loaded
local waiting: { [Player]: boolean } = {} -- asked for them before they were loaded
local dirty: { [Player]: number } = {} -- changed and not written yet; counts the changes

-- "User_" and the user id, so their data can be found and deleted if they ask.
local function keyOf(userId: number): string
	return "User_" .. userId
end

local function write(player: Player, userId: number, data: { [string]: number })
	if not store then
		return
	end
	local ok, err = pcall(function()
		local into = store :: DataStore
		into:SetAsync(keyOf(userId), data, { userId })
	end)
	if not ok then
		warn(`SettingsService: couldn't save {player.Name}'s settings: {err}`)
	end
end

local function load(player: Player)
	local data = nil
	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return (store :: DataStore):GetAsync(keyOf(player.UserId))
			end)
			if ok then
				data = result
				break
			end
			if attempt == 3 then
				warn(`SettingsService: couldn't load {player.Name}'s settings: {result}`)
			end
			task.wait(attempt)
		end
	end
	if not player.Parent then
		return
	end
	local clean = {}
	if typeof(data) == "table" then
		for name, range in LIMITS do
			local value = data[name]
			if type(value) == "number" and value == value then
				clean[name] = math.clamp(value, range[1], range[2])
			end
		end
	end
	values[player] = clean
	if SettingsService.changed then
		for name in clean do
			task.spawn(SettingsService.changed :: any, player, name)
		end
	end
	if waiting[player] then
		waiting[player] = nil
		SettingsService.networker:fire(player, "loaded", clean)
	end
end

-- Called by the Settings panel when it starts: their saved settings, once they are loaded.
function SettingsService.ready(self, player: Player)
	if values[player] then
		self.networker:fire(player, "loaded", values[player])
	else
		waiting[player] = true
	end
end

-- Called by the Settings panel: all its values, after a change.
function SettingsService.save(_self, player: Player, sent: any)
	local mine = values[player]
	if not mine or typeof(sent) ~= "table" then
		return
	end
	for name, range in LIMITS do
		local value = sent[name]
		if type(value) == "number" and value == value then
			local was = mine[name]
			mine[name] = math.clamp(value, range[1], range[2])
			if mine[name] ~= was and SettingsService.changed then
				task.spawn(SettingsService.changed :: any, player, name)
			end
		end
	end
	local count = (dirty[player] or 0) + 1
	dirty[player] = count
	task.delay(WRITE_AFTER, function()
		if dirty[player] == count and values[player] then
			dirty[player] = nil
			write(player, player.UserId, table.clone(values[player]))
		end
	end)
end

-- One of their settings, if they have it and it has been loaded.
function SettingsService.get(_self, player: Player, name: string): number?
	local mine = values[player]
	return mine and mine[name]
end

function SettingsService.init(self)
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE)
	end)
	store = if ok then result else nil
	self.networker = Networker.server.new("SettingsService", self, { self.ready, self.save })
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local data = values[player]
		if dirty[player] and data then
			write(player, player.UserId, data)
		end
		values[player], waiting[player], dirty[player] = nil, nil, nil
	end)
	game:BindToClose(function()
		for player, data in values do
			if dirty[player] then
				dirty[player] = nil
				task.spawn(write, player, player.UserId, data)
			end
		end
		task.wait(2)
	end)
end

return SettingsService
