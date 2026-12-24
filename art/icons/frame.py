"""Puts a portrait on black, in the white frame the menu pictures have:  python3 frame.py render.png out.png"""
import sys; from PIL import Image,ImageDraw
a=Image.open(sys.argv[1]).convert("RGBA"); s=a.width/1024; b=Image.new("RGBA",a.size,(0,0,0,255)); b.alpha_composite(a); b=b.convert("RGB")
ImageDraw.Draw(b).rectangle([15*s,15*s,1009*s-1,1009*s-1],outline=(255,255,255),width=round(25*s)); b.save(sys.argv[2])
