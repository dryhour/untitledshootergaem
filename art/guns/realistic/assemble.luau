-- Puts the uploaded parts together as guns in ServerStorage.ZZGUN_ready, each part at its old one's place (run with execute_luau in Edit).
-- Models 83566500726901 (out/m4.fbx) and 100002275089147 (out/ar.fbx) inserted into ServerStorage as ZZGUN_new_m4 and ZZGUN_new_ar.
local SS=game.ServerStorage local o={}
local m4,ar=SS.ZZGUN_new_m4,SS.ZZGUN_new_ar
local a,b=m4:FindFirstChild("Barrel",true),m4:FindFirstChild("Stock",true)
local rel=a.CFrame.Rotation:Inverse()*(a.Position-b.Position) o[#o+1]="barrel from stock, in the mesh's own directions: "..tostring(rel).." (old gun: -4.07, .38, 0)"
local TURN=rel.X>0 and CFrame.Angles(0,math.pi,0) or CFrame.new() o[#o+1]=rel.X>0 and "meshes came in turned: turned back" or "meshes came in the right way round"
local LIB={["4691178917"]="Carry Handle",["4687731726"]="Handguard",["4515386485"]="Magazine",["4676205337"]="Part XR177",["4676218789"]="Trigger",["4676214442"]="Screws",["4676204374"]="20rd 5.56x45 NATO STD Magazine",["4676192317"]="Part M16",["4676194526"]="Unfinished"}
local OWN={} for _,p in game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild("Klobb M4-A1 TACTICAL",true):GetDescendants() do if p:IsA("MeshPart") then OWN[p.MeshId:match("%d+")]=p.Name end end
local hold=SS:FindFirstChild("ZZGUN_ready") if hold then hold:Destroy() end hold=Instance.new("Folder") hold.Name="ZZGUN_ready"
for _,name in {"Klobb M4-A1 TACTICAL","C8-Tactical","Klobb POLICE M4-A1","Klobb XR177","Klobb M-16-A1"} do
 local src=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(name,true) local m=Instance.new("Model") m.Name=name local worst,at=0,""
 for _,p in src:GetDescendants() do if p:IsA("MeshPart") then local id=p.MeshId:match("%d+")
  local n=(LIB[id] and ar:FindFirstChild(LIB[id],true) or OWN[id] and m4:FindFirstChild(OWN[id],true)) if not n then error(name.." has no "..p.Name) end
  local d=(n.Size-p.Size) local w=math.max(math.abs(d.X),math.abs(d.Y),math.abs(d.Z)) if w>worst then worst,at=w,p.Name end
  n=n:Clone() n:ClearAllChildren() n.Name=p.Name if p.Name~="Barrel" then n.Size=p.Size end
  n.CFrame=p.CFrame*TURN n.Anchored=p.Anchored n.CanCollide=p.CanCollide n.CanTouch=p.CanTouch n.CanQuery=p.CanQuery n.CastShadow=p.CastShadow n.Massless=p.Massless n.CollisionFidelity=Enum.CollisionFidelity.Box n.RenderFidelity=Enum.RenderFidelity.Automatic
  n.Color=p.Color n.Material=p.Material n.MaterialVariant=p.MaterialVariant n.TextureID="" for k,v in p:GetAttributes() do n:SetAttribute(k,v) end n.Parent=m end end
 m.Parent=hold o[#o+1]=string.format("%s: %d parts, biggest size difference before fitting %.4f (%s), others in the old gun: %d",name,#m:GetChildren(),worst,at,#src:GetDescendants()-#m:GetChildren()) end
hold.Parent=SS m4:Destroy() ar:Destroy() return table.concat(o,"\n")
