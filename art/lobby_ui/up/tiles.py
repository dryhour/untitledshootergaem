"""The pictures the lobby's own UI needs, out of img/: agent cards, and the tiles that aren't a map. python3 up/tiles.py, then look at up/sheet.png"""
import os
from PIL import Image, ImageDraw, ImageFilter
os.chdir(os.path.dirname(os.path.abspath(__file__))+"/.."); I=lambda n:Image.open("img/"+n).convert("RGBA")
X=dict(ace=0,ghost=0,graverobber=0,jumper=0,pigeon=0,reaper=0,recruit=0,sailor=0,zemlya=0)     # nudges, of the picture
def save(im,n): im.save("up/"+n+".png",optimize=True)
for a in X:
    im=I(f"cut_{a}.png"); A=im.getchannel("A").point(lambda v:255*(v>128)); t=A.getbbox()[1]; bb=A.crop((0,0,1625,t+130)).getbbox(); mid=(bb[0]+bb[2])//2+X[a]; top=t-60     # their head is what is centred
    save(im.crop((mid-330,top,mid+330,top+880)).resize((480,640),Image.LANCZOS),"card_"+a)
def cover(im,w,h,cy=.5):
    k=max(w/im.width,h/im.height); im=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS); x=(im.width-w)//2; y=round((im.height-h)*cy); return im.crop((x,y,x+w,y+h))
up=lambda im:im.crop((0,0,im.width,round(im.height*.62)))      # the walls only: the floor has the map's compass on it
def tint(im,c,a): return Image.alpha_composite(im,Image.new("RGBA",im.size,c+(round(a*255),)))
def put(im,p,h,x,y,rot=0):
    p=p.resize((round(p.width*h/p.height),round(h)),Image.LANCZOS)
    if rot: p=p.rotate(rot,Image.BICUBIC,expand=True)
    sh=Image.new("RGBA",im.size); sh.paste((0,0,0,170),(round(x),round(y+8)),p.getchannel("A")); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(8))); l=Image.new("RGBA",im.size); l.paste(p,(round(x),round(y)),p); im.alpha_composite(l)
red,green=(235,95,75),(60,175,120)
def duel(w,h,who,k,dx,dy):
    b=cover(up(I("map_scrims.jpg")),w,h,.1); L=tint(b.crop((0,0,w//2,h)),red,.55); R=tint(b.crop((w//2,0,w,h)),green,.5)
    for side,n in((L,who[0]),(R,who[1])):
        p=I(n); p=p.crop(p.getchannel("A").getbbox()); hh=h*k; ww=p.width*hh/p.height; put(side,p,hh,side.width/2-ww/2+(dx if side is L else -dx),h*dy)
    o=Image.new("RGBA",(w,h)); o.paste(L,(0,0)); o.paste(R,(w//2,0)); ImageDraw.Draw(o).rectangle((w//2-4,0,w//2+4,h),fill=(255,255,255,255)); return o
save(duel(840,420,("face_jumper.png","face_zemlya.png"),1.12,0,.05),"tile_1v1"); save(duel(1180,220,("face_jumper.png","face_zemlya.png"),1.9,0,.03),"wide_1v1")
def guns(w,h,l):
    b=tint(cover(I("map_nuked.jpg").crop((0,0,I("map_nuked.jpg").width,round(I("map_nuked.jpg").height*.5))),w,h,.3),(8,9,12),.5)
    for n,ww,x,y in l: p=I(n+".png"); put(b,p,ww*p.height/p.width,x,y,7)
    return b
save(guns(840,420,[("m1014_toxic",640,110,20),("ak_nebula",600,120,170)]),"tile_guns"); save(guns(1180,220,[("ak_nebula",460,60,10),("m1014_toxic",520,600,10)]),"wide_guns")
save(I("case4.png"),"tile_case"); save(I("ak_royal.png"),"tile_locker")
names=[f[:-4] for f in sorted(os.listdir("up")) if f.endswith(".png") and f!="sheet.png"]; S=Image.new("RGB",(1980,1560),(40,44,52)); x=y=0; rowh=0
for n in names:
    p=Image.open(f"up/{n}.png").convert("RGBA"); k=min(1,380/p.width if n.startswith("card") else 1,620/p.width); p=p.resize((round(p.width*k),round(p.height*k)))
    if x+p.width>1980: x=0; y+=rowh+10; rowh=0
    S.paste(p,(x,y),p); x+=p.width+10; rowh=max(rowh,p.height)
S.save("up/sheet.png")
