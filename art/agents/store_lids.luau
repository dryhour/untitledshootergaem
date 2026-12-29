-- Run in Studio's command bar (Edit), in the match place and in the lobby. Swaps every new body's head in Assets.Characters.PlayerBodies for the
-- one with eyelids (art/agents/lids.py): the same head, place, size and pictures, and four more bones under `head`: lid_up_l, lid_lo_l, lid_up_r,
-- lid_lo_r. Shut: lid_up.Transform = CFrame.Angles(-math.rad(36),0,0), lid_lo.Transform = CFrame.Angles(math.rad(14),0,0); BlinkController does it.
-- Reaper's is a little wider than his old one since art/reaper/dread.py, so on a body from before that it stops at the size check.
-- Any number of times. The old heads are kept, once, in ServerStorage["Heads before eyelids (backup)"].
local IS=game:GetService("InsertService") local PB=game.ReplicatedStorage.Assets.Characters.PlayerBodies local SCALE=3.483333
local HEADS={Recruit=98720193797510,Robot=80705454312028,Jumper=99412218014452,Pigeon=87217094894221,Zemlya=133060320524234,Sailor=123803313203762,Graverobber=99828542036725,Reaper=105125522120242,Ghost=94155916299314,Male=112969697474535,Female=90688843388105}
local out,ready={},{}
for name,id in HEADS do
 local body=PB:FindFirstChild(name) if not body then out[#out+1]=name..": not in this place" continue end
 local old=body.Head.PlayerBase_Head local head=body.Head:FindFirstChild("head",true) assert(head and head:IsA("Bone"),name)
 local m=IS:LoadAsset(id) local mesh=m:FindFirstChild("PlayerBase_Head",true) local by={} for _,b in m:GetDescendants() do if b:IsA("Bone") then by[b.Name]=b end end
 local missing={} for k in by do if not k:find("^lid_") and k~="root" and not body:FindFirstChild(k,true) then missing[#missing+1]=k end end
 local lids={} for _,k in {"lid_up_l","lid_lo_l","lid_up_r","lid_lo_r"} do local cf=by.head.WorldCFrame:ToObjectSpace(by[k].WorldCFrame) local b=Instance.new("Bone") b.Name=k b.CFrame=cf.Rotation+cf.Position*SCALE lids[#lids+1]=b end
 local at=old:GetAttribute("At") local where=by.head.WorldCFrame:ToObjectSpace(mesh.CFrame) where=where.Rotation+where.Position*SCALE
 local function under(b) return b==body.Head and CFrame.identity or under(b.Parent)*b.CFrame end
 local off=(under(head)*where).Position-at.Position local size=mesh.Size*SCALE-old.Size
 mesh:ClearAllChildren() mesh.Size=old.Size for _,k in {"Material","Color","TextureID","CastShadow","Anchored","CanCollide","CanQuery","CanTouch","Massless","DoubleSided","Transparency"} do mesh[k]=old[k] end
 for _,c in old:GetChildren() do c:Clone().Parent=mesh end for k,v in old:GetAttributes() do mesh:SetAttribute(k,v) end
 mesh.Parent=nil m:Destroy()
 out[#out+1]=("%s: moved %.4f, size off by %.4f, bones it lacks %s"):format(name,off.Magnitude,size.Magnitude,table.concat(missing,","))
 assert(off.Magnitude<((name=="Male" or name=="Female") and .051 or .004) and size.Magnitude<.004,out[#out]) ready[name]={old=old,mesh=mesh,lids=lids,head=head}
end
local SS=game:GetService("ServerStorage") local keep=SS:FindFirstChild("Heads before eyelids (backup)") local first=not keep
if first then keep=Instance.new("Folder") keep.Name="Heads before eyelids (backup)" keep.Parent=SS end
for name,r in ready do
 if first then local c=r.old:Clone() c.Name=name c.Parent=keep end
 local limb=r.old.Parent r.old:Destroy() r.mesh.Parent=limb
 for _,c in r.head:GetChildren() do if c.Name:find("^lid_") then c:Destroy() end end for _,b in r.lids do b.Parent=r.head end r.head:AddTag("Blinks")
end
return table.concat(out,"\n")
