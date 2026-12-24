"""Sailor's patches, white on black: tex/d_*.png (bake.py lays them on). All made up: an anchor over waves, no real service's badge."""
from PIL import Image,ImageDraw,ImageFont
import os,math; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
def anchor(d,cx,cy,r,w):
    d.ellipse((cx-.17*r,cy-1.0*r,cx+.17*r,cy-.66*r),outline=255,width=w); d.line((cx,cy-.68*r,cx,cy+.80*r),fill=255,width=int(w*1.3)); d.line((cx-.42*r,cy-.44*r,cx+.42*r,cy-.44*r),fill=255,width=int(w*1.2)); d.arc((cx-.78*r,cy-.72*r,cx+.78*r,cy+.84*r),18,162,fill=255,width=int(w*1.4))
    for s in(1,-1): x,y=cx+s*.74*r,cy+.30*r; d.polygon([(x-s*.02*r,y-.24*r),(x+s*.16*r,y+.16*r),(x-s*.28*r,y+.10*r)],fill=255)
def wave(d,x0,x1,y,a,l,w): d.line([(x,y+a*math.sin(2*math.pi*(x-x0)/l)) for x in range(int(x0),int(x1)+1,3)],fill=255,width=w,joint="curve")
def pic(n,w,h,rows,extra=None):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,x,y,s in rows: d.text((x*2,y*2),t,font=ImageFont.truetype(D,s*2),fill=255,anchor="mm")
    if extra: extra(d)
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
pic("name",384,136,[("SAILOR",192,76,120)],lambda d:d.rectangle((8,8,759,263),outline=255,width=8))
pic("back",512,168,[("BOAT CREW",256,94,150)],lambda d:d.rectangle((8,8,1015,327),outline=255,width=8))
pic("arm",256,300,[("SAILOR",128,264,56)],lambda d:(d.rectangle((8,8,503,591),outline=255,width=10),anchor(d,256,200,155,24),wave(d,40,472,402,13,108,14),wave(d,40,472,438,13,108,14)))
pic("cap",256,152,[],lambda d:(anchor(d,256,132,112,18),[wave(d,x,x+128,y,11,64,13) for x in(22,362) for y in(120,160,200)],d.rectangle((6,6,505,297),outline=255,width=7)))
