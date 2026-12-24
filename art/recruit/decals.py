"""The Recruit's patches, white on black: tex/d_*.png (bake.py lays them on). All made up."""
from PIL import Image,ImageDraw,ImageFont
import os; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
def pic(n,w,h,rows,extra=None):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,x,y,s in rows: d.text((x*2,y*2),t,font=ImageFont.truetype(D,s*2),fill=255,anchor="mm")
    if extra: extra(d)
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
pic("name",384,100,[("RECRUIT",192,56,104)]); pic("side",384,100,[("TRAINEE",192,56,104)])
pic("arm",200,260,[("07",100,196,92)],lambda d:[d.line([(70,y+110),(200,y),(330,y+110)],fill=255,width=30,joint="curve") for y in(70,140)])
