# the lettering of the defuser: its screen, its keys and the stencil on its near edge (white on black, used as masks by bake.py)
from PIL import Image,ImageDraw,ImageFont; import os,math
H=os.path.dirname(os.path.abspath(__file__))+'/tex/'; F=lambda s,i=1:ImageFont.truetype('/System/Library/Fonts/Menlo.ttc',s,index=i)
def new(w,h): im=Image.new('L',(w,h),0); return im,ImageDraw.Draw(im)
# screen: .70 x .24 studs, 2000 px a stud. The bar's slot is .06 below the middle (BombController's Bar goes in it)
im,d=new(1400,480); d.rectangle((14,14,1385,465),outline=150,width=5)
d.text((50,40),'DEFUSE LINK',font=F(74),fill=255); d.text((1350,40),'CH 07',font=F(74),fill=190,anchor='ra')
for x in range(50,1351,50): d.line((x,150,x,290),fill=42,width=3)
for y in range(150,291,35): d.line((50,y,1350,y),fill=42,width=3)
P=[(x,220-58*math.exp(-((x%325-160)/38)**2)*math.sin((x%325-160)/13)-5*math.sin(x/17)) for x in range(50,1351,3)]; d.line(P,fill=255,width=8,joint='curve')
d.rectangle((58,320,1341,400),outline=235,width=6); [d.line((60+x*128,408,60+x*128,436),fill=200,width=6) for x in range(11)]
im.save(H+'dec_def_screen.png')
# keys: a sheet over all eight, .72 x .26 studs, the same scale
im,d=new(1440,520)
for i,t in enumerate(('1','2','3','CLR','4','5','6','ENT')): d.text((180+(i%4)*360,130+(i//4)*260),t,font=F(120 if len(t)<2 else 84),fill=255,anchor='mm')
im.save(H+'dec_def_keys.png')
im,d=new(1200,200); d.text((600,100),'EOD  DEFUSE UNIT  MK 7',font=F(82),fill=255,anchor='mm'); im.save(H+'dec_def_edge.png')
