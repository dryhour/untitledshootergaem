-- Puts a skin (Shared/Skins) on a built gun or knife: the wrap's material on the parts WeaponModels says it covers, and
-- on the others the colour that goes with it, if it has one. Parts are known by their meshes: building renames them.
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Skins = require(Shared.Skins)
local WeaponModels = require(Shared.WeaponModels)

local PLAIN = "" -- a part of the weapon that no wrap covers

local SkinLook = {
	Attribute = "Skin", -- on the tool: the id of the skin it has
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

local function hasMaterial(wrap: Skins.Wrap): boolean
	local found = MaterialService:GetMaterialVariant(Enum.Material.Metal, wrap.Material) ~= nil
	if not found then
		warn(`MaterialService has no metal called "{wrap.Material}", so {wrap.Name} can't be shown (Shared/Skins)`)
	end
	return found
end

-- `holder`: the tool. It must be the weapon the skin is for.
function SkinLook.apply(holder: Instance, id: number)
	local skin = Skins.All[id]
	local weapon, wrap = skin and skin.Weapon, skin and skin.Wrap
	if not weapon or not wrap or not hasMaterial(wrap) then
		return
	end
	for _, part in holder:GetChildren() do
		local kind = if part:IsA("MeshPart") then kinds[weapon.Model][digits(part.MeshId)] else nil
		if not kind or not part:IsA("MeshPart") then
			continue -- an attachment, or one of the unseen parts
		elseif Skins.covers(wrap, kind) then
			part.Color = Color3.new(1, 1, 1)
			part.Material = Enum.Material.Metal
			part.MaterialVariant = wrap.Material
		elseif wrap.Rest and part.Material ~= Enum.Material.SmoothPlastic then -- that is a scope and its glass
			part.Color = wrap.Rest
		end
	end
	holder:SetAttribute(SkinLook.Attribute, id)
end

return SkinLook
