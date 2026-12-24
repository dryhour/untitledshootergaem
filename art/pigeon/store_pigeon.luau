-- Run in Studio's command bar (Edit). Puts Pigeon's uploaded body in ReplicatedStorage.Assets.Characters.PlayerBodies as
-- .Pigeon (on the woman's bones, with her movable eyes painted brown) and .PigeonPieces, the way Shared/PlayerBody wants them. Replaces those already there.
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local MAPS={ColorMap="rbxassetid://99460752379390",NormalMap="rbxassetid://123536619286596",RoughnessMap="rbxassetid://129573141381704",MetalnessMap="rbxassetid://93495778714165"}
local EYES="rbxassetid://119342201227974"
local LIMB={PlayerBase_Head="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Boots="LowerTorso"}
local out={}
local function paint(p,glow)
 p:ClearAllChildren()
 if glow then p.TextureID=EYES p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1)
 else p.TextureID=MAPS.ColorMap p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) local s=Instance.new("SurfaceAppearance") s.Name="Pigeon" for k,v in MAPS do s[k]=v end s.Parent=p end
 p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
end
local m=IS:LoadAsset(130227296040039) local x=m:GetChildren()[1] x:ScaleTo(SCALE)
local origin=x.RootPart.CFrame
-- the bones are the woman's own, already hung in their limbs; check that she was made on the very same ones
local made=PB.Female:Clone() made.Name="Pigeon" local worst,n=0,0
local by={} for _,b in x:GetDescendants() do if b:IsA("Bone") then by[b.Name]=b end end
for _,b in made:GetDescendants() do if b:IsA("Bone") and not by[b.Name] and not b.Name:find("eye") then b:Destroy() end end -- (toes: nothing hangs on them; her eyes stay as they are)
for _,l in made:GetChildren() do local rest=l:GetAttribute("Rest")
 for _,c in l:GetChildren() do if c:IsA("MeshPart") then if c.Name:find("Eye") then c.TextureID=EYES else c:Destroy() end end end
 local function walk(b,at) if not by[b.Name] then out[#out+1]="kept "..b.Name return end local here=at*b.CFrame local other=origin:ToObjectSpace(by[b.Name].WorldCFrame) local _,a=here:ToObjectSpace(other):ToAxisAngle() worst=math.max(worst,(here.Position-other.Position).Magnitude,math.abs(a)) n+=1 for _,c in b:GetChildren() do if c:IsA("Bone") then walk(c,here) end end end
 for _,b in l:GetChildren() do if b:IsA("Bone") then walk(b,rest) end end
end
out[#out+1]="bones "..n.." worst mismatch "..worst
for name,l in LIMB do local p=x[name] paint(p,false) p:SetAttribute("At",made[l]:GetAttribute("Rest"):ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=made[l] end
m:Destroy()
local m2=IS:LoadAsset(127245872489912) local y=m2:GetChildren()[1] local pcs=Instance.new("Folder") pcs.Name="PigeonPieces" local k=0
for _,l in made:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=pcs end
for _,p in y:GetChildren() do if p:IsA("BasePart") then local glow=p.Name=="Eyes" local limb=glow and "Head" or p.Name local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation paint(p,glow) p.Size*=SCALE p:SetAttribute("At",pcs[limb]:GetAttribute("Rest"):ToObjectSpace(cf)) p.Name="PlayerBase_"..(glow and "Eyes" or "Piece") p.Parent=pcs[limb] k+=1 end end
m2:Destroy() out[#out+1]="pieces "..k
assert(worst<0.02 and k==16,table.concat(out,"\n"))
for _,name in {"Pigeon","PigeonPieces"} do local old=PB:FindFirstChild(name) if old then old:Destroy() end end
made.Parent=PB pcs.Parent=PB
return table.concat(out,"\n")
