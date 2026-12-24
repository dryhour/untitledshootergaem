-- The tuning of one particular gun: its GunConfig entry, changed by the attachments on it.
local Attachments = require(script.Parent:WaitForChild("Attachments"))
local GunConfig = require(script.Parent:WaitForChild("GunConfig"))
local merge = require(script.Parent:WaitForChild("Utils"):WaitForChild("merge"))

local GunStats = {}

-- Worked out once for each gun and what is on it: [gun][muzzle][sight], "" for nothing there. It is asked for hundreds
-- of times a second, so finding it again makes nothing new, no tables and no text.
local known: { [string]: { [string]: { [string]: any } } } = {}
local MUZZLE, SIGHT = Attachments.attribute("Muzzle"), Attachments.attribute("Sight")

-- The fields of `values` that `scale` has too, multiplied by it.
local function scaled(values: any, scale: any): any
	local result = {}
	for key, by in scale do
		local value = values[key]
		if typeof(by) == "table" then
			result[key] = scaled(value or {}, by)
		elseif value then
			result[key] = value * by
		end
	end
	return result
end

-- Nil when the tool isn't a gun.
function GunStats.of(tool: Instance): any
	local gunType = tool:GetAttribute("GunType")
	local cfg = gunType and GunConfig[gunType]
	if not cfg then
		return nil
	end
	local muzzle, sight = tool:GetAttribute(MUZZLE) or "", tool:GetAttribute(SIGHT) or ""
	local byMuzzle = known[gunType]
	local bySight = byMuzzle and byMuzzle[muzzle]
	if bySight and bySight[sight] then
		return bySight[sight]
	end
	local on = Attachments.on(tool)
	for _, slot in Attachments.Slots do
		local attachment = on[slot] and Attachments.All[on[slot]]
		if attachment then
			cfg = merge(cfg, if cfg.Scope and attachment.ScopedConfig then attachment.ScopedConfig else attachment.Config or {})
			cfg = merge(cfg, scaled(cfg, attachment.Scale or {}))
		end
	end
	if on.Muzzle and string.find(on.Muzzle, "Suppressor") then
		cfg = merge(cfg, cfg.Suppressed or {})
		cfg = merge(cfg, { Sounds = { Fire = cfg.Sounds.Suppressed } })
	end
	known[gunType] = known[gunType] or {}
	known[gunType][muzzle] = known[gunType][muzzle] or {}
	known[gunType][muzzle][sight] = cfg
	return cfg
end

return GunStats
