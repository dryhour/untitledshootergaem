-- Which inventory slot each tool goes in: 1 main weapon, 2 sidearm, 3 knife, 4 for the gadget class. The
-- gadget class (bomb, grenades, gadgets) is one tool a slot, from 4 on: 5, 6 and 7 are only there when used.
local CollectionService = game:GetService("CollectionService")

local GunStats = require(script.Parent:WaitForChild("GunStats"))

local Items = {}

function Items.slotOf(tool: Instance): number?
	if CollectionService:HasTag(tool, "Gun") then
		local cfg = GunStats.of(tool)
		return if cfg and cfg.Slot == "Sidearm" then 2 else 1
	end
	if CollectionService:HasTag(tool, "Knife") then
		return 3
	end
	for _, tag in { "Bomb", "Grenade", "SmokeGrenade", "Gadget" } do
		if CollectionService:HasTag(tool, tag) then
			return 4
		end
	end
	return nil
end

local LAST_SLOT = 7
local GADGET_ORDER = { "Bomb", "Grenade", "SmokeGrenade" } -- then the rest by name

local function gadgetRank(tool: Instance): number
	for rank, tag in GADGET_ORDER do
		if CollectionService:HasTag(tool, tag) then
			return rank
		end
	end
	return #GADGET_ORDER + 1
end

-- Their tools in each of the 7 slots: guns in 1 and 2, the knife in 3, then the bomb and gadgets one to a slot from 4.
function Items.layout(tools: { Instance }): { { Tool } }
	local list: { { Tool } } = {}
	for slot = 1, LAST_SLOT do
		list[slot] = {}
	end
	local gadgets: { Tool } = {}
	for _, tool in tools do
		local slot = tool:IsA("Tool") and Items.slotOf(tool)
		if slot == 4 then
			table.insert(gadgets, tool :: Tool)
		elseif slot then
			table.insert(list[slot], tool :: Tool)
		end
	end
	table.sort(gadgets, function(a, b)
		local first, second = gadgetRank(a), gadgetRank(b)
		if first ~= second then
			return first < second
		end
		return a.Name < b.Name
	end)
	for index, tool in gadgets do
		table.insert(list[math.min(3 + index, LAST_SLOT)], tool)
	end
	return list
end

return Items
