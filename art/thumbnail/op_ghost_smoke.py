"""The smoke Ghost's ghost form draws out of him, as a volume.   python3 op_ghost_smoke.py out.npz [cells across a metre]      (seconds; numpy, scipy)
Places are metres as the eye of op_ghost.py sees them: right, ahead, up. Each strand: the places it goes through, how thick it is (metres) at them, how strong, how far it is torn."""
import sys,numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
K=float(sys.argv[2]) if len(sys.argv)>2 else 60; LO=np.array((-1.75,1.75,.30)); HI=np.array((1.55,3.95,2.35)); f4=np.float32
STRANDS=[([(-.42,2.50,1.36),(-.22,2.66,1.50),(.06,2.76,1.56),(.34,2.78,1.50),(.60,2.78,1.42)],(.06,.12,.17,.20,.22),1.0,.5),      # out of his back into the sheet
 ([(-.52,2.52,1.56),(-.32,2.70,1.76),(.00,2.80,1.84),(.32,2.80,1.80),(.56,2.78,1.70)],(.04,.08,.11,.12,.11),.8,.7),
 ([(-.40,2.50,1.05),(-.16,2.66,1.06),(.14,2.74,1.08),(.44,2.76,1.02),(.70,2.74,.98)],(.05,.10,.15,.18,.20),.8,.7),
 ([(.75,2.90,.95),(.35,3.00,.74),(-.15,3.10,.70),(-.65,3.20,.80),(-1.20,3.30,.98),(-1.65,3.40,1.20)],(.20,.20,.17,.13,.09,.04),.4,.9),      # off its hem, back across the street
 ([(.60,2.95,1.60),(.25,3.15,1.92),(-.30,3.30,2.04),(-.90,3.40,1.96),(-1.60,3.50,1.80)],(.13,.15,.13,.10,.04),.5,.9)]
n=[int(v*K) for v in HI-LO]; ax=[(np.arange(m)+.5)/K+l for m,l in zip(n,LO)]; G=np.stack(np.meshgrid(*ax,indexing="ij"),-1).astype(f4); fl=G.reshape(-1,3); N0=(96,96,128); fr=np.sqrt(sum(a**2 for a in np.meshgrid(*[np.fft.fftfreq(m)*m for m in N0[:2]],np.fft.rfftfreq(N0[2])*N0[2],indexing="ij")))
s=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))
def field(seed,lo,hi,p): g=np.fft.irfftn(np.fft.rfftn(np.random.default_rng(seed).standard_normal(N0))*np.where((fr>lo)&(fr<hi),np.maximum(fr,1e-6)**-p,0),N0); return (g/g.std()).astype(f4)
A,B=field(3,1.5,18,1.9),field(4,1.5,12,2.0); read=lambda g,p,k:map_coordinates(g,[(p[:,i]*k[i]*N0[i])%N0[i] for i in range(3)],order=1,mode="grid-wrap").astype(f4)
heat=np.zeros(len(fl),f4); dens=np.zeros(len(fl),f4)
for j,(P,R,str_,torn) in enumerate(STRANDS):
    P=np.array(P); t=np.linspace(0,1,len(P)); u=np.linspace(0,1,240); from_=lambda c:np.interp(u,t,c); C=np.stack([from_(P[:,i]) for i in range(3)],1)
    for _ in range(60): C[1:-1]=C[1:-1]*.5+(C[:-2]+C[2:])*.25      # a soft line through them
    r=from_(np.array(R)); T=np.gradient(C,axis=0); L=np.concatenate(([0],np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1)))); T/=np.linalg.norm(T,axis=1,keepdims=True); a=np.cross(T,(0,0,1)); a/=np.linalg.norm(a,axis=1,keepdims=True); b=np.cross(a,T)
    w=np.stack([read(B,fl+j*.37,(.55,.55,.55)),read(B,fl+j*.37+.31,(.55,.55,.55)),read(B,fl+j*.37+.67,(.55,.55,.55))],1); q=fl+w*.035*(.6+torn)      # it waves about
    d,i=cKDTree(C).query(q,distance_upper_bound=.62); ok=np.isfinite(d); i=np.minimum(i,len(C)-1); v=q-C[i]; x=(v*a[i]).sum(1); y=(v*b[i]).sum(1); rr=r[i]*1.5; k=d/rr; tw=L[i]*2.2+j; c_,s_=np.cos(tw),np.sin(tw)
    Q=np.stack([x*c_-y*s_,x*s_+y*c_,L[i]*.16],1); st=read(A,Q+j*.21,(1.3,1.3,1.0)); fine=read(A,Q+j*.47,(3.1,3.1,1.7)); f=st+.22*fine; sheet=np.exp(-(f/.34)**2)      # thin veils, drawn out along it
    env=np.exp(-(k/.62)**2)*s(1.25,.75,k)*s(0,.06,u[i])*s(1,.58,u[i]); body=env*(sheet*s(-.6,1.0,env*2.2-torn*.5+.35*read(B,Q+.5,(.8,.8,.7)))+.10)
    body=np.where(ok,body,0)*str_; heat+=body*(.55+.45*s(.9,.1,k)); dens+=body
sh=G.shape[:3]; heat,dens=heat.reshape(sh),dens.reshape(sh)
for i,m in enumerate(n): t=np.arange(m)/m; e=s(0,.06,t)*s(1,.94,t); q=[1,1,1]; q[i]=m; heat*=e.reshape(q); dens*=e.reshape(q)
np.savez(sys.argv[1],heat=np.clip(heat,0,2).astype(np.float16),dens=np.clip(dens,0,2).astype(np.float16),size=HI-LO,middle=np.array(((LO[0]+HI[0])/2,(LO[1]+HI[1])/2,LO[2]))); print("smoke",sh,round(float(heat.max()),2),round(float(heat.mean()),4))
