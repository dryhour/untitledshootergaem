"""Simulates the street fire or the ground smoke in 3D (a small gas solver) and keeps its last moment.
   nice -n 19 python3 burn.py fire|smoke out.npz cells_long steps
fire.npz: BURN=95,22,2,34,.6,6 fire 128 80;  fire_tall.npz: BURN=95,18,2,40,.7,10 fire 128 80;  smoke.npz: smoke 112 60
   fire_rise.npz (a Flame Wall coming up behind its ball, which is at the +x end): SIZE=42,9,17 SWEEP=2.5 BURN=100,18,2,58,.72,10 fire 176 62
   Studs: x along the fire, y across it, z up from the ground. Saves how much gas (dens) and how hot it burns (heat) per cell; fx.py makes a volume of it."""
import sys,time,os
import numpy as np
from scipy.ndimage import map_coordinates as mc,gaussian_filter as gf
from scipy import fft
kind,out,res,steps=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]); fire=kind=="fire"; LIFT,STIR,GROW,NUM,BIG,DRAFT=[float(v) for v in (os.environ.get("BURN") or ("95,22,2,34,.6,6" if fire else "12,16,2.2,9,1,.8")).split(",")]; rg=np.random.default_rng(4 if fire else 9)
D=np.array([float(v) for v in os.environ["SIZE"].split(",")] if "SIZE" in os.environ else (28,9,15) if fire else (16,12,10.),float); SWEEP=float(os.environ.get("SWEEP","0"))      # SWEEP: seconds the ball took from one end to the other
h=D.max()/res; n=tuple(int(v) for v in np.round(D/h)); f32=np.float32
X,Y,Z=np.meshgrid(*[(np.arange(k)+.5)*h for k in n],indexing="ij"); X-=D[0]/2; Y-=D[1]/2; X,Y,Z=[a.astype(f32) for a in(X,Y,Z)]; I=np.indices(n).astype(f32)
u=np.zeros((3,)+n,f32); dens=np.zeros(n,f32); heat=np.zeros(n,f32); dt=.05
# where it burns: clumps of different sizes, some strong, some weak, with gaps
src=[]
if fire:
    for i in range(int(NUM)): src.append((D[0]*(-.45+.9*(i+rg.uniform(.05,.95))/NUM),rg.uniform(-1.9,1.9)*(.6 if SWEEP else 1),rg.uniform(.7,1.7)*BIG,rg.uniform(.55,1.3),rg.uniform(0,6.3)))
else:
    for i in range(int(NUM)): src.append((-3.4+6.8*(i+rg.uniform(.1,.9))/NUM,rg.uniform(-1.7,1.7),rg.uniform(.5,1.1),rg.uniform(.7,1.2),rg.uniform(0,6.3)))
kx=[2*np.pi*np.fft.fftfreq(n[0],h),2*np.pi*np.fft.fftfreq(n[1],h),2*np.pi*np.fft.fftfreq(2*n[2],h)[:n[2]+1]]
K=[a.astype(f32) for a in np.meshgrid(*kx,indexing="ij",sparse=True)]; K2=K[0]**2+K[1]**2+K[2]**2; K2[0,0,0]=1
def project(u,grow):
    """hot gas grows by `grow`, elsewhere the flow neither gathers nor thins; the ground is a mirror, the other sides are open"""
    w=[np.concatenate((c,s*c[:,:,::-1]),2) for c,s in zip(u,(1,1,-1))]; W=[fft.rfftn(c,workers=2) for c in w]; G_=fft.rfftn(np.concatenate((grow,grow[:,:,::-1]),2),workers=2); q=(K[0]*W[0]+K[1]*W[1]+K[2]*W[2]+1j*G_)/K2
    return np.stack([fft.irfftn(W[i]-K[i]*q,s=w[0].shape,workers=2)[:,:,:n[2]] for i in range(3)]).astype(f32)
def adv(a,B,Bf):
    """carried along the flow, sharpened by the error of going there and back"""
    f=mc(a,B,order=1,mode="nearest"); g=mc(f,Bf,order=1,mode="nearest"); r=f+.5*(a-g); lo,hi=f*.72,f*1.28; return np.clip(r,np.minimum(lo,hi)-.02,np.maximum(lo,hi)+.02)
