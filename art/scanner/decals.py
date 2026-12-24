"""What bake.py lays on her: the patches (white on black), the tablet's map, and her blue eyes -> tex/"""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import os,math,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); D="/System/Library/Fonts/Supplemental/Arial Narrow Bold.ttf"
def pic(n,w,h,rows,extra=None):
    im=Image.new("L",(w*2,h*2)); d=ImageDraw.Draw(im)
    for t,x,y,s in rows: d.text((x*2,y*2),t,font=ImageFont.truetype(D,s*2),fill=255,anchor="mm")
    if extra: extra(d)
    im.resize((w,h),Image.LANCZOS).save(f"{H}/tex/d_{n}.png")
def quake(d,x0,x1,y,h,w):      # what a seismograph draws
    P=[]
    for i in range(121): t=i/120; e=math.exp(-((t-.45)/.16)**2); P.append((x0+(x1-x0)*t,y-h*e*math.sin(t*64)*(1 if t<.45 else .8)))
    d.line(P,fill=255,width=w,joint="curve")
def rings(d,cx,cy,R,w,a=180,b=360):
    for r in R: d.arc((cx-r,cy-r,cx+r,cy+r),a,b,fill=255,width=w)
pic("name",384,116,[("ЗЕМЛЯ",192,60,92)],lambda d:d.rectangle((6,6,761,225),outline=255,width=6))
pic("arm",256,220,[],lambda d:(d.rounded_rectangle((8,8,503,431),40,outline=255,width=12),rings(d,256,230,(60,110,160),14),d.ellipse((240,214,272,246),fill=255),quake(d,50,462,330,66,12)))
pic("back",320,142,[],lambda d:(d.rectangle((6,6,633,277),outline=255,width=8),rings(d,120,190,(36,70,104),12),d.ellipse((108,178,132,202),fill=255),quake(d,240,600,150,90,10)))
# the map: contour lines, what she has heard
n=np.random.default_rng(5); w,h=264,404; y,x=np.mgrid[0:h,0:w]/264.; f=sum(a*np.sin(p*x*6+q*y*5+r) for a,p,q,r in n.uniform((.3,.4,.4,0),(1,1.7,1.7,6.3),(7,4))); g=np.abs(((f*1.6)%1)-.5); c=np.clip((g-.42)/.05,0,1); im=np.zeros((h,w,3)); im[:]=(8,30,20); im+=c[...,None]*np.array((40,120,72)); im=Image.fromarray(np.clip(im,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
for r in(34,68,102): d.ellipse((132-r,210-r,132+r,210+r),outline=(90,215,130),width=3)
d.line((132,210,204,138),fill=(150,255,180),width=4); d.polygon([(132,196),(122,222),(142,222)],fill=(230,255,235))
for a,b in((176,176),(92,262),(196,240)): d.ellipse((a-7,b-7,a+7,b+7),fill=(255,120,50))
d.rectangle((0,0,w,34),fill=(20,64,42)); d.rectangle((12,12,96,22),fill=(150,220,170)); d.rectangle((222,10,250,24),outline=(150,220,170),width=3); d.rectangle((0,356,w,h),fill=(12,44,30)); P=[(8+i*2,380-16*math.exp(-((i-60)/22)**2)*math.sin(i*.9)) for i in range(124)]; d.line(P,fill=(255,170,60),width=3); im.save(H+"/tex/d_map.png")
# her eyes: the shared picture with a smaller pupil and the iris turned blue
s=Image.open(H+"/../character/textures/PlayerBaseFemale_Eye_Color.png").convert("RGB").resize((1024,1024),Image.LANCZOS); a=np.asarray(s).astype(float)/255; yy,xx=np.mgrid[0:1024,0:1024]; X,Y=xx-511.5,yy-511.5; r=np.hypot(X,Y)
RI,PO,PN=186.,114.,110.; k=np.where(r<PN,PO/PN*.96,np.where(r<RI,(PO+(r-PN)/(RI-PN)*(RI-PO))/np.maximum(r,1),1)); b=a[np.clip(511.5+Y*k,0,1023).astype(int),np.clip(511.5+X*k,0,1023).astype(int)]
L=b.mean(2); t=np.clip((r-PN)/(RI-PN),0,1); lum=np.clip(L/.42,0,1.4)[...,None]; iris=(np.array((.36,.56,.76))*(1-t[...,None]*.42)+np.array((.16,.14,.08))*np.exp(-(t[...,None]/.16)**2))*(.35+.75*lum); inside=(np.clip((RI+3-r)/6,0,1)*np.clip((r-PN+4)/8,0,1))[...,None]; rim=np.exp(-((r-RI+6)/13)**2)[...,None]
c=b*(1-inside)+iris*inside; c=c*(1-rim*.72)+np.array((.05,.10,.17))*rim*.72; white=np.clip((r-RI-4)/8,0,1)[...,None]; g=c.mean(2,keepdims=True); c=c*(1-white)+(c*.75+g*.25*np.array((.98,.99,1.02)))*white
hl=np.exp(-(((X+92)/27)**2+((Y+84)/29)**2)**2)+.35*np.exp(-(((X-84)/14)**2+((Y-84)/14)**2)**2); c=c*(1-hl[...,None]*.92)+hl[...,None]*.92      # the light caught in them
Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8)).resize((512,512),Image.LANCZOS).save(H+"/tex/Zemlya_Eye.png")
