-- Run in Studio's command bar (Edit). Puts the uploaded sheet in ReplicatedStorage.Assets.Models.Gadgets as GhostSheet, the way
-- GhostController wants it (its bones c0_1 .. c7_3). Replaces the one already there.
local G=game.ReplicatedStorage.Assets.Models.Gadgets
local m=game:GetService("InsertService"):LoadAsset(128710508266487)
local p=m:FindFirstChild("Sheet",true)
p.Name="GhostSheet"
p.PivotOffset=CFrame.new(-p.Position)*CFrame.new(0,2.4,0) -- (the ghost's mark is that high over the floor)
p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow,p.Massless=true,false,false,false,false,true
p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) p.Transparency=0.02 p.DoubleSided=true p.CollisionFidelity=Enum.CollisionFidelity.Box
for _,c in p:GetChildren() do if not c:IsA("Bone") then c:Destroy() end end
local s=Instance.new("SurfaceAppearance") s.Name="Sheet" s.AlphaMode=Enum.AlphaMode.Transparency
s.ColorMap="rbxassetid://123354045356337" s.EmissiveMaskContent=Content.fromUri("rbxassetid://86520744479939") s.EmissiveStrength=1 s.Parent=p
local old=G:FindFirstChild("GhostSheet") if old then old:Destroy() end
p.Parent=G m:Destroy()
