-- Puts the sea (sea.glb and tex/, uploaded) under the rig, for the one it has. Run in Studio's Edit mode, after look/install.luau.
local MODEL = 104028939012328 -- the asset id of sea.glb
local COLOR, NORMAL, ROUGH = 86355893060352, 76459330187453, 118936053362396 -- and of the pictures in tex/
local SEA = -58
assert(MODEL * COLOR * NORMAL * ROUGH ~= 0, "not uploaded yet")
local map = workspace:FindFirstChild("Oilrig") or game:GetService("ReplicatedStorage").Assets.Maps.Oilrig
assert(map:GetAttribute("MadeBy") == "art/oilrig")
local model = game:GetService("InsertService"):LoadAsset(MODEL)
local sea = model:FindFirstChildWhichIsA("MeshPart", true)
assert(sea, "no mesh in it")
sea:ClearAllChildren()
sea.Name = "Water"
sea.Anchored, sea.CanCollide, sea.CanTouch, sea.CanQuery, sea.CastShadow = true, false, false, false, false
sea.Material, sea.Color = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1)
pcall(function()
	sea.CollisionFidelity = Enum.CollisionFidelity.Box
	sea.RenderFidelity = Enum.RenderFidelity.Precise -- it has so few triangles that none can go
end)
-- (the upload turns it half round: look/install.luau)
sea.CFrame = CFrame.new(map:GetAttribute("Middle") + Vector3.yAxis * SEA) * CFrame.Angles(0, math.pi, 0)
local skin = Instance.new("SurfaceAppearance")
skin.ColorMap, skin.NormalMap, skin.RoughnessMap = `rbxassetid://{COLOR}`, `rbxassetid://{NORMAL}`, `rbxassetid://{ROUGH}`
skin.Parent = sea
sea:SetAttribute("Course", 1) -- it slides with its waves (StormController)
for _, old in map.Sea:GetChildren() do
	if old:GetAttribute("Course") then
		old:Destroy()
	end
end
sea.Parent = map.Sea
model:Destroy()
game:GetService("ChangeHistoryService"):SetWaypoint("Oilrig: the low-triangle sea")
return `size {sea.Size}, sea {#map.Sea:GetChildren()}`
