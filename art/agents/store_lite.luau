-- Run in Studio's command bar (Edit). Puts the six light agents (under 10,000 triangles, movable mouths) in
-- ReplicatedStorage.Assets.Characters.PlayerBodies as .<Name> and .<Name>Pieces, the way Shared/PlayerBody wants them.
-- The ones that were there before are kept, once, in ServerStorage["Agents before 10k (backup)"]; to go back, move them over again.
-- New on them: Bone `jaw` in `head` (jaw.Transform = CFrame.Angles(-math.rad(0..20),0,0) opens the mouth, MINUS here though plus in Blender; the robot's 0..10),
-- Bones `lip_l` and `lip_r` at the corners, and PlayerBase_Mouth, the inside of the mouth.
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local MOUTH="rbxassetid://126053922803350"
local AGENTS={ -- uploaded body, uploaded pieces, whose bones, the pictures (the same as before), the eyes' picture or the colour they glow in
 {name="Robot",model=94416694585116,pieces=131533567273294,base="Male",look="Ace",maps={128187884698095,134534846597263,97894463020538,79627661624437},glow=Color3.fromRGB(45,150,118)},
 {name="Jumper",model=119384777949341,pieces=106443691832942,base="Male",maps={86088238266707,110030454561940,138457661707099,108318881289242},glow=Color3.fromRGB(132,136,140)},
 {name="Pigeon",model=117577709355936,pieces=102817734803208,base="Female",maps={99460752379390,102937830969434,138704267893288,78102404775569},eyes=119342201227974},
 {name="Zemlya",model=123614900083963,pieces=138895402418790,base="Female",maps={124424514383209,86642579107101,112488168545650,137475008385317},eyes=107469067654595},
 {name="Recruit",model=108422304992381,pieces=111150215988383,base="Male",maps={115735366698437,112059390166149,74342510980029,120592482706302},eyes=126217051154464},
 {name="Sailor",model=84505662147052,pieces=112208745270114,base="Male",maps={111350126085463,135809359857849,139390885990290,95634270325190}},
}
local LIMB={PlayerBase_Head="Head",PlayerBase_Glow="Head",PlayerBase_Eye_L="Head",PlayerBase_Eye_R="Head",PlayerBase_Mouth="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Boots="LowerTorso"}
local NEW={"jaw","lip_l","lip_r"} -- bones the base bodies do not have
local out={}
local function paint(a,p,kind)
 p:ClearAllChildren() p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1)
 if kind=="Glow" then p.TextureID="" p.Material=Enum.Material.Neon p.Color=a.glow p.CastShadow=false
 elseif kind=="Eye" then p.TextureID="rbxassetid://"..a.eyes p.CastShadow=false
 elseif kind=="Mouth" then p.TextureID=MOUTH p.CastShadow=false
 else p.TextureID="rbxassetid://"..a.maps[1] local s=Instance.new("SurfaceAppearance") s.Name=a.look or a.name
  for i,k in {"ColorMap","NormalMap","RoughnessMap","MetalnessMap"} do s[k]="rbxassetid://"..a.maps[i] end s.Parent=p end
 p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
end
local function kindOf(name) return name:find("Glow") and "Glow" or name:find("Eye") and "Eye" or name:find("Mouth") and "Mouth" or "Body" end
local function build(a)
 local m=IS:LoadAsset(a.model) local x=m:GetChildren()[1] x:ScaleTo(SCALE) local origin=x.RootPart.CFrame
 local made=PB[a.base]:Clone() made.Name=a.name
 local by={} for _,b in x:GetDescendants() do if b:IsA("Bone") then by[b.Name]=b end end
 for _,b in made:GetDescendants() do if b:IsA("Bone") and not by[b.Name] then b:Destroy() end end -- (toes: nothing hangs on them)
 local worst,n=0,0
 for _,l in made:GetChildren() do
  for _,c in l:GetChildren() do if c:IsA("MeshPart") then c:Destroy() end end
  local function walk(b,at) local here=at*b.CFrame local other=origin:ToObjectSpace(by[b.Name].WorldCFrame) local _,r=here:ToObjectSpace(other):ToAxisAngle() worst=math.max(worst,(here.Position-other.Position).Magnitude,math.abs(r)) n+=1 for _,c in b:GetChildren() do if c:IsA("Bone") then walk(c,here) end end end
  for _,b in l:GetChildren() do if b:IsA("Bone") then walk(b,l:GetAttribute("Rest")) end end
 end
 local head=made.Head:FindFirstChild("head",true)
 for _,name in NEW do local from=by[name] if from then local b=Instance.new("Bone") b.Name=name b.CFrame=by.head.WorldCFrame:ToObjectSpace(from.WorldCFrame) b.Parent=head end end
 for _,p in x:GetChildren() do local limb=LIMB[p.Name] if limb then paint(a,p,kindOf(p.Name)) p:SetAttribute("At",made[limb]:GetAttribute("Rest"):ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=made[limb] end end
 m:Destroy()
 local m2=IS:LoadAsset(a.pieces) local y=m2:GetChildren()[1] local pcs=Instance.new("Folder") pcs.Name=a.name.."Pieces" local k=0
 for _,l in made:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=pcs end
 for _,p in y:GetChildren() do if p:IsA("BasePart") then local kind=kindOf(p.Name) local limb=kind=="Body" and p.Name or "Head" local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation
  paint(a,p,kind) p.Size*=SCALE p:SetAttribute("At",pcs[limb]:GetAttribute("Rest"):ToObjectSpace(cf)) p.Name="PlayerBase_"..(kind=="Body" and "Piece" or kind=="Eye" and "Eyes" or kind) p.Parent=pcs[limb] k+=1 end end
 m2:Destroy()
 local parts=0 for _,p in made:GetDescendants() do if p:IsA("MeshPart") then parts+=1 end end
 out[#out+1]=("%s: bones %d, worst mismatch %.5f, meshes %d, pieces %d, jaw %s"):format(a.name,n,worst,parts,k,tostring(head:FindFirstChild("jaw")~=nil))
 assert(worst<0.02 and head:FindFirstChild("jaw") and k==(a.name=="Sailor" and 15 or 16) and (not a.eyes or head:FindFirstChild("eye_l",true)) and parts==(a.eyes and 8 or 6),out[#out])
 return {made,pcs}
end
local ready={} for _,a in AGENTS do ready[a.name]=build(a) end -- (all of them first: if one is wrong, nothing has been touched)
local SS=game:GetService("ServerStorage") local keep=SS:FindFirstChild("Agents before 10k (backup)")
if not keep then keep=Instance.new("Folder") keep.Name="Agents before 10k (backup)" for _,a in AGENTS do for _,n in {a.name,a.name.."Pieces"} do PB[n]:Clone().Parent=keep end end keep.Parent=SS end
assert(#keep:GetChildren()==12,"the backup is not whole")
for _,a in AGENTS do for i,n in {a.name,a.name.."Pieces"} do local old=PB:FindFirstChild(n) if old then old:Destroy() end ready[a.name][i].Parent=PB end end
return table.concat(out,"\n")
