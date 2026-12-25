-- Run in Studio's command bar (Edit). Puts the Reaper's uploaded body in ReplicatedStorage.Assets.Characters.PlayerBodies as
-- .Reaper (on the man's bones, with a jaw) and .ReaperPieces, the way Shared/PlayerBody wants them. Replaces those already there.
-- The cloak is a mesh of its own, PlayerBase_Cloak on the UpperTorso: PlayerBody.arms draws only Shirt and Hands, so in first person none of it hangs before the eye.
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local MODEL,PIECES=131082876872294,134296596581789
local MAPS={ColorMap="rbxassetid://115792008113649",NormalMap="rbxassetid://89390187960002",RoughnessMap="rbxassetid://78333874969297",MetalnessMap="rbxassetid://70748759168551"}
local EYE="rbxassetid://104195333117175" local MOUTH="rbxassetid://126053922803350"
local LIMB={PlayerBase_Head="Head",PlayerBase_Eye_L="Head",PlayerBase_Eye_R="Head",PlayerBase_Mouth="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Cloak="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Boots="LowerTorso"}
-- The mouth: jaw.Transform=CFrame.Angles(math.rad(-15),0,0) opens it (minus, in Roblox); 0 is shut.
local out={}
local function paint(p,own)
 p:ClearAllChildren() p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1)
 if own then p.TextureID=own p.CastShadow=false
 else p.TextureID=MAPS.ColorMap local s=Instance.new("SurfaceAppearance") s.Name="Reaper" for k,v in MAPS do s[k]=v end s.Parent=p end
 p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
end
local m=IS:LoadAsset(MODEL) local x=m:GetChildren()[1] x:ScaleTo(SCALE)
local origin=x.RootPart.CFrame
-- the bones are the man's own, already hung in their limbs; check that he was made on the very same ones
local made=PB.Male:Clone() made.Name="Reaper" local worst,n=0,0
local by={} for _,b in x:GetDescendants() do if b:IsA("Bone") then by[b.Name]=b end end
for _,b in made:GetDescendants() do if b:IsA("Bone") and not by[b.Name] then b:Destroy() end end -- (toes: nothing hangs on them)
local head=made.Head:FindFirstChild("head",true)
for _,k in {"jaw","lip_l","lip_r"} do if not head:FindFirstChild(k) then local b=Instance.new("Bone") b.Name=k b.CFrame=by.head.WorldCFrame:ToObjectSpace(by[k].WorldCFrame) b.Parent=head end end
-- the bones that swing (swing.py): _a hangs from the head or a thigh, _b from its _a
local swing=0
for _,last in {"_a","_b"} do for name,b in by do if name:match("^swing_") and name:sub(-2)==last then
 local up=made:FindFirstChild(b.Parent.Name,true) assert(up and up:IsA("Bone"),name) local new=Instance.new("Bone") new.Name=name new.CFrame=b.Parent.WorldCFrame:ToObjectSpace(b.WorldCFrame) new.Parent=up swing+=1
end end end
for _,l in made:GetChildren() do local rest=l:GetAttribute("Rest")
 for _,c in l:GetChildren() do if c:IsA("MeshPart") then c:Destroy() end end
 local function walk(b,at) local here=at*b.CFrame local other=origin:ToObjectSpace(by[b.Name].WorldCFrame) local _,a=here:ToObjectSpace(other):ToAxisAngle() worst=math.max(worst,(here.Position-other.Position).Magnitude,math.abs(a)) n+=1 for _,c in b:GetChildren() do if c:IsA("Bone") then walk(c,here) end end end
 for _,b in l:GetChildren() do if b:IsA("Bone") then walk(b,rest) end end
end
out[#out+1]="bones "..n.." worst mismatch "..worst
for name,l in LIMB do local p=x[name] paint(p,name:find("Eye") and EYE or name:find("Mouth") and MOUTH or nil) p:SetAttribute("At",made[l]:GetAttribute("Rest"):ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=made[l] end
m:Destroy()
local m2=IS:LoadAsset(PIECES) local y=m2:GetChildren()[1] local pcs=Instance.new("Folder") pcs.Name="ReaperPieces" local k=0
for _,l in made:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=pcs end
for _,p in y:GetChildren() do if p:IsA("BasePart") then local eye=p.Name=="Eyes" local limb=eye and "Head" or p.Name local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation paint(p,eye and EYE or nil) p.Size*=SCALE p:SetAttribute("At",pcs[limb]:GetAttribute("Rest"):ToObjectSpace(cf)) p.Name="PlayerBase_"..(eye and "Eyes" or "Piece") p.Parent=pcs[limb] k+=1 end end
m2:Destroy() out[#out+1]="pieces "..k
assert(worst<0.02 and k==16 and head:FindFirstChild("eye_l") and head:FindFirstChild("eye_r") and head:FindFirstChild("jaw") and swing==28,table.concat(out,"\n"))
for _,name in {"Reaper","ReaperPieces"} do local old=PB:FindFirstChild(name) if old then old:Destroy() end end
made.Parent=PB pcs.Parent=PB
return table.concat(out,"\n")
