-- Run in Studio (Edit), never saved into the game: stands the Ghost up in workspace._GhostTest, dressed by a copy of the game's own
-- scripts in which alone he is Scanner2. Standing, running, crouching, rifle, pistol, in pieces, and the first-person arms.
-- Delete workspace._GhostTest afterwards.
local old=workspace:FindFirstChild("_GhostTest") if old then old:Destroy() end
local F=Instance.new("Folder") F.Name="_GhostTest" F.Parent=workspace
local AT=CFrame.new(3000,2000,3000) local out={}
local Shared=game.ReplicatedStorage.Shared:Clone() Shared.Name="Shared" Shared.Parent=F
local function edit(m,a,b) local s=m.Source local i,j=s:find(a,1,true) assert(i,"not found: "..a) m.Source=s:sub(1,i-1)..b..s:sub(j+1) end

if not Shared.PlayerBody.Source:find('Scanner2') then edit(Shared.PlayerBody,'Smokes2 = "Reaper"','Smokes2 = "Reaper", Scanner2 = "Ghost"') end
edit(Shared.CharacterPose,'\nreturn CharacterPose','\nCharacterPose.T = { rig = buildRig, hold = holdGun }\nreturn CharacterPose')
local Looks,Body,Held,Pose=require(Shared.AgentLooks),require(Shared.PlayerBody),require(Shared.Held),require(Shared.CharacterPose)
local GunConfig=require(Shared.GunConfig) local LimbIK=require(Shared.Utils.LimbIK)
local GunBuilder=require(game.ServerScriptService.Modules.GunBuilder)
local sc=game.StarterPlayer.StarterCharacter
local function stand(name,x,turn)
 local b=sc:Clone() b.Name=name for _,s in b:GetDescendants() do if s:IsA("LuaSourceContainer") then s:Destroy() end end
 b.HumanoidRootPart.Anchored=true b.Parent=F b:PivotTo(AT*CFrame.new(x,0,0)*CFrame.Angles(0,math.rad(turn or 0),0)) return b
end
local function joint(b,n,x,y,z) for _,d in b:GetDescendants() do if d:IsA("Motor6D") and d.Name==n then d.C0*=CFrame.Angles(math.rad(x),math.rad(y or 0),math.rad(z or 0)) return end end error(n) end
local function apply(b,joints) for n,cf in joints do for _,d in b:GetDescendants() do if d:IsA("Motor6D") and d.Name==n then d.C0=d.C0*cf end end end end
local POSE={Run={RightHip={50},RightKnee={-65},LeftHip={-30},LeftKnee={-50},LeftShoulder={45},LeftElbow={80},RightShoulder={-40},RightElbow={70},Waist={-8}},
 Crouch={RightHip={95},RightKnee={-105},LeftHip={35},LeftKnee={-110},LeftAnkle={20},Waist={-12},Neck={6}}}
