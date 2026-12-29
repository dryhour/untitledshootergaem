"""The 1v1 mode's pictures: Jumper on the left and Zemlya on the right, guns up at each other. python3 up/duel.py -> tile_1v1.png (as the home page has it), wide_1v1.png (PLAY)"""
import os
from PIL import Image, ImageDraw, ImageFilter
os.chdir(os.path.dirname(os.path.abspath(__file__))+"/.."); I=lambda n:Image.open("img/"+n).convert("RGBA")
red,yellow=(235,70,70),(240,200,60)      # Fragger and Scanner, as in Shared/Agents
def cover(im,w,h,cy):
    k=max(w/im.width,h/im.height); im=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS); x=(im.width-w)//2; y=round((im.height-h)*cy); return im.crop((x,y,x+w,y+h))
def tint(im,c,a): return Image.alpha_composite(im,Image.new("RGBA",im.size,c+(round(a*255),)))
def half(b,name,color,left,k,top,over):      # k: how high their picture is, over: how far their gun goes past the middle
    b=tint(b,color,.55); p=I(name); p=p.crop(p.getchannel("A").point(lambda v:255*(v>40)).getbbox()); h=round(k*b.height); p=p.resize((round(p.width*h/p.height),h),Image.LANCZOS)
    x=b.width-p.width+over if left else -over; l=Image.new("RGBA",b.size); l.paste(p,(x,top),p)
    s=Image.new("RGBA",b.size); s.paste((0,0,0,190),(0,8),l.getchannel("A")); b.alpha_composite(s.filter(ImageFilter.GaussianBlur(10))); b.alpha_composite(l); return b
def duel(w,h,k,top,over,line,n):
    m=I("map_scrims.jpg"); b=cover(m.crop((0,0,m.width,round(m.height*.62))),w,h,.1).filter(ImageFilter.GaussianBlur(2)); c=w//2
    o=Image.new("RGBA",(w,h)); o.paste(half(b.crop((0,0,c,h)),"cut_jumper.png",red,True,k,top,over),(0,0)); o.paste(half(b.crop((c,0,w,h)),"cut_zemlya.png",yellow,False,k,top,over),(c,0))
    ImageDraw.Draw(o).rectangle((c-line,0,c+line-1,h),fill=(255,255,255,255)); o.convert("RGB").save(n,optimize=True)
if __name__=="__main__":
    duel(840,592,1.5,40,290,4,"up/tile_1v1.png"); duel(1180,380,2.0,25,30,4,"up/wide_1v1.png")
