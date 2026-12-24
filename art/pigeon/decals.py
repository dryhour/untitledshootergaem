"""The patches on Pigeon, white on black: tex/d_*.png (bake.py lays them on)"""
from PIL import Image,ImageDraw,ImageFont
import os; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
BIRD=[(-1,.10),(-.86,.24),(-.72,.25),(-.60,.12),(-.40,.10),(-.30,.42),(-.02,.78),(.42,.98),(.30,.60),(.36,.34),(.56,.16),(1,.02),(.66,-.10),(.94,-.26),(.52,-.28),(.18,-.38),(-.12,-.40),(-.46,-.30),(-.68,-.10),(-.82,.06)]
def bird(d,cx,cy,r): d.polygon([(cx+x*r,cy-y*r) for x,y in BIRD],fill=255); [d.line([(cx+(.02+.13*i)*r,cy-.20*r),(cx+(.04+.10*i)*r,cy-(.52-.05*i)*r)],fill=0,width=9) for i in range(3)]; d.ellipse((cx-.80*r,cy-.19*r,cx-.75*r,cy-.14*r),fill=0)
def pic(n,w,h,rows,extra=None):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,x,y,s in rows: d.text((x*2,y*2),t,font=ImageFont.truetype(D,s*2),fill=255,anchor="mm")
    if extra: extra(d)
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
pic("name",384,140,[("PIGEON",192,78,122)],lambda d:d.rectangle((8,8,759,271),outline=255,width=8))
pic("arm",256,248,[("DEMOLITION",128,212,44)],lambda d:(bird(d,262,196,190),d.rectangle((8,8,503,487),outline=255,width=10)))
pic("swat",768,253,[("SWAT",384,146,268)])
pic("label",256,165,[("CHARGE",128,54,76),("DEMOLITION  M9",128,104,34),("HANDLE WITH CARE",128,138,30)],lambda d:d.rectangle((6,6,505,323),outline=255,width=6))
