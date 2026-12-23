-- Run in Studio's command bar (Edit). Puts the two uploaded bodies in ReplicatedStorage.Assets.Characters.PlayerBodies,
-- taken apart per limb the way Shared/PlayerBody wants them. Delete the old PlayerBodies folder first to redo it.
local IS=game:GetService("InsertService")
local chars=game.ReplicatedStorage.Assets.Characters
assert(not chars:FindFirstChild("PlayerBodies"),"already there")
local TEST=game.ServerStorage["Player base characters (test)"]
local function limbOf(n)
 local s=n:sub(-2)=="_l" and "Left" or n:sub(-2)=="_r" and "Right" or nil
 if not s then return ({pelvis="LowerTorso",spine_01="LowerTorso",spine_02="UpperTorso",spine_03="UpperTorso",neck_01="Head",head="Head"})[n] end
 local c=n:sub(1,-3)
 if c=="eye" then return "Head" elseif c=="clavicle" then return "UpperTorso" elseif c=="upperarm" then return s.."UpperArm" elseif c:find("^lowerarm") then return s.."LowerArm" elseif c=="thigh" then return s.."UpperLeg" elseif c=="calf" then return s.."LowerLeg" elseif c=="foot" or c=="ball" then return s.."Foot" end
 return s.."Hand" end
