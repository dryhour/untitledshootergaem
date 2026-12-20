-- The placeholder parts of the gadgets AbilityService hands out (by item key: size and colour), made on the server for
-- the tool and on the client for the loadout's picture. Swap the part made here, as for Bomb.part.
local Looks = {
	Flash = { Vector3.new(0.6, 1, 0.6), Color3.fromRGB(230, 230, 235) },
	Drone = { Vector3.new(1.4, 0.5, 1.4), Color3.fromRGB(60, 175, 120) },
	C4 = { Vector3.new(1.2, 0.5, 0.9), Color3.fromRGB(200, 170, 90) },
}

local GadgetLooks = {}

-- A new part that looks like the gadget `item` ("Drone", "C4", ...), or nil.
function GadgetLooks.part(item: string): Part?
	local look = Looks[item]
	if not look then
		return nil
	end
	local part = Instance.new("Part")
	part.Size = look[1]
	part.Color = look[2]
	part.Material = Enum.Material.Metal
	part.CanCollide = false
	part.Massless = true
	return part
end

return GadgetLooks