edge=np.minimum(1,np.minimum(np.minimum(D[0]/2-abs(X),D[1]/2-abs(Y)),D[2]-Z)/1.2).clip(0,1); t0=time.time()
for s in range(steps):
    t=s*dt; add=np.zeros(n,f32)
    for x,y,r,k,p in src:
        if SWEEP: k*=min(1,max(0,(t-SWEEP*(x/D[0]+.5))/.35))
        k*=.75+.35*np.sin(t*5.5+p)+.25*np.sin(t*12.7+p*2.3); add=np.maximum(add,k*np.exp(-(((X-x-.25*np.sin(t*4+p))/r)**2+((Y-y)/r)**2+(Z/(.9 if fire else .8))**2)*1.4))
    add*=.7+.6*gf(rg.standard_normal(n).astype(f32),1.6)*5
    if fire: heat=np.maximum(heat,add.clip(0,1.35)); dens=np.maximum(dens,add.clip(0,1)*.5)
    else: dens=np.maximum(dens,add.clip(0,1.2)); heat=np.maximum(heat,add.clip(0,1)*.42)
    u[2]+=dt*(LIFT*heat-(.0 if fire else .9)*dens)
    if not fire: u[0]+=dt*2.0*add*np.sign(X)*(.4+abs(X)*.25); u[1]+=dt*3.0*add*np.sin(X*2.1)
    # curls that the grid would smooth away
    g=[np.gradient(u[i],h) for i in range(3)]; w=np.stack((g[2][1]-g[1][2],g[0][2]-g[2][0],g[1][0]-g[0][1])); m=np.sqrt((w**2).sum(0)); N=np.stack(np.gradient(m,h)); N/=np.sqrt((N**2).sum(0))+1e-4; e=(.42 if fire else .34)*h*4
    u+=dt*e*np.stack((N[1]*w[2]-N[2]*w[1],N[2]*w[0]-N[0]*w[2],N[0]*w[1]-N[1]*w[0]))
    if s%4==0: nz=sum(np.stack([gf(rg.standard_normal(n).astype(f32),q_*.22/h) for _ in range(3)])*(2*np.pi**.5*q_*.22/h)**1.5*k_ for q_,k_ in((5,1.),(2.2,.7)))
    u+=dt*nz*STIR*np.minimum(1,heat*2+dens); u*=edge; u=project(u,add*GROW); np.clip(u,-17,17,out=u)
    q=u.copy(); q[2]+=DRAFT*np.minimum(1,Z/3); B=I-q*(dt/h); Bf=I+q*(dt/h);      # DRAFT: air pulled up through the flames
    u=np.stack([mc(c,B,order=1,mode="nearest") for c in u]); heat=adv(heat,B,Bf).clip(0,None); dens=adv(dens,B,Bf).clip(0,None)
    if fire: heat=(heat-dt*(.36+.46*heat)).clip(0,None); dens*=1-.35*dt
    else: heat*=1-.9*dt; dens*=1-.16*dt
    heat*=edge; dens*=edge
if not fire: dens*=np.minimum(1,np.minimum(D[0]/2-abs(X),D[1]/2-abs(Y))/2.5).clip(0,1)*np.minimum(1,(D[2]-Z)/3).clip(0,1)      # never the edge of the box
# twice as fine: the gas is torn along small swirls, drawn upward in the flames, and its edges are made crisp
n2=tuple(2*k for k in n); P=(np.indices(n2).astype(f32)-.5)/2; big=(1.6,.8) if fire else (1.1,.45)
for q_,amp in zip((5,2.2),big):
    for a in range(3): w=gf(rg.standard_normal(n2).astype(f32),(q_,q_,q_*(2.2 if fire else 1))); P[a]+=w*(amp*(1.6 if a==2 and fire else 1)/w.std())
heat,dens=[mc(a,P,order=1,mode="constant") for a in(heat,dens)]
if fire: w=gf(rg.standard_normal(n2).astype(f32),(1.6,1.6,6)); heat*=(1+.30*w/w.std()).clip(.2,1.8); heat=gf(heat,.6)
else: w=gf(rg.standard_normal(n2).astype(f32),3)+.5*gf(rg.standard_normal(n2).astype(f32),1.4)*.32; dens*=(1+.20*w/w.std()).clip(.05,2); dens=gf(dens,.6)
np.savez_compressed(out,heat=heat.astype(np.float16),dens=dens.astype(np.float16),size=D); print(kind,n,"steps",steps,round(time.time()-t0),"s; hottest",round(float(heat.max()),2),"tallest",round(float((np.nonzero(heat>.15)[2].max()+1)*h/2 if (heat>.15).any() else 0),1),"thickest",round(float(dens.max()),2),"up to",round(float((np.nonzero(dens>.15)[2].max()+1)*h/2),1))
