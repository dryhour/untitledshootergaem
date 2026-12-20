-- Who you are watching (SpectateController).
local Hud = require(script.Parent.Hud)

local SpectateHud = {}

-- `name` nil hides it; `canSwitch` shows the hint.
function SpectateHud.set(name: string?, canSwitch: boolean?)
	local parts = Hud.parts()
	parts.spectateName.Visible = name ~= nil
	parts.spectateName.Text = if name then `SPECTATING {name}` else ""
	parts.spectateHint.Visible = canSwitch == true
end

return SpectateHud
