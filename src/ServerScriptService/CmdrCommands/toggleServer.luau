local ServerScriptService = game:GetService("ServerScriptService")

local TIDY_TIME = 2 -- seconds a script gets to put things back, as destroying it stops it on the spot

-- What each cheat is called in Modules, and the words for the player
local CHEATS: { [string]: { script: string, about: string } } = {
	aimbot = { script = "Aimbot", about = "hold a gun and it aims at the nearest enemy you can see" },
	esp = { script = "Esp", about = "enemies show through walls, with their name, health and distance" },
	triggerbot = { script = "Triggerbot", about = "with an enemy under the crosshair, it fires the gun's remote by itself" },
	triggerbot2 = { script = "Triggerbot", about = "with an enemy under the crosshair, it pulls the trigger" },
	nospread = { script = "NoSpread", about = "your shots say they have no spread" },
}

-- Puts a LocalScript on the player's client, or takes it away again. It sits in a ScreenGui because that can stay
-- in PlayerGui when they respawn.
return function(context, thing: string): string
	local cheat = CHEATS[thing]
	local playerGui = context.Executor:FindFirstChildOfClass("PlayerGui")
	if not cheat then
		return `There is no "{thing}" to turn on.`
	elseif not playerGui then
		return "You haven't finished loading."
	end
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
