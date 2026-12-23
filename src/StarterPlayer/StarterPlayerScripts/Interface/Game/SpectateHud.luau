-- Who you are watching (SpectateController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Hud = require(script.Parent.Hud)

local HINTS = { Keys = "CLICK TO SWITCH", Pad = "LB / RB TO SWITCH", Touch = "NEXT / BACK TO SWITCH" }

local SpectateHud = {}

-- `name` nil hides it; `canSwitch` shows the hint.
function SpectateHud.set(name: string?, canSwitch: boolean?)
	local parts = Hud.parts()
	parts.spectateName.Visible = name ~= nil
	parts.spectateName.Text = if name then `SPECTATING {name}` else ""
	parts.spectateHint.Visible = canSwitch == true
	parts.spectateHint.Text = HINTS[Keybinds.device()]
end

return SpectateHud
