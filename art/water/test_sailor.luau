-- Run in Studio (Edit) after store_sailor.luau: stands Sailor up in workspace.WaterTest every way the game shows him, and
-- counts what of the hitbox changed (must be 0). Delete WaterTest afterwards. Copies the scripts first: Studio keeps old requires.
local out={} local AT=CFrame.new(300,903.79,200) local PBS=game.ReplicatedStorage.Assets.Characters.PlayerBodies
local old=workspace:FindFirstChild("WaterTest") if old then old:Destroy() end
local T=Instance.new("Folder") T.Name="WaterTest" T.Parent=workspace
local S=game.ReplicatedStorage.Shared:Clone() S.Name="SharedTest" S.Parent=T local M=game.ServerScriptService.Modules:Clone() M.Name="Mods" M.Parent=T
local AL,P,Held,GC,IK,GB=require(S.AgentLooks),require(S.PlayerBody),require(S.Held),require(S.GunConfig),require(S.Utils.LimbIK),require(M.GunBuilder)
local sc=game.StarterPlayer.StarterCharacter
local function hits(b) local t={} for _,p in b:GetDescendants() do if p:IsA("BasePart") and (p.CanQuery or p.CanCollide) then t[p:GetFullName()]=tostring(p.Size)..tostring(p.CFrame) end end return t end
local function pose(b,t) for j,a in t do for _,q in b:GetDescendants() do if q:IsA("Motor6D") and q.Name==j then q.C0*=CFrame.Angles(math.rad(a[1]),math.rad(a[2]),math.rad(a[3])) end end end end
local RUN={LeftHip={50,0,0},LeftKnee={-55,0,0},RightHip={-30,0,0},RightKnee={-45,0,0},LeftShoulder={-35,0,0},LeftElbow={75,0,0},RightShoulder={40,0,0},RightElbow={75,0,0}}
local CR={LeftHip={92,0,0},LeftKnee={-95,0,0},RightHip={35,0,0},RightKnee={-105,0,0}}
local HOLD={RightShoulder={62,0,8},RightElbow={50,0,0},RightWrist={-22,0,0},LeftShoulder={78,-30,0},LeftElbow={28,0,0}}
local function body(name,at,who) local b=sc:Clone() b.Name=name for _,s in b:GetDescendants() do if s:IsA("LuaSourceContainer") then s:Destroy() end end b.HumanoidRootPart.Anchored=true b.Parent=T b:PivotTo(at)
 local h0=hits(b) AL.dress(b,who or "Smokes1") local h1,d=hits(b),0 for q,v in h1 do if h0[q]~=v then d+=1 end end for q in h0 do if not h1[q] then d+=1 end end out[#out+1]=name.." hit parts changed "..d.." body "..tostring(b:GetAttribute("PlayerBody")) return b end
local ok,e=xpcall(function()
 local F=require(S.FLAGS) local was=F.PLAYER_BODIES if pcall(function() F.PLAYER_BODIES=false end) then out[#out+1]="switch off: "..tostring(P.of("Smokes1")) F.PLAYER_BODIES=was end
 for i,c in {{"Stand",{}},{"Run",RUN},{"CrouchRifle",CR,"C8-Tactical"},{"Pistol",{},"Hawk & Little P226"}} do local b=body(c[1],AT*CFrame.new(i*4,0,0)) pose(b,c[2]) if c[3] then local tool=GB:build(c[3]) pose(b,HOLD) GB:fitToHand(tool,b) Held.dress(b,tool) end end
 local Fo=Instance.new("Folder") Fo.Name="Pieces" Fo.Parent=T for _,l in PBS.SailorPieces:GetChildren() do local r=l:GetAttribute("Rest") for _,p in l:GetChildren() do local q=p:Clone() q.CFrame=AT*CFrame.new(24,0,0)*CFrame.new(r.Position*.45)*r*p:GetAttribute("At") q.Parent=Fo end end
 -- first person: arms round a rifle and a pistol, then our own legs from above
 for i,g in {"C8-Tactical","Hawk & Little P226"} do
  local tool=GB:build(g) local b=T.Stand local cfg=GC[g] local arms=cfg.Arms or {} local view=AT*CFrame.new(30+i*10,1.2,0) local sca=arms.Scale or 1
  local mdl=Instance.new("Model") mdl.Name="FP"..i mdl.Parent=T local gun=Instance.new("Model") gun.Name="G" for _,c in tool:GetDescendants() do if c:IsA("BasePart") and c.Name~="Handle" then local k=c:Clone() k.Anchored=true for _,z in k:GetDescendants() do if z:IsA("JointInstance") or z:IsA("WeldConstraint") then z:Destroy() end end k.Parent=gun end end gun.Parent=mdl
  local gb=gun:FindFirstChild("gun") gun.PrimaryPart=gb local rel=gb.CFrame:Inverse()*gb.Sight.WorldCFrame gun:PivotTo(view*CFrame.new(.45,-.42,-1.1)*rel:Inverse()) local list={}
  for _,side in {"Right","Left"} do local parts={} for _,n in {"UpperArm","LowerArm","Hand"} do local c=b[side..n]:Clone() for _,z in c:GetDescendants() do if z:IsA("JointInstance") then z:Destroy() end end c.Anchored=true c.Size*=sca for _,z in c:GetChildren() do if z:IsA("Attachment") then z.Position*=sca end end c.Parent=mdl parts[#parts+1]=c end
   local u,l,h=parts[1],parts[2],parts[3] local pt=function(p,n) return p[side..n].Position end
   local arm={side=side,parts=parts,upper=u,lower=l,hand=h,shoulderA=pt(u,"ShoulderRigAttachment"),elbowA=pt(u,"ElbowRigAttachment"),elbowB=pt(l,"ElbowRigAttachment"),wristB=pt(l,"WristRigAttachment"),wristC=pt(h,"WristRigAttachment"),gripC=pt(h,"GripAttachment")}
   arm.upperLength=(arm.elbowA-arm.shoulderA).Magnitude arm.lowerLength=(arm.wristB-arm.elbowB).Magnitude h.CFrame=gb[side.."Grip"].WorldCFrame*CFrame.new(-arm.gripC)
   u.CFrame,l.CFrame=IK.solve(arm,h.CFrame,view*arms[side.."Shoulder"],view:VectorToWorldSpace(arms[side.."ElbowPole"])) list[#list+1]=arm end
  local d=P.arms(mdl,b,list,sca,tool) out[#out+1]="arms "..tostring(d and #d.meshes) P.pose(d,view)
 end
 local b=body("L",AT*CFrame.new(64,0,0)) local m=Instance.new("Model") m.Name="Legs" m.Parent=T local limbs={} for _,n in {"LowerTorso","LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot"} do local c=b[n]:Clone() for _,z in c:GetDescendants() do if z:IsA("JointInstance") or z.Name:find("^PlayerBase_") then z:Destroy() end end c.Anchored=true c.Parent=m limbs[n]=c end
 local d=P.legs(m,b,limbs) out[#out+1]="legs "..tostring(d and #d.meshes) P.pose(d,AT*CFrame.new(64,1.2,0)) for _,x in b:GetDescendants() do if x:IsA("BasePart") then x.LocalTransparencyModifier=1 x.Transparency=1 end end
end,debug.traceback) out[#out+1]=tostring(ok).." "..tostring(e)
return table.concat(out,"\n")
