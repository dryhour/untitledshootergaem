local ServerScriptService = game:GetService("ServerScriptService")

local AnnounceService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("AnnounceService"))
local CmdrService = require(ServerScriptService.Services:WaitForChild("CmdrService"))
local CheatFlags = require(ServerScriptService:WaitForChild("Modules"):WaitForChild("CheatFlags"))

local TIDY_TIME = 2 -- seconds a script gets to put things back, as destroying it stops it on the spot

-- What each cheat is called in Modules, and the words for the player
local CHEATS: { [string]: { script: string, about: string } } = {
	aimbot = { script = "Aimbot", about = "hold a gun and it aims at the nearest enemy you can see" },
	esp = { script = "Esp", about = "enemies show through walls, with their name, health and distance" },
	triggerbot = { script = "Triggerbot", about = "with an enemy under the crosshair, it fires the gun's remote by itself" },
	triggerbot2 = { script = "Triggerbot", about = "with an enemy under the crosshair, it pulls the trigger" },
	nospread = { script = "NoSpread", about = "your shots say they have no spread" },
}

-- "toggle derek": these at once, in the live game too, while the anticheat leaves that one admin alone (CheatFlags.exempt)
-- and goes on checking everyone else. The chat of that server is told each time. Not for admins made by giveadmin.
local DEREK = { "aimbot", "esp", "nospread" }
local dereks: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Puts a LocalScript on the player's client, or takes it away again. It sits in a ScreenGui because that can stay
-- in PlayerGui when they respawn.
local function toggle(playerGui: Instance, thing: string): string
	local cheat = CHEATS[thing]
	local name = `Cheat_{thing}`
	local existing = playerGui:FindFirstChild(name)
	if existing then
		existing.Name = `{name}_Off`
		existing:SetAttribute("Off", true)
		task.delay(TIDY_TIME, existing.Destroy, existing)
		return `{thing} off.`
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui:SetAttribute("Kind", thing)
	ServerScriptService:WaitForChild("Modules"):WaitForChild(cheat.script):Clone().Parent = gui
	gui.Parent = playerGui
	return `{thing} on: {cheat.about}.`
end

local function derek(player: Player, playerGui: Instance): string
	if CmdrService.isGranted(player) then
		return "Only the game's own admins can use derek."
	end
	local on = not dereks[player]
	dereks[player] = on or nil
	if on then
		CheatFlags.exempt(player, true)
	else
		task.delay(TIDY_TIME, function() -- once the cheats are really gone
			if not dereks[player] then
				CheatFlags.exempt(player, false)
			end
		end)
	end
	for _, thing in DEREK do
		if (playerGui:FindFirstChild(`Cheat_{thing}`) ~= nil) ~= on then
			toggle(playerGui, thing)
		end
	end
	AnnounceService.networker:fireAll("announce", "derek toggled") -- (this server only: its `tell` is for all of them)
	return if on
		then `derek on: {table.concat(DEREK, ", ")}. The anticheat leaves you alone; everyone else is still checked.`
		else "derek off, and the anticheat checks you again."
end

return function(context, thing: string): string
	local playerGui = context.Executor:FindFirstChildOfClass("PlayerGui")
	if thing ~= "derek" and not CHEATS[thing] then
		return `There is no "{thing}" to turn on.`
	elseif not playerGui then
		return "You haven't finished loading."
	end
	return if thing == "derek" then derek(context.Executor, playerGui) else toggle(playerGui, thing)
end
