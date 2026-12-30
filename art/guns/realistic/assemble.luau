-- Puts the uploaded parts together as guns in ServerStorage.ZZGUN_ready, each part at its old one's place and in its old group (run with execute_luau in Edit).
-- Models 91761691629064 (out/m4.fbx), 113282841880475 (out/ar.fbx), 132846662044871 (out/colt.fbx) and 104502515405600 (out/scar.fbx) inserted into ServerStorage as ZZGUN_new_m4, _ar, _colt and _scar.
local SS=game.ServerStorage local o={} local F={} for _,n in {"m4","ar","colt","scar"} do F[n]=SS["ZZGUN_new_"..n] end
-- same table as LIB in guns.py: old mesh number = file/part
local LIB={["4687713629"]="m4/M4 STD Grip",["4687702444"]="m4/30rd 5.56x45 NATO STD Magazine",["4676209826"]="m4/Release",["4687704359"]="m4/Stock",["4676212875"]="m4/Switch",["4676208387"]="m4/Catch",["4691143510"]="m4/Part",["4676192984"]="m4/Charging Handle",["4691187535"]="m4/M4 Railed Handguard",["4676196012"]="m4/Bolt",["4691583051"]="m4/Carry Handle",["4687714979"]="m4/Barrel",["4687740987"]="m4/Front Sight",
["4691178917"]="ar/Carry Handle",["4687731726"]="ar/Handguard",["4515386485"]="ar/Magazine",["4676205337"]="ar/Part XR177",["4676218789"]="ar/Trigger",["4676214442"]="ar/Screws",["4676204374"]="ar/20rd 5.56x45 NATO STD Magazine",["4676192317"]="ar/Part M16",["4676194526"]="ar/Unfinished",
["4545664251"]="colt/Hammer",["4545663362"]="colt/Trigger",["4545657537"]="colt/Frame",["4545658051"]="colt/Slide",["4545660313"]="colt/Constant",["4545661781"]="colt/Wood",["4545668154"]="colt/Magazine",["4666680700"]="colt/Trigger PX",["4820885955"]="colt/Slide Ace",["4820887296"]="colt/Constant Ace",["4357277365"]="colt/Trigger Ace",
["4900681266"]="scar/Sight Base",["4900680737"]="scar/Sight Post",["4900676180"]="scar/Front Sight",["4900668147"]="scar/Grip",["4900666213"]="scar/Bolt",["4900665576"]="scar/Stock End",["4900663094"]="scar/Part",["4900669870"]="scar/Barrel",["4900671804"]="scar/Release Rig",["4900673934"]="scar/Constant",["4900677893"]="scar/Catch Rig",["4900701001"]="scar/Constant H",["4900686620"]="scar/Part H",["4900694264"]="scar/Bolt H",["4900712114"]="scar/Magazine H"}
-- which way round each file came in: front part, back part (the front must be at smaller X)
local TURN={} for n,t in {m4={"Barrel","Stock"},ar={"Handguard","Unfinished"},colt={"Trigger","Wood"},scar={"Barrel","Stock End"}} do local a,b=F[n]:FindFirstChild(t[1],true),F[n]:FindFirstChild(t[2],true)
 local rel=a.CFrame.Rotation:Inverse()*(a.Position-b.Position) TURN[n]=rel.X>0 and CFrame.Angles(0,math.pi,0) or CFrame.new() o[#o+1]=n..": "..t[1].." from "..t[2].." "..tostring(rel)..(rel.X>0 and " turned back" or " right way round") end
local hold=SS:FindFirstChild("ZZGUN_ready") if hold then hold:Destroy() end hold=Instance.new("Folder") hold.Name="ZZGUN_ready"
for _,name in {"Klobb M4-A1 TACTICAL","C8-Tactical","Klobb POLICE M4-A1","Klobb XR177","Klobb M-16-A1","Klobb M1911","Hawk & Little PX9109L","AceShot .45","Forge Tac SCAR L","Forge Tac SCAR H"} do
 local src=game.ReplicatedStorage.Assets.Models.Guns:FindFirstChild(name,true) local worst,at,count,extra=0,"",0,{}
 local function copy(from,into) for _,p in from:GetChildren() do
  if p:IsA("MeshPart") then local f,pn=LIB[p.MeshId:match("%d+")]:match("^(%w+)/(.+)$") local n=F[f]:FindFirstChild(pn,true) if not n then error(name.." has no "..p.Name) end
   local d=n.Size-p.Size local w=math.max(math.abs(d.X),math.abs(d.Y),math.abs(d.Z)) if w>worst then worst,at=w,p.Name end
   n=n:Clone() n:ClearAllChildren() n.Name=p.Name if p.Name~="Barrel" then n.Size=p.Size end count+=1
   n.CFrame=p.CFrame*TURN[f] n.Anchored=p.Anchored n.CanCollide=p.CanCollide n.CanTouch=p.CanTouch n.CanQuery=p.CanQuery n.CastShadow=p.CastShadow n.Massless=p.Massless n.CollisionFidelity=Enum.CollisionFidelity.Box n.RenderFidelity=Enum.RenderFidelity.Automatic
   n.Color=p.Color n.Material=p.Material n.MaterialVariant=p.MaterialVariant n.Reflectance=p.Reflectance n.Transparency=p.Transparency n.TextureID="" for k,v in p:GetAttributes() do n:SetAttribute(k,v) end n.Parent=into
   for _,c in p:GetChildren() do extra[#extra+1]=p.Name.."/"..c.Name.." "..c.ClassName end
  elseif p:IsA("Model") or p:IsA("Folder") then local g=Instance.new(p.ClassName) g.Name=p.Name for k,v in p:GetAttributes() do g:SetAttribute(k,v) end g.Parent=into copy(p,g)
  else extra[#extra+1]=p.Name.." "..p.ClassName end end end
 local m=Instance.new("Model") m.Name=name for k,v in src:GetAttributes() do m:SetAttribute(k,v) end copy(src,m) m.Parent=hold
 o[#o+1]=string.format("%s: %d parts, biggest size difference before fitting %.4f (%s), left out: %s",name,count,worst,at,table.concat(extra,", ")) end
hold.Parent=SS for _,m in F do m:Destroy() end return table.concat(o,"\n")
