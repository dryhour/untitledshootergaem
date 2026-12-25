-- Keeps each player's settings (the Settings panel: volume, mouse sensitivities and so on) and their crosshairs (the
-- crosshair editor) in a data store, so they come back next time. The client sends them when they change and asks for them when it starts.
-- Without data stores (Studio with API access off) they last only as long as the session.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sensitivity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sensitivity"))
local CrosshairSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrosshairSettings"))
local MinimapSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MinimapSettings"))
local ViewmodelSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ViewmodelSettings"))
local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Networker = require(ReplicatedStorage.Packages.Networker)

local STORE = "PlayerSettings"
local WRITE_AFTER = 6 -- seconds after the last change before it is written
local LIMITS = {
	volume = { 0, 1 }, -- the master volume, and those of the groups under it (Shared/Volume)
	music = { 0, 1 },
	sfx = { 0, 1 },
	ambient = { 0, 1 },
	ui = { 0, 1 },
	hip = { Sensitivity.MinHip, Sensitivity.MaxHip },
	aim = { Sensitivity.MinAim, Sensitivity.MaxAim },
	map = { Sensitivity.MinMap, Sensitivity.MaxMap },
	mapzoom = { MinimapSettings.MinZoom, MinimapSettings.MaxZoom },
	mapsize = { MinimapSettings.MinSize, MinimapSettings.MaxSize },
	viewside = { ViewmodelSettings.MinSide, ViewmodelSettings.MaxSide },
	gi = { 1, 3 }, -- the GI quality (Shared/GlobalIllumSettings): low, medium, high
}
-- The ones that are only on or off
local SWITCHES = { "mapmode", "callouts", "vignette" } -- mapmode: on is zoomed in on you, off the whole map; callouts: MinimapSettings
for name in ComfortSettings do
	table.insert(SWITCHES, name)
end

-- (Crosshairs used to be six numbers among these: CrosshairSettings.fromOld.)
local CROSSHAIR = "crosshair" -- where they are kept, next to the numbers
local KEYBINDS = "keybinds" -- and the keys that were changed (Shared/Keybinds)

local SettingsService = {
	networker = nil :: any,
}

-- Puts the numbers and the switches of `from` that are what they should be in `into`.
local function take(from: { [string]: any }, into: { [string]: any })
	for name, range in LIMITS do
		local value = from[name]
		if type(value) == "number" and value == value then
			into[name] = math.clamp(value, range[1], range[2])
		end
	end
	for _, name in SWITCHES do
		local value = from[name]
		if type(value) == "boolean" then
			into[name] = value
		elseif type(value) == "number" then
			into[name] = value >= 0.5 -- saved when they were sliders from 0 to 1
		end
	end
end

local store: DataStore? = nil
local values: { [Player]: { [string]: any } } = {} -- once loaded: the numbers, the switches, and the crosshairs
local waiting: { [Player]: boolean } = {} -- asked for them before they were loaded
local dirty: { [Player]: number } = {} -- changed and not written yet; counts the changes

-- "User_" and the user id, so their data can be found and deleted if they ask.
local function keyOf(userId: number): string
	return "User_" .. userId
end

local function write(player: Player, userId: number, data: { [string]: any })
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

-- Those spectating them see the crosshair they use.
local function showCrosshair(player: Player, saved: CrosshairSettings.Saved)
	player:SetAttribute(CrosshairSettings.Attribute, CrosshairSettings.encode(saved.Profiles[saved.Selected].Look))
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
	local clean: { [string]: any } = {}
	if typeof(data) == "table" then
		take(data, clean)
		clean[KEYBINDS] = Keybinds.clean(data[KEYBINDS])
	end
	local saved = if typeof(data) == "table" then CrosshairSettings.unpack(data[CROSSHAIR]) or CrosshairSettings.fromOld(data) else nil
	if saved then
		clean[CROSSHAIR] = CrosshairSettings.pack(saved)
		showCrosshair(player, saved)
	end
	values[player] = clean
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

-- Has it all written, WRITE_AFTER seconds after the last change.
local function writeSoon(player: Player)
	local count = (dirty[player] or 0) + 1
	dirty[player] = count
	task.delay(WRITE_AFTER, function()
		if dirty[player] == count and values[player] then
			dirty[player] = nil
			write(player, player.UserId, table.clone(values[player]))
		end
	end)
end

-- Called by the crosshair editor: all their profiles, after a change (CrosshairSettings.pack).
function SettingsService.saveCrosshair(_self, player: Player, sent: any)
	local mine = values[player]
	local saved = CrosshairSettings.unpack(sent)
	if not mine or not saved then
		return
	end
	mine[CROSSHAIR] = CrosshairSettings.pack(saved)
	showCrosshair(player, saved)
	writeSoon(player)
end

-- Called by the keybind editor: every key that isn't as it comes, after a change (Keybinds.pack).
function SettingsService.saveKeybinds(_self, player: Player, sent: any)
	local mine = values[player]
	if not mine or typeof(sent) ~= "table" then
		return
	end
	mine[KEYBINDS] = Keybinds.clean(sent)
	writeSoon(player)
end

-- Called by the Settings panel: all its values, after a change.
function SettingsService.save(_self, player: Player, sent: any)
	local mine = values[player]
	if not mine or typeof(sent) ~= "table" then
		return
	end
	take(sent, mine)
	writeSoon(player)
end

-- One of their settings, if they have it and it has been loaded.
function SettingsService.get(_self, player: Player, name: string): (number | boolean)?
	local mine = values[player]
	return mine and mine[name]
end

function SettingsService.init(self)
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE)
	end)
	store = if ok then result else nil
	self.networker = Networker.server.new("SettingsService", self, { self.ready, self.save, self.saveCrosshair, self.saveKeybinds })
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
