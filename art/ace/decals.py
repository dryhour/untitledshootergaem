"""The stencils on Ace, white on black: tex/d_*.png (bake.py lays them on)"""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import os; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
def spade(d,cx,cy,r,f=255):
    p=[(0,1),(.16,.72),(.42,.42),(.62,.12),(.66,-.10),(.56,-.32),(.36,-.38),(.16,-.30),(.07,-.22),(.11,-.55),(.24,-.72)]; q=p+[(-x,y) for x,y in p[::-1] if x]; d.polygon([(cx+x*r,cy-y*r) for x,y in q],fill=f)
def pic(n,w,h,rows,extra=None,cut=()):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,x,y,s in rows: d.text((x*2,y*2),t,font=ImageFont.truetype(D,s*2),fill=255,anchor="mm")
    if extra: extra(d)
    for x in cut: d.rectangle((x*2-4,0,x*2+4,h*2),fill=0)      # the bridges of a stencil
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
pic("patch",256,128,[("ACE",166,72,104)],lambda d:(spade(d,120,132,96),d.rectangle((8,8,503,247),outline=255,width=8)))
pic("arm",256,160,[],lambda d:(spade(d,256,166,130),d.rectangle((8,8,503,311),outline=255,width=8)))
pic("num",256,128,[("01",128,74,150)],cut=(94,160)); pic("name",384,128,[("ACE-01",192,72,140)],cut=(66,)) 
pic("warn",256,160,[("CAUTION",128,56,96)],lambda d:[d.polygon([(q,200),(q+44,200),(q+84,290),(q+40,290)],fill=255) for q in range(10,420,88)])
