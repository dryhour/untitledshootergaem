"""The game's portal since 2026-12-27 (Assets.Effects.Portal in the match game: a black hole) as one see-through picture, from Studio screenshots of it over plain black and plain white, held still:
python3 hole.py folder   (bL wL: whole, camera 9.8 studs off; bR wR, bF wF: its right and left half from 5.6)  ->  tex/BlackHole.png (its own light, on black) and tex/BlackHole_Cover.png (how much it hides)"""
import sys,os,numpy as np
from PIL import Image
D=sys.argv[1]+"/"; H=os.path.dirname(os.path.abspath(__file__))+"/tex/"; N,P=1824,160.
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.clip(a,0,None)**(1/2.4)-.055)
def load(k): return lin(np.asarray(Image.open(D+k+".jpg").convert("RGB"),float)/255)
def matte(k):
    b,w=load("b"+k),load("w"+k); W=np.percentile(load("wL")[90:900,1000:].reshape(-1,3),97,0); Z=np.array([.0012,.0012,.0020]); a=1-np.clip((w-b)/W,0,1).mean(2); return np.dstack([np.clip(b-Z,0,None)/(W/W.max()),a])
def put(im,cx,cy,k,box):
    g=(np.arange(N)-N/2+.5)/P; X=cx+g*k; Y=cy+g*k; x0,y0,x1,y1=box; xi=np.clip(X,0,im.shape[1]-2); yi=np.clip(Y,0,im.shape[0]-2); a,b=xi.astype(int),yi.astype(int); u,v=(xi-a)[None,:,None],(yi-b)[:,None,None]
    o=(im[b][:,a]*(1-u)+im[b][:,a+1]*u)*(1-v)+(im[b+1][:,a]*(1-u)+im[b+1][:,a+1]*u)*v; e=lambda q,lo,hi,s:np.clip((q-lo)/s,0,1)*np.clip((hi-q)/s,0,1); return o,e(X,x0,x1,40.)[None,:]*e(Y,y0,y1,40.)[:,None]
K=462/np.tan(np.radians(35)); k0,k1=K/9.8,K/5.6
def ring(im,cx,cy,x0): # middle and radius of the bright ring, in pixels
    y,x=np.nonzero((im[...,:3].min(2)>.9)&(np.arange(im.shape[1])[None]>x0)&(np.arange(im.shape[0])[:,None]>90)); r=np.hypot(x-cx,y-cy); return np.median(r)
L=matte("L"); R=matte("R"); F=matte("F"); o,_=put(L,821+6.5*k0,462+.44*k0,k0,(884,75,1642,924)); r0=ring(L,821+6.5*k0,462+.44*k0,890)/k0
for im,cx in((R,821+1.1*k1),(F,821+6.65*k1)):
    q=ring(im,cx,462+.33*k1,890)/r0; print("scale",q/k1); a,w=put(im,cx,462+.33*k1,q,(888,78,1642,924)); w=w[...,None]; o=o*(1-w)+a*w
g=(np.arange(N)-N/2+.5)/P; r=np.hypot(g[None],g[:,None]); f=np.clip((5.6-r)/1.1,0,1); f=f*f*(3-2*f); C=o[...,:3]*f[...,None]; A=o[...,3]*f; hole=np.clip((2.6-r)/.35,0,1); lum=C.max(2); A=np.maximum(A,hole); C*=np.where(lum<.02,1-hole,1)[...,None]
A=np.clip((A-.03)/.97,0,1); A=np.maximum(A,np.clip(C.max(2),0,1)*.6)
Image.fromarray((np.clip(srgb(C),0,1)*255+.5).astype("uint8")).save(H+"BlackHole.png"); Image.fromarray((A*255+.5).astype("uint8")).save(H+"BlackHole_Cover.png"); print("ring radius studs",r0)
