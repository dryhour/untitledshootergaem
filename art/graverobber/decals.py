"""What is stencilled on the suit, white on black: tex/d_*.png (bake.py lays it on). The number is made up."""
from PIL import Image,ImageDraw,ImageFont
import os; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
def pic(n,w,h,rows):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,y,s,gap in rows:
        f=ImageFont.truetype(D,s*2); W=sum(d.textlength(c,font=f)+gap*2 for c in t)-gap*2; x=(w*2-W)/2
        for c in t:
            q=d.textlength(c,font=f); d.text((x,y*2),c,font=f,fill=255,anchor="lm")
            if c not in "-1TI": d.rectangle((x+q/2-s*.045,y*2-s,x+q/2+s*.045,y*2+s*.9),fill=0)      # the bridges of a stencil
            x+=q+gap*2
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
pic("back",512,300,[("INMATE",70,120,10),("22-0947",205,190,4)])
pic("chest",256,72,[("22-0947",42,80,4)])
pic("leg",96,384,[("0",60,110,0),("9",150,110,0),("4",240,110,0),("7",330,110,0)])
