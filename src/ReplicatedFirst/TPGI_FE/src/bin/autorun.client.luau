local config = require(script.Parent.Parent.Parent.Config)

if config.Autostart == true then
	local TPGI = require(script.Parent.Parent.Parent).Initialize(true)
	local Probes = TPGI.SpawnProbes()
	Probes.AutomaticUpdate = true
end
