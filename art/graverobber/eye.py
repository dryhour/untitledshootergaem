"""Her dark brown eyes, from the woman's own eye picture:  python3 eye.py"""
from PIL import Image; import numpy as np
im=Image.open("../character/textures/PlayerBaseFemale_Eye_Color.png").convert("RGB"); a=np.asarray(im).astype(float)/255; n=a.shape[0]; yy,xx=np.mgrid[0:n,0:n]; r=np.hypot(xx-n/2+.5,yy-n/2+.5)/n
lum=a.mean(2); ri,rp=.196,.088; k=np.clip((ri-r)/.006,0,1); th=np.arctan2(yy-n/2,xx-n/2); src=lambda rad:tuple(np.clip((n/2+rad*n*f(th)).astype(int),0,n-1) for f in(np.sin,np.cos))
L=lum[src(.118+np.clip((r-rp)/(ri-rp),0,1)*.050)]; iris=np.stack([L*.36+.022,L*.19+.010,L*.10+.006],2)*np.clip((ri-r)/.03,.18,1)[...,None]; pup=np.clip((r-rp)/.008,0,1)[...,None]; iris=iris*pup+.008*(1-pup)
sh=np.clip((n/2-yy)/n/.22,0,1)[...,None]; a=a*(1-.35*sh); a=a*(1-k[...,None])+iris*k[...,None]; warm=np.clip((r-.27)/.05,0,1)[...,None]; a=a*(1-warm)+a*np.array((.62,.42,.38))*warm
Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save("tex/Graverobber_Eye.png")
