-- Run in Studio's command bar (Edit). Puts Sailor's uploaded body in ReplicatedStorage.Assets.Characters.PlayerBodies as
-- .Sailor (on the man's bones) and .SailorPieces, the way Shared/PlayerBody wants them. Replaces those already there.
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local MAPS={ColorMap="rbxassetid://111350126085463",NormalMap="rbxassetid://135809359857849",RoughnessMap="rbxassetid://139390885990290",MetalnessMap="rbxassetid://95634270325190"}
local LIMB={PlayerBase_Head="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Boots="LowerTorso"}
local out={}
local function paint(p)
 p:ClearAllChildren()
 p.TextureID=MAPS.ColorMap p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) local s=Instance.new("SurfaceAppearance") s.Name="Sailor" for k,v in MAPS do s[k]=v end s.Parent=p
 p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
end
local m=IS:LoadAsset(77126482728318) local x=m:GetChildren()[1] x:ScaleTo(SCALE)
local origin=x.RootPart.CFrame
-- the bones are the man's own, already hung in their limbs; check that he was made on the very same ones
local made=PB.Male:Clone() made.Name="Sailor" local worst,n=0,0
local by={} for _,b in x:GetDescendants() do if b:IsA("Bone") then by[b.Name]=b end end
for _,b in made:GetDescendants() do if b:IsA("Bone") and not by[b.Name] then b:Destroy() end end -- (eyes, toes: nothing hangs on them; his eyes are still, behind the dark glasses)
for _,l in made:GetChildren() do local rest=l:GetAttribute("Rest")
 for _,c in l:GetChildren() do if c:IsA("MeshPart") then c:Destroy() end end
 local function walk(b,at) local here=at*b.CFrame local other=origin:ToObjectSpace(by[b.Name].WorldCFrame) local _,a=here:ToObjectSpace(other):ToAxisAngle() worst=math.max(worst,(here.Position-other.Position).Magnitude,math.abs(a)) n+=1 for _,c in b:GetChildren() do if c:IsA("Bone") then walk(c,here) end end end
 for _,b in l:GetChildren() do if b:IsA("Bone") then walk(b,rest) end end
end
out[#out+1]="bones "..n.." worst mismatch "..worst
for name,l in LIMB do local p=x[name] paint(p) p:SetAttribute("At",made[l]:GetAttribute("Rest"):ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=made[l] end
m:Destroy()
local m2=IS:LoadAsset(80948813474527) local y=m2:GetChildren()[1] local pcs=Instance.new("Folder") pcs.Name="SailorPieces" local k=0
for _,l in made:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=pcs end
for _,p in y:GetChildren() do if p:IsA("BasePart") then local limb=p.Name local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation paint(p) p.Size*=SCALE p:SetAttribute("At",pcs[limb]:GetAttribute("Rest"):ToObjectSpace(cf)) p.Name="PlayerBase_Piece" p.Parent=pcs[limb] k+=1 end end
m2:Destroy() out[#out+1]="pieces "..k
assert(worst<0.02 and k==15,table.concat(out,"\n"))
for _,name in {"Sailor","SailorPieces"} do local old=PB:FindFirstChild(name) if old then old:Destroy() end end
made.Parent=PB pcs.Parent=PB
return table.concat(out,"\n")
