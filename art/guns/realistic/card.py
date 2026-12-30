"""A picture for trying wraps: circles, a drawn face, numbers and arrows, so stretching, cutting and mirroring show at once. python3 card.py <out.png>"""
import sys; from PIL import Image,ImageDraw,ImageFont
N=1024; im=Image.new('RGB',(N,N)); d=ImageDraw.Draw(im); F=ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc',70)
for y in range(N): d.line([(0,y),(N,y)],fill=(250-int(90*abs(y/N-.5)*2),150+int(60*abs(y/N-.5)*2),200))
for i in range(8):
    for j in range(8):
        x,y=i*128,j*128
        if (i+j)%2: d.rectangle([x,y,x+127,y+127],fill=(120,170,235))
        d.ellipse([x+44,y+44,x+84,y+84],outline=(255,255,255),width=5)
# a plain drawn face, 420 across
x,y=512,520; d.ellipse([x-250,y-270,x+250,y+230],fill=(70,40,110)); d.ellipse([x-180,y-190,x+180,y+210],fill=(255,224,205)); d.pieslice([x-190,y-230,x+190,y+110],180,360,fill=(70,40,110))
for s in (-1,1): d.ellipse([x+s*85-42,y-10,x+s*85+42,y+90],fill=(255,255,255),outline=(30,20,50),width=7); d.ellipse([x+s*85-25,y+12,x+s*85+25,y+80],fill=(40,120,220)); d.ellipse([x+s*85-4,y+20,x+s*85+16,y+42],fill=(255,255,255))
d.arc([x-45,y+95,x+45,y+155],20,160,fill=(190,60,80),width=8)
for t,q in (('1',(40,30)),('2',(900,30)),('3',(40,900)),('4',(900,900)),('TOP',(440,20))): d.text(q,t,font=F,fill=(20,20,40))
im.save(sys.argv[1])
