"""Simulates one of the game's explosions in 3D (the gas solver of burn.py, with a burst instead of a fire) and keeps one moment of it.
   nice -n 19 python3 blast.py out.npz cells_across steps [seed]      the two in use, with their BLAST numbers, are in op_ace.sh      (about 40 seconds each)
Measures from Assets.Effects.BombExplosionVFX (studs): fire 19 across, smoke thrown 15 out to the sides and 24 up (speed / drag), sparks 30. ExplosionVFX, the other three bombs, is the same at half the size.
Studs: x, y across, z up from the ground. Saves how much gas (dens) and how hot it burns (heat) per cell."""
import sys,time,os
import numpy as np
from scipy.ndimage import map_coordinates as mc,gaussian_filter as gf
from scipy import fft
out,res,steps=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); rg=np.random.default_rng(int(sys.argv[4]) if len(sys.argv)>4 else 3); f32=np.float32
D=np.array((44,44,34.)); h=D.max()/res; n=tuple(int(v) for v in np.round(D/h)); dt=.022; t0=time.time(); BALL,PUSH,GROW,RISE,STIR,COOL=[float(v) for v in os.environ.get('BLAST','3,60,30,30,30,.8').split(',')]
X,Y,Z=np.meshgrid(*[(np.arange(k)+.5)*h for k in n],indexing="ij"); X-=D[0]/2; Y-=D[1]/2; X,Y,Z=[a.astype(f32) for a in(X,Y,Z)]; I=np.indices(n).astype(f32)
kx=[2*np.pi*np.fft.fftfreq(n[0],h),2*np.pi*np.fft.fftfreq(n[1],h),2*np.pi*np.fft.fftfreq(2*n[2],h)[:n[2]+1]]
K=[a.astype(f32) for a in np.meshgrid(*kx,indexing="ij",sparse=True)]; K2=K[0]**2+K[1]**2+K[2]**2; K2[0,0,0]=1
def project(u,grow):
    """burning gas grows by `grow`; the ground is a mirror, the other sides are open"""
    w=[np.concatenate((c,s*c[:,:,::-1]),2) for c,s in zip(u,(1,1,-1))]; W=[fft.rfftn(c,workers=2) for c in w]; G_=fft.rfftn(np.concatenate((grow,grow[:,:,::-1]),2),workers=2); q=(K[0]*W[0]+K[1]*W[1]+K[2]*W[2]+1j*G_)/K2
    return np.stack([fft.irfftn(W[i]-K[i]*q,s=w[0].shape,workers=2)[:,:,:n[2]] for i in range(3)]).astype(f32)
def adv(a,B,Bf):
    f=mc(a,B,order=1,mode="nearest"); g=mc(f,Bf,order=1,mode="nearest"); r=f+.5*(a-g); lo,hi=f*.72,f*1.28; return np.clip(r,np.minimum(lo,hi)-.02,np.maximum(lo,hi)+.02)
# the charge: a hot ball, and tongues thrown out of it, most of them up and to the sides
R=np.sqrt(X*X+Y*Y+(Z-.6)**2)+1e-3; N0=np.stack((X,Y,Z-.6))/R; u=np.zeros((3,)+n,f32); heat=np.zeros(n,f32); dens=np.zeros(n,f32); V0=np.zeros(n,f32)
for i in range(46):
    a=rg.uniform(0,2*np.pi); e=np.arcsin(rg.uniform(.02,1)) if i>9 else np.radians(rg.uniform(62,90)); d=np.array((np.cos(a)*np.cos(e),np.sin(a)*np.cos(e),np.sin(e))); wd=rg.uniform(.13,.30); s=rg.uniform(.45,1.0)*(1.22 if i<=9 else 1); c=(N0*d[:,None,None,None]).sum(0); V0=np.maximum(V0,s*np.exp(-(1-c)/(wd*wd)*1.1))