local PLACE={LowerTorso=CFrame.new(0,0,0.05),UpperTorso=CFrame.new(0,0,0.05),Head=CFrame.new(0,0,0.05),
LeftUpperArm=CFrame.new(2.09551,0.83628,0.38082,0.89516,-0.43565,-0.09437,0.4387,0.89854,0.01329,0.079,-0.0533,0.99545),
LeftLowerArm=CFrame.new(2.83048,1.81064,0.58403,0.75363,-0.655,-0.05486,0.65506,0.74156,0.14487,-0.0542,-0.14512,0.98793),
LeftHand=CFrame.new(2.77293,1.64794,0.57309,0.78508,-0.61919,-0.01583,0.60692,0.76392,0.21924,-0.12366,-0.18173,0.97554),
LeftUpperLeg=CFrame.new(0.19469,0.0242,0.17326,0.99908,-0.04296,0,0.04288,0.99716,0.06187,-0.00266,-0.06181,0.99808),
LeftLowerLeg=CFrame.new(0.12594,0.00381,0.04305,0.99996,-0.0086,0,0.0086,0.99996,-0.00355,3e-05,0.00355,0.99999),
LeftFoot=CFrame.new(0.12243,0.00178,0.04449),
RightUpperArm=CFrame.new(-2.09551,0.83628,0.38082,0.89516,0.43565,0.09437,-0.4387,0.89854,0.01329,-0.079,-0.0533,0.99545),
RightLowerArm=CFrame.new(-2.83047,1.81064,0.58403,0.75363,0.655,0.05486,-0.65506,0.74156,0.14487,0.0542,-0.14512,0.98793),
RightHand=CFrame.new(-2.77293,1.64794,0.57309,0.78508,0.61919,0.01583,-0.60692,0.76392,0.21924,0.12366,-0.18173,0.97554),
RightUpperLeg=CFrame.new(-0.19469,0.0242,0.17326,0.99908,0.04296,0,-0.04288,0.99716,0.06187,0.00266,-0.06181,0.99808),
RightLowerLeg=CFrame.new(-0.12594,0.00381,0.04305,0.99996,0.0086,0,-0.0086,0.99996,-0.00355,-3e-05,0.00355,0.99999),
RightFoot=CFrame.new(-0.12243,0.00178,0.04449)}
local SKIN_LIMB={PlayerBase_Head="Head",PlayerBase_Eye_L="Head",PlayerBase_Eye_R="Head",PlayerBase_Shirt="UpperTorso",PlayerBase_Hands="UpperTorso",PlayerBase_Trousers="LowerTorso",PlayerBase_Belt="LowerTorso",PlayerBase_Boots="LowerTorso"}
local sc=game.StarterPlayer.StarterCharacter local rest={HumanoidRootPart=CFrame.new(0,3.79326,0)}
local again=true while again do again=false for _,j in sc:GetDescendants() do if j:IsA("Motor6D") and rest[j.Part0.Name] and not rest[j.Part1.Name] then rest[j.Part1.Name]=rest[j.Part0.Name]*j.C0*j.C1:Inverse() again=true end end end
local root=Instance.new("Folder") root.Name="PlayerBodies" local out={}
for sex,id in {Male=79541940746906,Female=93164320912770} do
 local m=IS:LoadAsset(id) local x=m:GetChildren()[1]
 x:ScaleTo(3.483333) local origin=x.RootPart.CFrame
 local made=Instance.new("Folder") made.Name=sex made.Parent=root local at={}
 for l in PLACE do local f=Instance.new("Part") f.Name=l f.Size=Vector3.one*.05 f.Transparency=1 f.Anchored=true f.CanCollide=false f.CanQuery=false f.CanTouch=false f.CastShadow=false f.Parent=made at[l]=f end
 local bones,rw={},{} for _,b in x:GetDescendants() do if b:IsA("Bone") and limbOf(b.Name) then bones[b.Name]=b rw[b.Name]=origin:ToObjectSpace(b.WorldCFrame) end end
 local top={} for n,b in bones do local l=limbOf(n) if not (b.Parent:IsA("Bone") and bones[b.Parent.Name] and limbOf(b.Parent.Name)==l) then top[n]=l end end
 for n,l in top do bones[n].Parent=at[l] end
 for n,l in top do bones[n].CFrame=rest[l]:ToObjectSpace(PLACE[l]*rw[n]) end
 for name,l in SKIN_LIMB do local p=x[name] for _,c in p:GetChildren() do c:Destroy() end
  local src=TEST["Player Base "..sex] local from=name:find("Eye") and src.PlayerBase_Eye_L or (name:find("Hand") or name:find("Head")) and src.PlayerBase_HeadHands or src.PlayerBase_Shirt
  if from.TextureID~="" then p.TextureID=from.TextureID end p.Color=from.Color p.Material=from.Material
  local sa=from:FindFirstChildOfClass("SurfaceAppearance") if sa then sa:Clone().Parent=p end
  p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
  p:SetAttribute("At",rest[l]:ToObjectSpace(origin:ToObjectSpace(p.CFrame))) p.Parent=at[l] end
 local nb,nm=0,0 for _,d in made:GetDescendants() do if d:IsA("Bone") then nb+=1 elseif d:IsA("MeshPart") then nm+=1 end end out[#out+1]=sex.." bones "..nb.." meshes "..nm.." limbs "..#made:GetChildren()
 m:Destroy()
end
for _,sex in root:GetChildren() do for _,l in sex:GetChildren() do l:SetAttribute("Limb",sc[l.Name].Size) end end -- PlayerBody checks it
root.Parent=chars
return table.concat(out,"\n").." head rest "..tostring(rest.Head.Position)


-- Then run what is below on its own, once the folder above is there: the same bodies cut up, a mesh for each limb
-- (.MalePieces, .FemalePieces), and where each limb is on a body at rest ("Rest"), both for Shared/PlayerBody.
--[[
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
assert(not PB:FindFirstChild("MalePieces"),"already there")
local sc=game.StarterPlayer.StarterCharacter local rest={HumanoidRootPart=CFrame.new(0,3.79326,0)}
local again=true while again do again=false for _,j in sc:GetDescendants() do if j:IsA("Motor6D") and rest[j.Part0.Name] and not rest[j.Part1.Name] then rest[j.Part1.Name]=rest[j.Part0.Name]*j.C0*j.C1:Inverse() again=true end end end
local out={}
for sex,id in {Male=89565126337022,Female=86575427823861} do
 for _,l in PB[sex]:GetChildren() do l:SetAttribute("Rest",rest[l.Name]) end
 local m=IS:LoadAsset(id) local x=m:GetChildren()[1] local made=Instance.new("Folder") made.Name=sex.."Pieces" local n=0
 for _,l in PB[sex]:GetChildren() do local h=l:Clone() h:ClearAllChildren() h.Parent=made end
 for _,p in x:GetChildren() do if p:IsA("BasePart") then
  local eye=p.Name:find("^Eye") local limb=eye and "Head" or p.Name local h=made[limb]
  local from=eye and PB[sex].Head.PlayerBase_Eye_L or (limb=="Head" or limb:find("Hand")) and PB[sex].Head.PlayerBase_Head or PB[sex].UpperTorso.PlayerBase_Shirt
  local cf=CFrame.new(p.Position*SCALE)*p.CFrame.Rotation p:ClearAllChildren() p.Size*=SCALE
  if from.TextureID~="" then p.TextureID=from.TextureID end p.Color=from.Color p.Material=from.Material
  local sa=from:FindFirstChildOfClass("SurfaceAppearance") if sa then sa:Clone().Parent=p end
  p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true
  p:SetAttribute("At",rest[limb]:ToObjectSpace(cf)) p.Name="PlayerBase_"..(eye and p.Name or "Piece") p.Parent=h n+=1 end end
 m:Destroy() made.Parent=PB out[#out+1]=made.Name.." "..n end
return table.concat(out,", ")
]]
