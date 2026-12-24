"""Puts the render on black, in the white frame the other menu pictures have:  python3 frame.py render.png out.png"""
import sys; from PIL import Image,ImageDraw,ImageFilter,ImageChops
a=Image.open(sys.argv[1]).convert("RGBA"); N=a.width; b=Image.new("RGBA",a.size,(0,0,0,255)); b.alpha_composite(a); b=b.convert("RGB")
lit=b.convert("L").point(lambda v:255 if v>=252 else 0); eye=Image.composite(b,Image.new("RGB",b.size),lit); eye.paste((0,0,0),(0,0,N,round(N*.30))); eye.paste((0,0,0),(0,round(N*.50),N,N))      # only the eyes shine
for rad,k in((N/110,.5),(N/40,.35)): b=ImageChops.screen(b,eye.filter(ImageFilter.GaussianBlur(rad)).point(lambda v:min(255,int(v*k*1.6))))
d=ImageDraw.Draw(b); s=N/1024; d.rectangle([15*s,15*s,1009*s-1,1009*s-1],outline=(255,255,255),width=round(25*s)); b.save(sys.argv[2])
