-- Run once in Edit (execute_luau), then _G.USGUN2(<list that assemble2.py prints>): puts uploaded ZZGUN_new_<key> models together as guns in ServerStorage.ZZGUN_ready.
-- The old gun is copied whole and only its meshes are swapped, so groups, joints, names, colours and materials stay. Which way round a file came in is found by comparing it with the old gun.
_G.USGUN2=function(L) local SS=game.ServerStorage local o={} local hold=SS:FindFirstChild("ZZGUN_ready") if not hold then return "no ZZGUN_ready" end
for _,g in L do local key,name,P=g[1],g[2],g[3] local F=SS:FindFirstChild("ZZGUN_new_"..key) if not F then o[#o+1]=key.." NOT INSERTED" continue end
 local src=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(name,true) local function id(p) return p.MeshId:match("%d+") end
 local function new(p) local n=P[id(p)] if not n then return nil end local bk,bn=n:match("^(%w+)/(.+)$") if bk then return nil,bn end if key=="mp7" and F:FindFirstChild(p.Name) then n=p.Name end return F:FindFirstChild(n,true) end
 local ps={} for _,p in src:GetDescendants() do if p:IsA("MeshPart") and new(p) then ps[#ps+1]=p end end local a,b,far=nil,nil,0
 for _,p in ps do for _,q in ps do local d=p.Position.X-q.Position.X if new(p)~=new(q) and d>far then a,b,far=p,q,d end end end
 local R=new(ps[1]).CFrame.Rotation local d=a and R:Inverse()*(new(a).Position-new(b).Position) local way=(not a or d.X>0) and 1 or -1 local TURN=way<0 and CFrame.Angles(0,math.pi,0) or CFrame.new()
 local worst,at,place,lost,kept=0,"",0,{},{} local m=src:Clone() local map,gone={},{}
 for _,p in m:GetDescendants() do if not p:IsA("MeshPart") then if not p:IsA("Model") and not p:IsA("Folder") then kept[#kept+1]=p.Name.." "..p.ClassName end continue end
  local n,bn=new(p) if not n and bn then for _,x in hold:GetDescendants() do if x:IsA("MeshPart") and x.Name==bn and x:FindFirstAncestor("Klobb M4-A1 TACTICAL") then n=x end end end
  if not n then lost[#lost+1]=p.Name.." "..id(p) continue end
  local d=n.Size-p.Size local w=math.max(math.abs(d.X),math.abs(d.Y),math.abs(d.Z)) if w>worst then worst,at=w,p.Name end
  if a and not bn then local r=TURN*(R:Inverse()*(n.Position-new(b).Position))-(p.Position-b.Position) if r.Magnitude>place then place=r.Magnitude end end
  n=n:Clone() n:ClearAllChildren() n.Name=p.Name n.Size=p.Size n.PivotOffset=p.PivotOffset
  n.CFrame=p.CFrame*(bn and CFrame.new() or TURN) n.Anchored=p.Anchored n.CanCollide=p.CanCollide n.CanTouch=p.CanTouch n.CanQuery=p.CanQuery n.CastShadow=p.CastShadow n.Massless=p.Massless n.CollisionFidelity=Enum.CollisionFidelity.Box n.RenderFidelity=Enum.RenderFidelity.Automatic
  n.Color=p.Color n.Material=p.Material n.MaterialVariant=p.MaterialVariant n.Reflectance=p.Reflectance n.Transparency=p.Transparency n.TextureID="" for k,v in p:GetAttributes() do n:SetAttribute(k,v) end map[p]=n end
 local joints={} for _,j in m:GetDescendants() do if j:IsA("JointInstance") or j:IsA("WeldConstraint") then joints[j]={j.Part0,j.Part1,j:IsA("JointInstance") and j.C0,j:IsA("JointInstance") and j.C1} end end
 for p,n in map do local at=p.Parent for _,c in p:GetChildren() do if not map[c] then c.Parent=n end end gone[#gone+1]={p,n,map[at] or at} end for _,x in gone do x[1].Parent=nil end for _,x in gone do x[2].Parent=x[3] end
 for j,x in joints do for i,k in {"Part0","Part1"} do if x[i] then j[k]=map[x[i]] or x[i] end end if x[3] and way<0 then if map[x[1]] then j.C0=TURN:Inverse()*x[3] end if map[x[2]] then j.C1=TURN:Inverse()*x[4] end end end
 if src:IsA("Model") and src.PrimaryPart then for p,n in map do if p.Name==src.PrimaryPart.Name then m.PrimaryPart=n end end end
 local was=hold:FindFirstChild(name) if was then was:Destroy() end m.Parent=hold if #lost==0 then F:Destroy() end local old,now,tie=#src:GetDescendants(),#m:GetDescendants(),0 for j in joints do if j.Part0 and j.Part1 and j.Part0:IsDescendantOf(m) and j.Part1:IsDescendantOf(m) then tie+=1 end end
 o[#o+1]=string.format("%s: %d meshes, things %d then %d, way %d (came in turned %.0f), size off by %.4f (%s), place off by %.4f, LOST: %s, kept: %s, joints tied %d",name,#gone,old,now,way,math.deg(select(2,R:ToOrientation())),worst,at,place,table.concat(lost,", "),table.concat(kept,", "),tie) end
return table.concat(o,"\n") end return "ready"
