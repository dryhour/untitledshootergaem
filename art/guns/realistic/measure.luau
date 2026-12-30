-- Measures the old guns with rays, without the camera (run with execute_luau in Edit). For each part: how far out its
-- surface is, seen from its six sides, every STEP studs. Then fetch each gun in slices (the tool saves long answers
-- as text files), and unpack.py puts them together:
--   return "SLICE|<gun>|1|".._G.USGUN[<gun>]:sub(1,90000)..string.rep(" ",60000)
-- PreciseConvexDecomposition fills small hollows, so holes can be missing: compare with a photo.
_G.USGUN=_G.USGUN or {}
_G.USGUN.measure=function(GUN,STEP)
local ES=game:GetService("EncodingService")
local g=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(GUN,true)
local h=Instance.new("WorldModel") h.Name="ZZGUN_measure" h.Archivable=false h.Parent=game.ServerStorage
local i=0
for _,d in g:GetDescendants() do if d:IsA("MeshPart") then i+=1
 local c=d:Clone() c:ClearAllChildren() c.Anchored=true c.CanQuery=true c.CollisionFidelity=Enum.CollisionFidelity.PreciseConvexDecomposition c.CFrame=CFrame.new(i*20,0,0) c.Name=tostring(i) c:SetAttribute("n",d.Name) c.Parent=h
end end
task.wait(2)
local out={}
local ok,err=pcall(function()
for k=1,i do local c=h[tostring(k)]
 local s=c.Size
 local rec={n=c:GetAttribute("n"),id=c.MeshId:match("%d+"),s={s.X,s.Y,s.Z},maps={}}
 for _,D in {{"+z","X","Y","Z",1},{"-z","X","Y","Z",-1},{"+y","X","Z","Y",1},{"-y","X","Z","Y",-1},{"+x","Z","Y","X",1},{"-x","Z","Y","X",-1}} do
  local U,Vv,W=Vector3.FromAxis(Enum.Axis[D[2]]),Vector3.FromAxis(Enum.Axis[D[3]]),Vector3.FromAxis(Enum.Axis[D[4]])*D[5]
  local su,sv,sw=s:Dot(U),s:Dot(Vv),math.abs(s:Dot(W))
  local nu,nv=math.ceil(su/STEP),math.ceil(sv/STEP)
  local b=buffer.create(nu*nv*2) local n=0
  for a=0,nu-1 do for e=0,nv-1 do
   local o=c.Position+U*(((a+.5)/nu-.5)*su)+Vv*(((e+.5)/nv-.5)*sv)+W*(sw/2+.05)
   local r=h:Raycast(o,-W*(sw+.1))
   buffer.writeu16(b,(e*nu+a)*2,r and math.clamp(math.round(((r.Position-c.Position):Dot(W)/sw+.5)*4000)+1,1,65000) or 0)
  end n+=nv if n>6000 then n=0 task.wait() end end
  rec.maps[D[1]]={nu,nv,buffer.tostring(ES:Base64Encode(ES:CompressBuffer(b,Enum.CompressionAlgorithm.Zstd,19)))}
 end
 table.insert(out,rec)
end end)
h:Destroy()
_G.USGUN[GUN]=game:GetService("HttpService"):JSONEncode(out)
return GUN.." "..tostring(err).." "..#_G.USGUN[GUN]
end
