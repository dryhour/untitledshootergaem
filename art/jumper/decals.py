"""The patches on Jumper, white on black: tex/d_*.png (bake.py lays them on)"""
from PIL import Image,ImageDraw,ImageFont
import os; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
BOLT=[(.18,1),(-.42,-.12),(-.04,-.12),(-.20,-1),(.44,.20),(.06,.20),(.34,1)]
def bolt(d,cx,cy,r): d.polygon([(cx+x*r,cy-y*r) for x,y in BOLT],fill=255)
def pic(n,w,h,rows,extra=None):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,x,y,s in rows: d.text((x*2,y*2),t,font=ImageFont.truetype(D,s*2),fill=255,anchor="mm")
    if extra: extra(d)
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
pic("name",384,150,[("JUMPER",192,84,136)],lambda d:d.rectangle((8,8,759,291),outline=255,width=8))
pic("arm",256,200,[],lambda d:(bolt(d,256,200,150),d.arc((70,30,442,370),-55,55,fill=255,width=16),d.arc((70,30,442,370),125,235,fill=255,width=16),d.rectangle((8,8,503,391),outline=255,width=8)))
pic("cap",256,108,[],lambda d:(bolt(d,256,108,88),d.line((40,108,170,108),fill=255,width=16),d.line((342,108,472,108),fill=255,width=16)))
