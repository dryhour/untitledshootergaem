-- Run in Studio's command bar (Edit). Puts Graverobber's uploaded body in ReplicatedStorage.Assets.Characters.PlayerBodies as
-- .Graverobber (on the woman's bones, with eyes and a mouth that move) and .GraverobberPieces, the way Shared/PlayerBody wants them.
-- Replaces those already there. Bone `jaw` in `head` opens her mouth: jaw.Transform = CFrame.Angles(math.rad(-15),0,0) is wide, -20 the limit. (After ../agents/store_lite.luau.)
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local MOUTH="rbxassetid://126053922803350"
local AGENT={name="Graverobber",model=113862338717501,pieces=109730773771511,base="Female",maps={113796456662391,103373081473565,97442526347260,72944245227761},eyes=75622823560190}
local LIMB={PlayerBase_Head="Head",PlayerBase_Glow="Head",PlayerBase_Eye_L="Head",PlayerBase_Eye_R="Head",PlayerBase_Mouth="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Boots="LowerTorso"}
local NEW={"jaw","lip_l","lip_r"} -- bones the base bodies do not have
local out={}
local function paint(a,p,kind) -- (both sides: one can see into the mask and the sleeves)
 p:ClearAllChildren() p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1)
 if kind=="Glow" then p.TextureID="" p.Material=Enum.Material.Neon p.Color=a.glow p.CastShadow=false
 elseif kind=="Eye" then p.TextureID="rbxassetid://"..a.eyes p.CastShadow=false
 elseif kind=="Mouth" then p.TextureID=MOUTH p.CastShadow=false
 else p.DoubleSided=true p.TextureID="rbxassetid://"..a.maps[1] local s=Instance.new("SurfaceAppearance") s.Name=a.look or a.name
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
 -- the bones that swing (swing.py): _a hangs from one of hers, _b from its _a, _c from that
 local swing=0
 for _,last in {"_a","_b","_c"} do for name,b in by do if name:match("^swing_") and name:sub(-2)==last then
  local up=made:FindFirstChild(b.Parent.Name,true) assert(up and up:IsA("Bone"),name) local new=Instance.new("Bone") new.Name=name new.CFrame=b.Parent.WorldCFrame:ToObjectSpace(b.WorldCFrame) new.Parent=up swing+=1
 end end end
 for _,p in x:GetChildren() do local limb=LIMB[p.Name] if limb then paint(a,p,kindOf(p.Name)) p:SetAttribute("At",made[limb]:GetAttribute("Rest"):ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=made[limb] end end
 m:Destroy()
 local m2=IS:LoadAsset(a.pieces) local y=m2:GetChildren()[1] local pcs=Instance.new("Folder") pcs.Name=a.name.."Pieces" local k=0
 for _,l in made:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=pcs end
 for _,p in y:GetChildren() do if p:IsA("BasePart") then local kind=kindOf(p.Name) local limb=kind=="Body" and p.Name or "Head" local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation
  paint(a,p,kind) p.Size*=SCALE p:SetAttribute("At",pcs[limb]:GetAttribute("Rest"):ToObjectSpace(cf)) p.Name="PlayerBase_"..(kind=="Body" and "Piece" or kind=="Eye" and "Eyes" or kind) p.Parent=pcs[limb] k+=1 end end
 m2:Destroy()
 local parts=0 for _,p in made:GetDescendants() do if p:IsA("MeshPart") then parts+=1 end end
 out[#out+1]=("%s: bones %d, worst mismatch %.5f, swinging %d, meshes %d, pieces %d, jaw %s"):format(a.name,n,worst,swing,parts,k,tostring(head:FindFirstChild("jaw")~=nil))
 assert(worst<0.02 and head:FindFirstChild("jaw") and k==16 and (not a.eyes or head:FindFirstChild("eye_l",true)) and parts==(a.eyes and 8 or 6) and swing==9,out[#out])
 return {made,pcs}
end
local ready=build(AGENT) -- (if anything is wrong, nothing has been touched)
for i,n in {AGENT.name,AGENT.name.."Pieces"} do local old=PB:FindFirstChild(n) if old then old:Destroy() end ready[i].Parent=PB end
return table.concat(out,"\n")
