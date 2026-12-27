"""Tears blast.py's smooth fireballs into flame: thin tongues thrown outwards, white hot inside, dark gaps of soot between them.
   nice -n 19 python3 tear.py in.npz out.npz fineness seed [tongues] [gaps]      (under a minute; also draws out.png, a quick look from the front)
Every cell looks up a noise that is drawn out along the way the gas flew, bent by a slower noise, and loses heat by it: a little inside, nearly all of it at the rim."""
import sys,time,os
import numpy as np
from scipy.ndimage import map_coordinates as mc,gaussian_filter as gf
src,out,F,seed=sys.argv[1],sys.argv[2],float(sys.argv[3]),int(sys.argv[4]); TONG=float(sys.argv[5]) if len(sys.argv)>5 else 1; GAP=float(sys.argv[6]) if len(sys.argv)>6 else 1; STR,LONG,HOT,COLD=[float(v) for v in os.environ.get("TEAR",".15,.55,1.2,20").split(",")]; rg=np.random.default_rng(seed); t0=time.time(); f32=np.float32
d=np.load(src); heat,dens,D=d["heat"].astype(f32),d["dens"].astype(f32),d["size"]; h=D[0]/heat.shape[0]; n=tuple(int(k*F) for k in heat.shape); hh=h/F
M=112
def octs(s0,k,p):      # a noise block that repeats, swirls of s0 cells and k halvings
    r=0
    for i in range(k): g=gf(rg.standard_normal((M,)*3).astype(f32),s0/2**i,mode="wrap"); r=r+g/g.std()*p**i
    return (r/r.std()).astype(f32)
W=[octs(9,3,.55) for _ in range(3)]; g1,g2=octs(5,1,1),octs(3.2,2,.5); ridge=lambda g:1-np.minimum(1,abs(g)*.95); A=ridge(g1); B=ridge(g2); C=octs(7,3,.6)
look=lambda T,q,k:mc(T,[(c*k)%M for c in q],order=1,mode="grid-wrap").astype(f32)
H=np.empty(n,np.float16); S=np.empty(n,np.float16)
for x0 in range(0,n[0],48):      # in slabs, to stay small in memory
    I=np.meshgrid(np.arange(x0,min(n[0],x0+48),dtype=f32),*[np.arange(k,dtype=f32) for k in n[1:]],indexing="ij"); p=[(I[0]+.5)*hh-D[0]/2,(I[1]+.5)*hh-D[1]/2,(I[2]+.5)*hh]
    w=[look(T,p,4.2) for T in W]; w2=[look(T,p,13) for T in W[::-1]]; q=[p[i]+w[i]*.62+w2[i]*.16 for i in range(3)]      # bent
    v=[q[0],q[1],q[2]+4.5]; r=np.sqrt(v[0]**2+v[1]**2+v[2]**2)+1e-3; k=9/np.sqrt(r*r+64)+STR; tq=[c*k for c in v]      # drawn out along the way out
    t=.62*look(A,tq,3.3*TONG)+.38*look(B,[c*1.6 for c in tq],3.3*TONG); s=look(C,q,5.5); pull=1-LONG*np.clip(t-.35,0,1)*(1+.5*s).clip(.3,2)      # and the strong tongues reach further out
    v=[c*pull for c in v]; v[2]-=4.5; base=[(v[i]+D[i]/2*(i<2))/h-.5 for i in range(3)]; a=mc(heat,base,order=1,mode="constant"); b=mc(dens,base,order=1,mode="constant")
    rim=1-np.clip((a-.25)/1.0,0,1); cut=(1-t)*(.42+1.05*rim)*GAP+.10*s
    e=np.clip(a*HOT-cut,0,None); e=e/(e+.45)*(1.45-.80*np.clip(r/COLD,0,1.2)+.26*s)*(.62+.5*t)      # hottest inside, orange at the tips, dark red in the folds
    H[x0:x0+48]=np.clip(e,0,2); S[x0:x0+48]=np.clip(b*(.55+.75*(1-t))+.12*s*(b>.05),0,2)
# scraps that flew far off to the side look like burning rags: out
from scipy.ndimage import label,find_objects,binary_dilation
m=H[::3,::3,::3]>.04; lab,k=label(m); c3=3*hh; bad=[i+1 for i,o in enumerate(find_objects(lab)) if np.hypot(*[(o[a].start+o[a].stop)/2*c3-D[a]/2 for a in(0,1)])>9.5 and (o[0].stop-o[0].start)*c3<16]
bad=np.isin(lab,bad); bad=binary_dilation(bad)&~(m&~bad)
for a in range(3): bad=np.repeat(bad,3,a)
H[bad[:n[0],:n[1],:n[2]]]=0; H,S=[gf(a_.astype(f32),.7).astype(np.float16) for a_ in(H,S)]      # sheets thinner than a cell would show the cells
gx,gy=[(np.arange(n[i])+.5)*hh-D[i]/2 for i in(0,1)]; rr=np.hypot(gx[:,None],gy[None]); S*=np.clip((11.5-rr)/3,0,1).astype(np.float16)[...,None]; H*=np.clip((16-rr)/3,0,1).astype(np.float16)[...,None]      # and no black rags of soot out there either
np.savez(out,heat=H,dens=S,size=D); print(out,n,"took",round(time.time()-t0),"s; heat",[round(float(v),2) for v in np.percentile(H[H>.05].astype(f32),(50,90,99,100))])
from PIL import Image
c=np.zeros(H[:,0].shape+(3,)); T=np.ones(H[:,0].shape); ramp=np.array([(0,0,0),(.22,.015,0),(.9,.16,0),(1.6,.55,.02),(2.4,1.4,.22),(3,2.6,1.4)])
for j in range(0,n[1],2):
    q_=H[:,j].astype(f32); z=S[:,j].astype(f32); a=np.clip(q_/1.25,0,.999)*5; i=a.astype(int); q=(a-i)[...,None]; e=ramp[i]*(1-q)+ramp[i+1]*q; k=1-np.exp(-(z*.5+q_*1.5)*hh*2); c+=(T*k)[...,None]*(e+.03); T*=1-k
c=c+T[...,None]*np.array((.05,.06,.13)); c=1-np.exp(-.9*c); Image.fromarray((np.rot90(c.clip(0,1)**.5)*255).astype(np.uint8)).resize((640,int(640*n[2]/n[0])),3).save(out[:-4]+".png")
