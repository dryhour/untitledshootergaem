-- Puts the uploaded parts together as guns in ServerStorage.ZZGUN_ready, each part at its old one's place and in its old group (run with execute_luau in Edit).
-- Models 91761691629064 (out/m4.fbx), 113282841880475 (out/ar.fbx), 132846662044871 (out/colt.fbx) and 104502515405600 (out/scar.fbx) inserted into ServerStorage as ZZGUN_new_m4, _ar, _colt and _scar; 83005493089456 (kalash), 112850228968038 (mp5), 121960841837323 (e22) and 71752933114747 (awper) the same way. Only the guns whose files are there are put together; the others in ZZGUN_ready stay.
local SS=game.ServerStorage local o={} local F={} for _,n in {"m4","ar","colt","scar","kalash","mp5","e22","awper"} do F[n]=SS:FindFirstChild("ZZGUN_new_"..n) end
-- same table as LIB in guns.py: old mesh number = file/part
local LIB={["4687713629"]="m4/M4 STD Grip",["4687702444"]="m4/30rd 5.56x45 NATO STD Magazine",["4676209826"]="m4/Release",["4687704359"]="m4/Stock",["4676212875"]="m4/Switch",["4676208387"]="m4/Catch",["4691143510"]="m4/Part",["4676192984"]="m4/Charging Handle",["4691187535"]="m4/M4 Railed Handguard",["4676196012"]="m4/Bolt",["4691583051"]="m4/Carry Handle",["4687714979"]="m4/Barrel",["4687740987"]="m4/Front Sight",
["4691178917"]="ar/Carry Handle",["4687731726"]="ar/Handguard",["4515386485"]="ar/Magazine",["4676205337"]="ar/Part XR177",["4676218789"]="ar/Trigger",["4676214442"]="ar/Screws",["4676204374"]="ar/20rd 5.56x45 NATO STD Magazine",["4676192317"]="ar/Part M16",["4676194526"]="ar/Unfinished",
["4545664251"]="colt/Hammer",["4545663362"]="colt/Trigger",["4545657537"]="colt/Frame",["4545658051"]="colt/Slide",["4545660313"]="colt/Constant",["4545661781"]="colt/Wood",["4545668154"]="colt/Magazine",["4666680700"]="colt/Trigger PX",["4820885955"]="colt/Slide Ace",["4820887296"]="colt/Constant Ace",["4357277365"]="colt/Trigger Ace",
["4900681266"]="scar/Sight Base",["4900680737"]="scar/Sight Post",["4900676180"]="scar/Front Sight",["4900668147"]="scar/Grip",["4900666213"]="scar/Bolt",["4900665576"]="scar/Stock End",["4900663094"]="scar/Part",["4900669870"]="scar/Barrel",["4900671804"]="scar/Release Rig",["4900673934"]="scar/Constant",["4900677893"]="scar/Catch Rig",["4900701001"]="scar/Constant H",["4900686620"]="scar/Part H",["4900694264"]="scar/Bolt H",["4900712114"]="scar/Magazine H",
["4635934318"]="kalash/Magazine",["4635933482"]="kalash/Constant",["4635938368"]="kalash/Rear",["4635936863"]="kalash/Bolt",["4635931684"]="kalash/Constant2",["4635936362"]="kalash/Barrel",["4635932459"]="kalash/Part",
["4508831044"]="mp5/Stock",["4508832265"]="mp5/Handle",["4508835532"]="mp5/Switch",["4508834331"]="mp5/Magazine",["4508832867"]="mp5/Bolt",["4508828635"]="mp5/Part",
["4545087247"]="e22/Magazine",["4545086051"]="e22/Switches",["4545081648"]="e22/Part",["4545082248"]="e22/Part2",["4545088743"]="e22/Bolt",
["4723329904"]="awper/MeshPart",["4723337069"]="awper/MeshPart 2",["4723320738"]="awper/Bolt",["4723290236"]="awper/Constant",["4723308106"]="awper/StockConstant",["4723324092"]="awper/BoltCenter",["4723301353"]="awper/Stock",["4723291853"]="awper/Part",["4723313094"]="awper/Magazine"}
-- which way round each file came in: front part, back part (the front must be at smaller X)
local TURN={} for n,t in {m4={"Barrel","Stock"},ar={"Handguard","Unfinished"},colt={"Trigger","Wood"},scar={"Barrel","Stock End"},kalash={"Barrel","Constant"},mp5={"Handle","Stock"},e22={"Bolt","Switches"},awper={"Constant","Stock"}} do if not F[n] then continue end local a,b=F[n]:FindFirstChild(t[1],true),F[n]:FindFirstChild(t[2],true)
 local rel=a.CFrame.Rotation:Inverse()*(a.Position-b.Position) TURN[n]=rel.X>0 and CFrame.Angles(0,math.pi,0) or CFrame.new() o[#o+1]=n..": "..t[1].." from "..t[2].." "..tostring(rel)..(rel.X>0 and " turned back" or " right way round") end
local hold=SS:FindFirstChild("ZZGUN_ready") if not hold then hold=Instance.new("Folder") hold.Name="ZZGUN_ready" end
for _,name in {"Klobb M4-A1 TACTICAL","C8-Tactical","Klobb POLICE M4-A1","Klobb XR177","Klobb M-16-A1","Klobb M1911","Hawk & Little PX9109L","AceShot .45","Forge Tac SCAR L","Forge Tac SCAR H","Kalash-200","Charlie and Satina MP-5","E22","AWPer"} do
 local src=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(name,true) local worst,at,count,extra=0,"",0,{}
 local have=true for _,p in src:GetDescendants() do if p:IsA("MeshPart") and not F[LIB[p.MeshId:match("%d+")]:match("^(%w+)/")] then have=false end end if not have then continue end
 local function copy(from,into) for _,p in from:GetChildren() do
  if p:IsA("MeshPart") then local f,pn=LIB[p.MeshId:match("%d+")]:match("^(%w+)/(.+)$") local n=F[f]:FindFirstChild(pn,true) if not n then error(name.." has no "..p.Name) end
   local d=n.Size-p.Size local w=math.max(math.abs(d.X),math.abs(d.Y),math.abs(d.Z)) if w>worst then worst,at=w,p.Name end
   n=n:Clone() n:ClearAllChildren() n.Name=p.Name if p.Name~="Barrel" then n.Size=p.Size end count+=1
   n.CFrame=p.CFrame*TURN[f] n.Anchored=p.Anchored n.CanCollide=p.CanCollide n.CanTouch=p.CanTouch n.CanQuery=p.CanQuery n.CastShadow=p.CastShadow n.Massless=p.Massless n.CollisionFidelity=Enum.CollisionFidelity.Box n.RenderFidelity=Enum.RenderFidelity.Automatic
   n.Color=p.Color n.Material=p.Material n.MaterialVariant=p.MaterialVariant n.Reflectance=p.Reflectance n.Transparency=p.Transparency n.TextureID="" for k,v in p:GetAttributes() do n:SetAttribute(k,v) end n.Parent=into
   for _,c in p:GetChildren() do extra[#extra+1]=p.Name.."/"..c.Name.." "..c.ClassName end
  elseif p:IsA("Model") or p:IsA("Folder") then local g=Instance.new(p.ClassName) g.Name=p.Name for k,v in p:GetAttributes() do g:SetAttribute(k,v) end g.Parent=into copy(p,g)
  else extra[#extra+1]=p.Name.." "..p.ClassName end end end
 local m=Instance.new("Model") m.Name=name for k,v in src:GetAttributes() do m:SetAttribute(k,v) end copy(src,m) local was=hold:FindFirstChild(name) if was then was:Destroy() end m.Parent=hold
 o[#o+1]=string.format("%s: %d parts, biggest size difference before fitting %.4f (%s), left out: %s",name,count,worst,at,table.concat(extra,", ")) end
hold.Parent=SS for _,m in F do m:Destroy() end return table.concat(o,"\n")
