"""The mock-ups' pictures out of what was captured in Studio: each thing once on black and once on white, which gives how see-through every dot is.
python3 art.py captures_folder agents_folder     -> img/"""
import sys,os,glob,colorsys
import numpy as np
from PIL import Image,ImageFilter
R,CUT=sys.argv[1:3]; O=os.path.dirname(os.path.abspath(__file__))+"/img/"; os.makedirs(O,exist_ok=True)
F=lambda k:np.asarray(Image.open(glob.glob(f"{R}/*{k}*.jpg")[0]).convert("RGB")).astype(float)/255
def cut(kb,kw,cols,rows,names,pad=6):
    b,w=F(kb),F(kw); a=1-(w-b).mean(2); a=np.clip((a-.06)/.88,0,1); c=np.where(a[...,None]>.02,b/np.maximum(a[...,None],.02),0).clip(0,1)
    solid=a>.97; c[solid]=((b+w)/2)[solid]; im=np.dstack([c,a]); H,W=a.shape
    for i,n in enumerate(names):
        if not n: continue
        x0,x1,y0,y1=[int(round(v)) for v in(W*(i%cols)/cols,W*(i%cols+1)/cols,H*(i//cols)/rows,H*(i//cols+1)/rows)]
        t=im[y0:y1,x0:x1]; m=t[...,3]>.25; ys=np.where(m.sum(1)>1)[0]; xs=np.where(m.sum(0)>1)[0]
        t=t[max(ys[0]-pad,0):ys[-1]+pad,max(xs[0]-pad,0):xs[-1]+pad]; t=t.copy(); t[...,3][t[...,3]<.08]=0
        t[...,:3]=np.clip(t[...,:3]*1.08,0,1)**.9      # a little lighter: they stand on dark cards
        Image.fromarray((t*255).astype("uint8")).save(O+n+".png")
cut("532655","561689",3,3,"usp_dragon m1911 hipower_acid p226 tecci_circuit m1014 l1887_mahogany bloxchester m4_lava".split())
cut("575387","576055",3,3,"scar_arctic ak_royal c8 e22_ember awp_glacier u100 karambit_sapphire knife butterfly_hardened".split())
cut("695730","696381",3,3,"m4 m4_circuit m4_glitch m4_greencamo m4_redcamo m4_nebula m4_neondrip m4_arcticspill m4_amethyst".split())
cut("701233","701916",3,3,"awp_lava ak_nebula m1014_toxic usp_neondrip m1911_maple u100_redcamo combat_nuclear e22_leviathan tecci_jade".split())
cut("705299","705948",1,1,["hero_m4"]); cut("742897","743615",1,1,["hero_karambit"])
cut("747012","747713",2,2,"case1 case2 case3 case_open".split()); cut("809495","810161",2,2,["case4","","m1911_lava","c8_glitch"])
i=Image.open(O+"case4.png"); h,s,v=i.convert("RGB").convert("HSV").split(); h=h.point(lambda x:(x-40)%256); q=Image.merge("HSV",(h,s,v)).convert("RGB"); q.putalpha(i.getchannel("A")); q.save(O+"case5.png")      # (without its picture)
m=Image.fromarray((F("752432")*255).astype("uint8")); W,H=m.size
for k,n in enumerate("nuked lavida oilrig scrims".split()): m.crop((W//2*(k%2)+1,H//2*(k//2)+1,W//2*(k%2+1)-1,H//2*(k//2+1)-1)).resize((1280,720),Image.LANCZOS).save(O+f"map_{n}.jpg",quality=92)
ic=F("756867").mean(2); H,W=ic.shape
for k,n in enumerate("Grenade Flash Smoke C4 Drone Rift Coffin Eye Experience Shock FlameWall FlameArmor Mud Scan WaterWall Soothe Crackers Dropcam Grapple Airstrike BearTrap Graverob Shroud Fog".split()):
    t=ic[H*(k//6)//4:H*(k//6+1)//4,W*(k%6)//6:W*(k%6+1)//6]; e=min(t.shape); x=(t.shape[1]-e)//2; t=np.clip((t[:e,x:x+e]-.04)/.92,0,1); o=np.ones((e,e,4)); o[...,3]=t; Image.fromarray((o*255).astype("uint8")).save(O+f"ab_{n}.png")
from PIL import ImageDraw
for n in "jumper recruit zemlya sailor pigeon ace graverobber reaper ghost".split():      # the portraits off their black
    i=Image.open(O+f"../../icons/{n.capitalize()}.png").convert("RGB"); i=i.crop((54,54,970,970)).resize((640,640),Image.LANCZOS); v=np.asarray(i).max(2); m=Image.fromarray(np.where(v<7,0,255).astype("uint8")); w=Image.new("L",(642,642),0); w.paste(m,(1,1)); ImageDraw.floodfill(w,(0,0),128); k=Image.fromarray(np.where(np.asarray(w)==128,0,255).astype("uint8")).crop((1,1,641,641)).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(1)); i.putalpha(k); i.save(O+f"face_{n}.png")
cut("906329","907044",3,3,"l1887_purple tecci_yellow m1911_pink m1014_white usp_sunset skeleton_obsidian tdagger_blackice butterfly_sapphire bloxchester_burl".split())
b=Image.fromarray((F("811368")*255).astype("uint8")).resize((1920,1080),Image.LANCZOS); b.save(O+"lobby.jpg",quality=92)
if os.path.isdir(CUT):
    for f in glob.glob(CUT+"/*.png"): Image.open(f).save(O+"cut_"+os.path.basename(f))
