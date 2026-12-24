"""Puts the render on black, in the white frame the other menu pictures have:  python3 frame.py render.png out.png"""
import sys; from PIL import Image,ImageDraw,ImageFilter,ImageChops
a=Image.open(sys.argv[1]).convert("RGBA"); N=a.width; b=Image.new("RGBA",a.size,(0,0,0,255)); b.alpha_composite(a); b=b.convert("RGB"); r,g,_=b.split()
lit=ImageChops.subtract(g,r).point(lambda v:255 if v>45 else 0); eye=Image.composite(b,Image.new("RGB",b.size),lit)
for rad,k in((N/110,.9),(N/34,.75)): b=ImageChops.screen(b,eye.filter(ImageFilter.GaussianBlur(rad)).point(lambda v:min(255,int(v*k*1.6))))
d=ImageDraw.Draw(b); s=N/1024; d.rectangle([15*s,15*s,1009*s-1,1009*s-1],outline=(255,255,255),width=round(25*s)); b.save(sys.argv[2])