local changed=0
local function hits(b) for _,p in sc:GetChildren() do if p:IsA("BasePart") then local q=b[p.Name] if (q.Size-p.Size).Magnitude>1e-4 or q.CanQuery~=p.CanQuery or q.CanCollide~=p.CanCollide or q.CanTouch~=p.CanTouch then changed+=1 end end end
 for _,d in b:GetDescendants() do if d:IsA("BasePart") and not sc:FindFirstChild(d.Name) and (d.CanQuery or d.CanCollide or d.CanTouch) then changed+=1 out[#out+1]="touchable: "..d:GetFullName() end end end
local x=0
for _,name in {"Stand","Run","Crouch","Rifle","Pistol","Pieces"} do
 local b=stand(name,x) x+=5
 for n,a in POSE[name] or {} do joint(b,n,a[1],a[2],a[3]) end
 Looks.dress(b,"Scanner2") hits(b) if name=="Stand" then out[#out+1]="wears "..tostring(b:GetAttribute("PlayerBody")) end
 local gun=({Rifle="Klobb M4-A1 TACTICAL",Pistol="Klobb M1911"})[name]
 if gun then local tool=GunBuilder:build(gun) GunBuilder:fitToHand(tool,b) Held.dress(b,tool) local rig=Pose.T.rig(b) local hold,stance=Pose.T.hold(rig,Held.look(b)) apply(b,hold.aimJoints) joint(b,"Waist",0,-math.deg(stance)) joint(b,"Neck",0,math.deg(stance)) tool:Destroy() end
 if name=="Pieces" then Body.cut(b) for _,d in b:GetDescendants() do if d:IsA("Motor6D") then d.Enabled=false end end
  local mid=b.LowerTorso.Position for _,p in b:GetChildren() do if p:IsA("BasePart") then p.Anchored=true local away=p.Position-mid p.CFrame+=Vector3.new(away.X*.8,away.Y*.35,0) for _,m in p:GetChildren() do if m:IsA("MeshPart") then m.Anchored=true m.CFrame=p.CFrame*m:GetAttribute("At") end end end end end
end
out[#out+1]="hit parts changed "..changed
-- what we see of ourselves: our arms on a rifle
do
 local b=F.Stand local tool=GunBuilder:build("Klobb M4-A1 TACTICAL") local cfg=GunConfig["Klobb M4-A1 TACTICAL"] local A=cfg.Arms local scale=A.Scale or 1 local M=Instance.new("Model") M.Name="Arms" M.Parent=F
 for _,p in tool:GetDescendants() do if p:IsA("BasePart") then p.Anchored=true p.CanCollide=false end end
 local eye=AT*CFrame.new(-14,2,0) local body=tool.gun local G=Instance.new("Model") for _,c in tool:GetChildren() do c.Parent=G end G.Parent=M
 local aim=eye*cfg.HipOffset*body.Sight.CFrame:Inverse() local d=aim*body.CFrame:Inverse() for _,p in G:GetDescendants() do if p:IsA("BasePart") then p.CFrame=d*p.CFrame end end
 local arms={} for _,side in {"Right","Left"} do local parts={} for _,s in {"UpperArm","LowerArm","Hand"} do local c=sc[side..s]:Clone() for _,q in c:GetChildren() do if q:IsA("Attachment") then q.Position*=scale elseif q:IsA("JointInstance") then q:Destroy() end end c.Size*=scale c.Anchored=true c.CanCollide=false c.Parent=M parts[#parts+1]=c end
  local u,l,h=parts[1],parts[2],parts[3] local P=function(p,n) return p[side..n].Position end
  local arm={side=side,parts=parts,upper=u,lower=l,hand=h,shoulderA=P(u,"ShoulderRigAttachment"),elbowA=P(u,"ElbowRigAttachment"),elbowB=P(l,"ElbowRigAttachment"),wristB=P(l,"WristRigAttachment"),wristC=P(h,"WristRigAttachment"),gripC=P(h,"GripAttachment")} arm.upperLength=(arm.elbowA-arm.shoulderA).Magnitude arm.lowerLength=(arm.wristB-arm.elbowB).Magnitude
  h.CFrame=body[side.."Grip"].WorldCFrame*CFrame.new(-arm.gripC) u.CFrame,l.CFrame=LimbIK.solve(arm,h.CFrame,eye*A[side.."Shoulder"],eye:VectorToWorldSpace(A[side.."ElbowPole"])) arms[#arms+1]=arm end
 local d2=Body.arms(M,b,arms,scale,tool) Body.pose(d2,eye) out[#out+1]="first person meshes "..#d2.meshes.." eye at "..tostring(eye.Position)
end
-- the eyes turn on bones of their own
local n=0 for _,d in F.Run:GetDescendants() do if d:IsA("Bone") and (d.Name=="eye_l" or d.Name=="eye_r") then d.CFrame*=CFrame.Angles(0,0,math.rad(20)) n+=1 end end out[#out+1]="eye bones "..n
local e=0 for _,m in F.Pieces.Head:GetChildren() do if m.Name=="PlayerBase_Eyes" then e+=1 end end out[#out+1]="eyes on the pieces "..e
return table.concat(out,"\n")
