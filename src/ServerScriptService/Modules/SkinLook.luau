-- Puts a skin (Shared/Skins) on a built gun or knife: the wrap's material on the parts WeaponModels says it covers, and
-- on the others the colour that goes with it, if it has one. What is fitted to a gun (sights, suppressors) goes as its
-- grip does: in the wrap itself, or in that colour. Parts are known by their meshes: building renames them.
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Skins = require(Shared.Skins)
local WeaponModels = require(Shared.WeaponModels)

local PLAIN = "" -- a part of the weapon that no wrap covers

local SkinLook = {
	Attribute = "Skin", -- on the tool: the id of the skin it has
	Fitted = "Fitted", -- on the parts of what is fitted to a gun that take its skin (GunBuilder)
}

local function digits(text: string): string
	return string.match(text, "%d+") or ""
end

local kinds: { [string]: { [string]: string } } = {} -- by model, then mesh: what the part is
for model, parts in WeaponModels do
	kinds[model] = {}
	for _, part in parts do
		kinds[model][digits(string.format("%d", part[1]))] = part[6] or PLAIN
	end
end

-- The wrap's material in that condition, or its fine one if there is none; nil without either.
local function materialOf(wrap: Skins.Wrap, condition: Skins.Condition): string?
	for _, name in { wrap.Material .. condition.Material, wrap.Material } do
		if MaterialService:GetMaterialVariant(Enum.Material.Metal, name) then
			return name
		end
		warn(`MaterialService has no metal called "{name}", so {wrap.Name} can't be shown {condition.Name} (Shared/Skins)`)
	end
	return nil
end

-- `holder`: the tool. It must be the weapon the skin is for.
function SkinLook.apply(holder: Instance, id: number)
	local skin = Skins.All[id]
	local weapon, wrap, condition = skin and skin.Weapon, skin and skin.Wrap, skin and skin.Condition
	local material = wrap and condition and materialOf(wrap, condition)
	if not weapon or not wrap or not material then
		return
	end
	for _, part in holder:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local fitted = part:GetAttribute(SkinLook.Fitted) == true
		local kind = if fitted then "Grip" elseif part:IsA("MeshPart") then kinds[weapon.Model][digits(part.MeshId)] else nil
		if not kind then
			continue -- one of the unseen parts, or a sight's glass
		end
		if part:IsA("PartOperation") then
			part.UsePartColor = true
		end
		if Skins.covers(wrap, kind) then
			part.Color = Color3.new(1, 1, 1)
			part.Material = Enum.Material.Metal
			part.MaterialVariant = material
		elseif wrap.Rest and (fitted or part.Material ~= Enum.Material.SmoothPlastic) then -- that is a scope and its glass
			part.Color = wrap.Rest
		end
	end
	holder:SetAttribute(SkinLook.Attribute, id)
end

return SkinLook
