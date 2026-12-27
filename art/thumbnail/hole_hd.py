"""Makes the portal's picture sharp: takes tex/BlackHole*.png (small screenshots of the game's, enlarged) for shape and light, takes out their blocks,
and draws fine streams of gas round the ring that a screenshot is too small to hold.   python3 hole_hd.py   ->  tex/BlackHole_HD.png, tex/BlackHole_Cover_HD.png"""
import os,numpy as np
from PIL import Image
from scipy import ndimage as nd
H=os.path.dirname(os.path.abspath(__file__))+"/tex/"; N=3072; rg=np.random.default_rng(5)
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.clip(a,0,None)**(1/2.4)-.055)
C=lin(np.asarray(Image.open(H+"BlackHole.png"),np.float32)/255); A=np.asarray(Image.open(H+"BlackHole_Cover.png"),np.float32)/255; n0=C.shape[0]
C=np.dstack([nd.gaussian_filter(C[...,i],3.2) for i in range(3)]); A=nd.gaussian_filter(A,5)
g=((np.arange(N)+.5)/N-.5)*11.4; X,Y=np.meshgrid(g,g); r=np.hypot(X,Y); th=np.arctan2(Y,X)      # studs; the ring's middle line is at about 2.7
def streams(seed,p,long,top):
    """noise round the ring: `long` times as long as it is wide; -1..1"""
    a,b=2048,1024; z=np.random.default_rng(seed).standard_normal((a,b)); f0=np.fft.fftfreq(a)*a; f1=np.fft.fftfreq(b)*b; k=np.hypot(f0[:,None]*long,f1[None]); k[0,0]=1; z=np.fft.ifft2(np.fft.fft2(z)*np.where(k<3,0,k**-p)*np.exp(-(k/top)**2)).real; z/=2*z.std(); return z
def on(z,lean): a,b=z.shape; return nd.map_coordinates(z,[((th+lean*r)/(2*np.pi)%1)*a,(r/8.1)%1*b],order=1,mode="wrap").astype(np.float32)
f1,f2,f3=on(streams(1,1.25,7,330),.30),on(streams(2,1.0,9,420),-.22),on(streams(3,1.6,3,60),.12); fine=np.clip(.5+.42*f1+.30*f2,0,1.5)
# the ring's edges are pulled about by the gas, so they break into wisps instead of a blur
edge=np.clip((r-1.9)/.5,0,1); w=(.060*f1+.045*f3)*edge+.02*f2; q=1+w/np.maximum(r,.2); at=[(Y*q/11.4+.5)*n0-.5,(X*q/11.4+.5)*n0-.5]
S=np.dstack([nd.map_coordinates(C[...,i],at,order=3,mode="nearest") for i in range(3)]).clip(0,None); L=S.max(2); a=nd.map_coordinates(A,at,order=1,mode="nearest").clip(0,1)
mid=np.clip(L/.10,0,1)*np.clip((1.02-L)/.35,0,1)      # half-lit gas: all streams; the white of the ring: only a little
k=1+mid*(1.9*np.clip(fine,0,1.3)**1.7-.72)-np.clip((L-.7)/.3,0,1)*.42*np.clip(1-fine,0,1)**.8
out=S*k[...,None]; wis=np.clip((r-2.7)/.5,0,1)*np.exp(-np.clip(r-3.0,0,None)/.75)*np.clip(f1*.8+f2*.6-.35,0,1)**1.5*.16; out+=wis[...,None]*np.array((.50,.72,1.0))      # loose threads outside it
fade=np.clip((5.6-r)/1.6,0,1); fade=fade*fade*(3-2*fade); out*=fade[...,None]; a=np.maximum(a*(1-np.clip(.30*(f3*.6+f1*.4),-.05,.35)*np.clip((r-3)/.5,0,1))*fade,np.clip(out.max(2),0,1)*.6)
d=(rg.random((N,N,1))-.5)/255; Image.fromarray(((np.clip(srgb(out)+d,0,1))*255+.5).astype("uint8")).save(H+"BlackHole_HD.png"); Image.fromarray((np.clip(a+d[...,0],0,1)*255+.5).astype("uint8")).save(H+"BlackHole_Cover_HD.png")
