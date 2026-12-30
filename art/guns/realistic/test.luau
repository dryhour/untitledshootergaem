-- Run once in Edit, then return _G.USGUN.test(1,60): builds every gun of ZZGUN_ready and its old one with a patched copy of the game's own GunBuilder (irons, default sight, each attachment) and compares them.
-- _G.USGUN.old = new mesh id -> old mesh id, so that the parts scripts know by number are found; the live builder is not touched.
_G.USGUN=_G.USGUN or {}
_G.USGUN.ids=function() local old,list={},{} for _,g in game.ServerStorage.ZZGUN_ready:GetChildren() do local src=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(g.Name,true) for _,p in g:GetDescendants() do if p:IsA("MeshPart") then local b,bd=nil,1e9
 for _,q in src:GetDescendants() do if q:IsA("MeshPart") and q.Name==p.Name then local d=(q.Position-p.Position).Magnitude+(q.Size-p.Size).Magnitude if d<bd then b,bd=q,d end end end old[p.MeshId]=b.MeshId list[#list+1]=g.Name.."|"..p.Name.."|"..b.MeshId:match("%d+").."|"..p.MeshId:match("%d+") if bd>.001 then list[#list+1]="FAR "..bd end end end end _G.USGUN.old=old return list end
_G.USGUN.test=function(from,to) _G.USGUN.ids() local names={} for _,g in game.ServerStorage.ZZGUN_ready:GetChildren() do if g.Name~="RC Scope" then names[#names+1]=g.Name end end table.sort(names)
local o={} local gb=game.ServerScriptService.Modules:FindFirstChild("GunBuilder") local before=gb.Source
local c=gb:Clone() c.Name="ZZGUN_builder" c.Archivable=false
local s,n=before:gsub('ReplicatedStorage%.Assets%.Models%.Guns:FindFirstChild%(gunType, true%)','(_G.USGUN.src or ReplicatedStorage.Assets.Models.Guns):FindFirstChild(gunType, true)') local n2 s,n2=s:gsub("part%.MeshId","(_G.USGUN.old[part.MeshId] or part.MeshId)")
c.Source=s c.Parent=gb.Parent o[#o+1]="patched copy "..n.."+"..n2.." of "..#names.." guns"
local ok,B=pcall(require,c)
if not ok then o[#o+1]=tostring(B) else
 local Att=require(game.ReplicatedStorage.Shared.Attachments) local fits={{"irons",{}},{"default",nil}} for name,a in Att.All do fits[#fits+1]={name,{[a.Slot or "Sight"]=name}} end
 for gi=from,math.min(to,#names) do local G=names[gi] local g=game.ServerStorage.ZZGUN_ready[G]
  local ids={} for _,p in g:GetDescendants() do if p:IsA("MeshPart") then ids[p.MeshId]=true end end
  local function build(new,fit) _G.USGUN.src=nil if new then local fake=Instance.new("Folder") local cat=Instance.new("Folder") cat.Name=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(G,true).Parent.Name cat.Parent=fake g:Clone().Parent=cat _G.USGUN.src=fake end local r=B:build(G,fit) _G.USGUN.src=nil return r end
  local fine,bad,W,WA,used,info=0,{},0,"",{},""
  for _,f in fits do local good,why=pcall(function()
   local a,b=build(false,f[2]),build(true,f[2]) assert(a and b,"nil") local worst,at=0,"" local function cmp(x,y,nn) local d=(x-y).Magnitude if d>worst then worst,at=d,nn end end
   local u=0 for _,p in b:GetDescendants() do if p:IsA("MeshPart") and ids[p.MeshId] then u+=1 end end used[#used+1]=u
   for _,q in a.gun:GetChildren() do if q:IsA("Attachment") then local w=b.gun:FindFirstChild(q.Name) if not w then error("no "..q.Name) end cmp(q.Position,w.Position,q.Name) cmp(q.CFrame.LookVector,w.CFrame.LookVector,q.Name.." dir") end end
   local function cnt(t) local k={} for _,p in t:GetChildren() do if p:IsA("BasePart") then k.all=(k.all or 0)+1 k[p.Name]=(k[p.Name] or 0)+1 if p:FindFirstChild("SlideWeld") then k.slides=(k.slides or 0)+1 end end end local r="" for _,x in {"all","Mag","Piece","slides"} do r..=x.." "..(k[x] or 0).." " end return r end
   local ca,cb=cnt(a),cnt(b) if ca~=cb then error("parts "..ca.."/ "..cb) end if f[1]=="irons" then info=cb end cmp(a.gun.Size,b.gun.Size,"size")
   local sa,sb={},{} for _,p in a:GetChildren() do local w=p:FindFirstChild("SlideWeld") if w then sa[#sa+1]=w end end for _,p in b:GetChildren() do local w=p:FindFirstChild("SlideWeld") if w then sb[#sb+1]=w end end
   for i,w in sa do cmp(w:GetAttribute("Back"),sb[i]:GetAttribute("Back"),"slide way") cmp(Vector3.new(w:GetAttribute("Travel")),Vector3.new(sb[i]:GetAttribute("Travel")),"travel") end
   if worst>W then W,WA=worst,f[1].." "..at end a:Destroy() b:Destroy() end)
   if good then fine+=1 else bad[#bad+1]=f[1].." "..tostring(why) end end task.wait()
  o[#o+1]=string.format("%d %s: %d of %d the same, worst %.4f %s, irons: %s, new meshes %s %s",gi,G,fine,#fits,W,WA,info,table.concat(used,","),table.concat(bad," ; ")) end end
c:Destroy() o[#o+1]="live builder untouched: "..tostring(gb.Source==before) return table.concat(o,"\n") end
return "ready"
