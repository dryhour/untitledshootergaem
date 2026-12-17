-- Which inventory slot each tool goes in: 1 main weapon, 2 sidearm, 3 nothing yet, 4 for the gadget class. The
-- gadget class (bomb, grenades, gadgets) is one tool a slot, from 4 on: 5, 6 and 7 are only there when used.
local CollectionService = game:GetService("CollectionService")

local GunStats = require(script.Parent:WaitForChild("GunStats"))

local Items = {}

function Items.slotOf(tool: Instance): number?
	if CollectionService:HasTag(tool, "Gun") then
		local cfg = GunStats.of(tool)
		return if cfg and cfg.Slot == "Sidearm" then 2 else 1
	end
	for _, tag in { "Bomb", "Grenade", "SmokeGrenade", "Gadget" } do
		if CollectionService:HasTag(tool, tag) then
			return 4
		end
	end
	return nil
end

return Items
