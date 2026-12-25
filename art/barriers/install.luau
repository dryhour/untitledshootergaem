-- Run in Studio's command bar (not in a running game, which can't set EmissiveMaskContent): puts the pictures from
-- textures.py on every map's TeamWalls and on ServerStorage.TutorialWalls. Safe to run again, as after adding a map.
-- Each barrier is a part Barriers with a thin one, Depth, inside; both have Hexagons on their two wide faces. The outer
-- one also gets Border: the glow along its edges, one picture over the whole face, by how wide the barrier is.
local function uri(id: number): Content
	return Content.fromUri("rbxassetid://" .. id)
end
local HEXAGONS, HEXAGONS_GLOW = uri(117913609515168), uri(131474519766608)
local BORDERS = { -- width / height of the barrier each was made for
	{ 0.42, uri(133706062543615) },
	{ 0.65, uri(116827475685097) },
	{ 0.9, uri(78402061114015) },
	{ 1.3, uri(79574148563756) },
}

local folders = { game:GetService("ServerStorage"):FindFirstChild("TutorialWalls") }
for _, map in game:GetService("ReplicatedStorage").Assets.Maps:GetChildren() do
	table.insert(folders, map:FindFirstChild("TeamWalls"))
end
local hexagons, borders = 0, 0
for _, folder in folders do
	for _, item in folder:GetDescendants() do
		if item:IsA("Texture") and item.Name == "Hexagons" then
			item.ColorMapContent = HEXAGONS
			item.EmissiveMaskContent = HEXAGONS_GLOW
			hexagons += 1
		elseif item:IsA("BasePart") and item.Name == "Barriers" then
			local ratio, picture, off = item.Size.X / item.Size.Y, nil, math.huge
			for _, border in BORDERS do
				local by = math.abs(math.log(ratio / border[1]))
				if by < off then
					picture, off = border[2], by
				end
			end
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				local name = "Border" .. face.Name
				local texture = item:FindFirstChild(name) or Instance.new("Texture")
				texture.Name = name
				texture.Face = face
				texture.StudsPerTileU, texture.StudsPerTileV = item.Size.X, item.Size.Y
				texture.ColorMapContent = picture
				texture.EmissiveMaskContent = picture -- white all over: how clear it is decides how much it glows
				texture.ZIndex = 2
				texture.Transparency = 0.1
				texture:SetAttribute("Shown", 0.1) -- its Transparency while the barrier is up (RoundService)
				texture:SetAttribute("Scroll", 0) -- it stays put while the hexagons climb (RoundController)
				texture:SetAttribute("Glow", 2) -- EmissiveStrength, in place of the hexagons' (RoundController)
				texture.Parent = item
				borders += 1
			end
		end
	end
end
print(`Barriers: {hexagons} hexagons, {borders} borders`)
return `{hexagons} hexagons, {borders} borders`
