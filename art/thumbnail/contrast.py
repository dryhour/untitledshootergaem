"""Contrast for the square icon: deep blacks and bright metal on the gun and arm, a deeper blue sky behind them with its clouds whole.   blender -b --factory-startup --python contrast.py -- raw.exr graded.png out.png [strength]
What is gun and what is sky comes from the render's distance pass."""
import sys,numpy as np,OpenImageIO as oiio
a_=sys.argv[sys.argv.index("--")+1:]; k=float(a_[3]) if len(a_)>3 else 1.2
i=oiio.ImageInput.open(a_[0]); n=i.spec().channelnames; r=i.read_image("float"); i.close(); mist=r[...,next(j for j,c in enumerate(n) if "Mist" in c)]
i=oiio.ImageInput.open(a_[1]); a=i.read_image("float")[...,:3]; i.close(); W=np.array((.2126,.7152,.0722)); lum=lambda v:(v@W)[...,None]
near=np.clip((.5-mist)/.4,0,1)
def soft(m,s):
    q=int(s*3)+1; g=np.exp(-(np.arange(-q,q+1)/s)**2/2); g/=g.sum()
    for ax in(0,1): m=np.apply_along_axis(lambda v:np.convolve(np.pad(v,q,mode="edge"),g,"valid"),ax,m)
    return m
u=a.shape[1]/1024
p=np.pad(near,1,mode="edge"); near=np.minimum.reduce([p[1+y:p.shape[0]-1+y,1+x:p.shape[1]-1+x] for x in(-1,0,1) for y in(-1,0,1)])      # the outermost pixels are half sky: they go with the sky, or they show as a pale line
halo=soft(near[::8,::8],float(a_[4]) if len(a_)>4 else 13)      # bright sky close round the gun, so that its outline cuts out
halo=np.kron(halo,np.ones((8,8)))[:a.shape[0],:a.shape[1]]; halo=soft(halo,6*u); halo=(halo/halo.max())[...,None]; near=soft(near,.6*u)[...,None]; print("gun covers",round(float(near.mean()),3))
def curve(v,black,white,c,piv): v=np.clip((v-black)/(white-black),0,1); return np.where(v<piv,piv*(v/piv)**c,1-(1-piv)*((1-v)/(1-piv))**c)
def look(v,black,white,c,piv,sat):
    x=np.clip((v-black)/(white-black),0,1); L=lum(x); N=curve(L,0,1,c,piv); o=.5*curve(x,0,1,c,piv)+.5*x*N/np.maximum(L,1e-3); g=lum(o); return np.clip(g+(o-g)*sat,0,1)
gun=look(a,.045,.90,1+.55*k,.36,1.10)
blue=np.clip((a[...,2:]-a[...,:1])/.35,0,1); deep=blue*k*(1-halo)**1.2; sky=a*(1-deep*np.array((.85,.40,.10))); sky=sky+(1-sky)*blue*halo*np.array((.10,.22,.30))*k      # only what is blue goes deeper: the clouds stay
sky=np.clip(sky+(1-blue)*(curve(sky,.30,.90,1.15,.5)-sky)*.75,0,1)
out=gun*near+sky*(1-near)
h=np.random.default_rng(1).uniform(-.5,.5,out.shape)/255; o=oiio.ImageOutput.create(a_[2]); o.open(a_[2],oiio.ImageSpec(a.shape[1],a.shape[0],3,"uint8")); o.write_image(np.ascontiguousarray(np.clip(out+h,0,1).astype(np.float32))); o.close()