ball=np.exp(-(R/(BALL*(.72+.75*V0)))**4); lump=gf(rg.standard_normal(n).astype(f32),.55/h); lump/=lump.std(); heat=(1.5*ball*(1+.22*lump)).clip(0,2); dens=ball.copy(); u=(N0*PUSH*(V0+.25)*ball).astype(f32)
edge=np.minimum(1,np.minimum(np.minimum(D[0]/2-abs(X),D[1]/2-abs(Y)),D[2]-Z)/1.5).clip(0,1)
for s in range(steps):
    grow=(GROW*np.exp(-s*dt/.06)*ball if s*dt<.25 else 0*ball)+heat*1.1; ball=np.minimum(1,dens)
    u[2]+=dt*RISE*heat; g=[np.gradient(u[i],h) for i in range(3)]; w=np.stack((g[2][1]-g[1][2],g[0][2]-g[2][0],g[1][0]-g[0][1])); m=np.sqrt((w**2).sum(0)); N=np.stack(np.gradient(m,h)); N/=np.sqrt((N**2).sum(0))+1e-4; u+=dt*.62*h*4*np.stack((N[1]*w[2]-N[2]*w[1],N[2]*w[0]-N[0]*w[2],N[0]*w[1]-N[1]*w[0]))
    if s%3==0: nz=sum(np.stack([gf(rg.standard_normal(n).astype(f32),q_*.22/h) for _ in range(3)])*(2*np.pi**.5*q_*.22/h)**1.5*k_ for q_,k_ in((6,1.),(2.6,.9)))
    u+=dt*nz*STIR*np.minimum(1,heat+dens); u*=(1-dt*2.4)*edge; u=project(u,grow.astype(f32)); np.clip(u,-90,90,out=u)
    # two half steps, so that fast gas does not jump over cells
    for _ in range(2):
        B=I-u*(dt/2/h); Bf=I+u*(dt/2/h); heat=adv(heat,B,Bf).clip(0,None); dens=adv(dens,B,Bf).clip(0,None)
    u=np.stack([mc(c,I-u*(dt/h),order=1,mode="nearest") for c in u]); heat=(heat-dt*(.15+COOL*heat)).clip(0,None); heat*=edge; dens*=edge
# twice as fine: torn along small swirls, edges crisp
n2=tuple(2*k for k in n); P=(np.indices(n2).astype(f32)-.5)/2
for q_,amp in((6,1.7),(2.6,.95)):
    for a in range(3): w=gf(rg.standard_normal(n2).astype(f32),q_); P[a]+=w*(amp/w.std())
heat,dens=[mc(a,P,order=1,mode="constant") for a in(heat,dens)]; w=gf(rg.standard_normal(n2).astype(f32),2.4); w/=w.std(); heat*=(1+.24*w).clip(.2,1.8); dens*=(1+.18*w).clip(.2,1.8); heat,dens=gf(heat,.6),gf(dens,.6)
np.savez_compressed(out,heat=heat.astype(np.float16),dens=dens.astype(np.float16),size=D); ext=lambda a,ax:round(float(np.ptp(np.nonzero((a>.15).any(tuple(i for i in range(3) if i!=ax)))[0])*h/2),1)
print(out,n,"seconds",round(steps*dt,2),"took",round(time.time()-t0),"s; hottest",round(float(heat.max()),2),"thickest",round(float(dens.max()),2),"fire x,z",ext(heat,0),ext(heat,2),"smoke x,z",ext(dens,0),ext(dens,2))
from PIL import Image      # a quick look at it from the front
c=np.zeros(heat[:,0].shape+(3,)); T=np.ones(heat[:,0].shape); ramp=np.array([(0,0,0),(.25,.02,0),(.85,.18,.01),(1.3,.62,.05),(1.6,1.3,.35),(1.7,1.6,.9)]); hh=h/2
for j in range(n2[1]):
    a=np.clip(heat[:,j]/1.3,0,.999)*5; i=a.astype(int); q=(a-i)[...,None]; e=ramp[i]*(1-q)+ramp[i+1]*q; k=1-np.exp(-(dens[:,j]*1.6+heat[:,j]*1.2)*hh); top=np.clip(.10+.5*(dens[:,j]-np.roll(dens[:,j],-3,1)),.03,.5)[...,None]; c+=(T*k)[...,None]*(e+top*np.exp(-heat[:,j]*3)[...,None]); T*=1-k
Image.fromarray((np.rot90(np.clip(c+T[...,None]*np.array((.20,.24,.34)),0,1)**.6)*255).astype(np.uint8)).resize((480,int(480*n2[2]/n2[0]))).save(out[:-4]+".png")
