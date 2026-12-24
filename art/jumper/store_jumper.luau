-- Run in Studio's command bar (Edit). Puts Jumper's uploaded body in ReplicatedStorage.Assets.Characters.PlayerBodies as
-- .Jumper (on the man's bones) and .JumperPieces, the way Shared/PlayerBody wants them. Replaces those already there.
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local MAPS={ColorMap="rbxassetid://86088238266707",NormalMap="rbxassetid://110030454561940",RoughnessMap="rbxassetid://138457661707099",MetalnessMap="rbxassetid://108318881289242"}
local GLOW=Color3.fromRGB(132,136,140) -- the eyes: Neon, white, and dim enough not to bloom over the face
local LIMB={PlayerBase_Head="Head",PlayerBase_Glow="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Boots="LowerTorso"}
local out={}
local function paint(p,glow)
 p:ClearAllChildren()
 if glow then p.TextureID="" p.Material=Enum.Material.Neon p.Color=GLOW p.CastShadow=false
 else p.TextureID=MAPS.ColorMap p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) local s=Instance.new("SurfaceAppearance") s.Name="Jumper" for k,v in MAPS do s[k]=v end s.Parent=p end
 p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
end
local m=IS:LoadAsset(92114192591366) local x=m:GetChildren()[1] x:ScaleTo(SCALE)
local origin=x.RootPart.CFrame
-- the bones are the man's own, already hung in their limbs; check that he was made on the very same ones
local made=PB.Male:Clone() made.Name="Jumper" local worst,n=0,0
local by={} for _,b in x:GetDescendants() do if b:IsA("Bone") then by[b.Name]=b end end
for _,b in made:GetDescendants() do if b:IsA("Bone") and not by[b.Name] then b:Destroy() end end -- (eyes, toes: nothing hangs on them)
for _,l in made:GetChildren() do local rest=l:GetAttribute("Rest")
 for _,c in l:GetChildren() do if c:IsA("MeshPart") then c:Destroy() end end
 local function walk(b,at) local here=at*b.CFrame local other=origin:ToObjectSpace(by[b.Name].WorldCFrame) local _,a=here:ToObjectSpace(other):ToAxisAngle() worst=math.max(worst,(here.Position-other.Position).Magnitude,math.abs(a)) n+=1 for _,c in b:GetChildren() do if c:IsA("Bone") then walk(c,here) end end end
 for _,b in l:GetChildren() do if b:IsA("Bone") then walk(b,rest) end end
end
out[#out+1]="bones "..n.." worst mismatch "..worst
for name,l in LIMB do local p=x[name] paint(p,name=="PlayerBase_Glow") p:SetAttribute("At",made[l]:GetAttribute("Rest"):ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=made[l] end
m:Destroy()
local m2=IS:LoadAsset(91263428533578) local y=m2:GetChildren()[1] local pcs=Instance.new("Folder") pcs.Name="JumperPieces" local k=0
for _,l in made:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=pcs end
for _,p in y:GetChildren() do if p:IsA("BasePart") then local glow=p.Name=="Glow" local limb=glow and "Head" or p.Name local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation paint(p,glow) p.Size*=SCALE p:SetAttribute("At",pcs[limb]:GetAttribute("Rest"):ToObjectSpace(cf)) p.Name="PlayerBase_"..(glow and "Glow" or "Piece") p.Parent=pcs[limb] k+=1 end end
m2:Destroy() out[#out+1]="pieces "..k
assert(worst<0.02 and k==16,table.concat(out,"\n"))
for _,name in {"Jumper","JumperPieces"} do local old=PB:FindFirstChild(name) if old then old:Destroy() end end
made.Parent=PB pcs.Parent=PB
return table.concat(out,"\n")
