"""A smoke grenade's cloud as a volume: the air is worked out as it rises, rolls over and tears (a small smoke simulation), then finer swirls draw it into threads. The light is already worked out in it, as in the game's own smoke (Shared/SmokeMarch), so that it renders without grain.
   python3 cloud.py out.npz      (about a minute; numpy and scipy, nothing else)
Metres: x across, y away from us, z up. "dens" how thick it is, "heat" how much of the lamp SUND gets there, "sky" how much light from all round.
JETS: where it wells up, each x,y,z,radius,speed up,speed across; SECS how long it has been rolling; WIND across; ROLLED: keeps the slow part (the rolling) in this file, and takes it from there the next time"""
import sys,os,time,numpy as np
from scipy.ndimage import map_coordinates as mc,gaussian_filter as gf,zoom
from scipy.fft import dctn,idctn
E=os.environ.get; num=lambda k,d:[float(v) for v in E(k,d).split(",")]; t0=time.time(); f32=np.float32
SIZE=np.array(num("SIZE","12.5,5.6,6.0")); rg=np.random.default_rng(int(E("SEED","7"))); SUN=np.array(num("SUND","-.72,.42,.55")); SUN/=np.linalg.norm(SUN)
def grid(h): return tuple(int(v) for v in np.round(SIZE/h))
def noise(n,h):
    f=np.sqrt(sum(a.astype(f32)**2 for a in np.meshgrid(np.fft.fftfreq(n[0],h),np.fft.fftfreq(n[1],h),np.fft.rfftfreq(n[2],h),indexing="ij",sparse=True)))
    def band(lo,hi,p): g=np.fft.irfftn(np.fft.rfftn(rg.standard_normal(n).astype(f32))*np.where((f>lo)&(f<hi),np.maximum(f,1e-6)**-p,0),n,axes=(0,1,2)).astype(f32); return g/g.std()
    return band
def curl(A,h): G=[np.gradient(a,h) for a in A]; return np.stack([G[2][1]-G[1][2],G[0][2]-G[2][0],G[1][0]-G[0][1]]).astype(f32)
def axes(n,h): x,y,z=np.meshgrid(*[((np.arange(k)+.5)*h).astype(f32) for k in n],indexing="ij",sparse=True); return x-SIZE[0]/2,y-SIZE[1]/2,z
# ---------------- the air, coarse; the smoke in it, twice as fine
hv=float(E("AIR",".10")); nv=grid(hv); hd=hv/2; nd=tuple(2*k for k in nv); X,Y,Z=axes(nv,hv); x_,y_,z_=axes(nd,hd); band=noise(nv,hv); bd=noise(nd,hd)
lam=sum((2-2*np.cos(np.pi*np.arange(k)/k)).reshape([-1 if i==j else 1 for j in range(3)]) for i,k in enumerate(nv))/hv**2; lam[0,0,0]=1
def settle(u):
    u[2][:,:,0]=np.maximum(u[2][:,:,0],0)*0; dv=sum(np.gradient(u[i],hv,axis=i) for i in range(3)); q=dctn(dv,type=2,workers=1)/-lam; q[0,0,0]=0; q=idctn(q,type=2,workers=1); return u-np.stack(np.gradient(q,hv)).astype(f32)
JETS=[[float(v) for v in q.split(",")] for q in E("JETS","-4.4,.5,.2,.95,2.6,-.3;-2.7,.9,.2,1.0,3.2,-.2;-.9,.6,.2,.95,2.7,.1;1.0,.9,.2,.9,2.2,.2;2.8,.5,.2,.85,1.5,.3;4.4,.7,.2,.8,1.1,.3;-3.4,-.9,.15,.7,1.0,-.4;-1.2,-1.0,.15,.7,.9,-.2;.9,-1.0,.15,.65,.8,.3;3.0,-.9,.15,.65,.7,.5").split(";")]
u=curl([band(.12,1.2,2.2) for _ in range(3)],hv); u*=float(E("STIR",".55"))/np.sqrt((u**2).sum(0).mean()); wob=[bd(.5,5,1.7) for _ in range(3)]; dens=np.zeros(nd,f32); Iv=np.indices(nv).astype(f32); Id=np.indices(nd).astype(f32); dt=float(E("DT",".055")); N=int(float(E("SECS","4.4"))/dt); WIND=float(E("WIND","-.35"))
KEEP=E("ROLLED"); have=KEEP and os.path.exists(KEEP)
if have: dens=np.load(KEEP).astype(f32); N=0
for s in range(N):
    t=s*dt
    for j,(x,y,z,r,up,ac) in enumerate(JETS):
        k=(.55+.45*np.sin(t*(2.1+.37*j)+j*1.7))*max(0,1-t/float(E("STOP","4.6")))**.4; g=np.exp(-(((X-x)**2+(Y-y)**2+(Z-z)**2)/r**2)); u[2]+=g*up*k*dt*5; u[0]+=g*ac*k*dt*5
        m=np.clip(1.25-np.sqrt((x_-x)**2+(y_-y)**2+((z_-z)*1.4)**2)/(r*.8)+.35*wob[(j+s//9)%3],0,1); dens=np.maximum(dens,m*(.35+.65*k))
    u[2]+=dt*float(E("LIFT","1.5"))*zoom(gf(dens,.8)[::2,::2,::2],1); w=curl(u,hv); m=np.sqrt((w**2).sum(0)); e=np.stack(np.gradient(m,hv)); e/=np.sqrt((e**2).sum(0))+1e-4; u+=dt*float(E("CURL",".32"))*hv*5*np.cross(e,w,axis=0).astype(f32)
    u[0]+=(WIND-u[0].mean())*dt*.5; u=settle(u); b=Iv-u*dt/hv; u=np.stack([mc(a,b,order=1,mode="nearest") for a in u])*.997
    U=np.stack([zoom(a,2,order=1,grid_mode=True,mode="nearest") for a in u]); b=Id-U*dt/hd; b[2]=np.maximum(b[2],0); f1=mc(dens,b,order=1,mode="constant"); b2=Id+U*dt/hd; b2[2]=np.maximum(b2[2],0); back=mc(f1,b2,order=1,mode="constant"); lo=np.minimum(dens.min(),0); dens=np.clip(f1+.5*(dens-back)*(np.abs(dens-back)<.35),0,1).astype(f32)*.9985
if KEEP and not have: np.save(KEEP,dens.astype(np.float16))
print("rolled",N,"steps",round(time.time()-t0),"s",flush=True)
# ---------------- finer: drawn along swirls of every size, the small ones weaker, so that its edges go to threads
rg=np.random.default_rng(int(E("SEED","7"))+100); h=float(E("CELL",".036")); n=grid(h); band=noise(n,h); dens=np.clip(zoom(dens,[a/b for a,b in zip(n,nd)],order=1,grid_mode=True,mode="nearest"),0,1).astype(f32); P0=np.indices(n).astype(f32); P=P0.copy()
for lo,hi,amp in zip((.45,1.3,3.5),(1.5,4,10),num("AMPS",".15,.045,.010")):
    c=curl([band(lo,hi,1.9) for _ in range(3)],h); amp*=float(E("SWIRL","1"))/np.sqrt((c**2).sum(0)).mean()/h
    for _ in range(4): P=P+np.stack([mc(a,P,order=1,mode="nearest") for a in c])*(amp/4)
P[2]=np.abs(P[2]); dens=mc(dens,P,order=1,mode="constant").astype(f32); a=mc(band(1.2,9,1.7),P,order=1,mode="nearest")      # thick and thin run along the threads too
lo_,hi_=num("CUT",".05,.85"); d=np.clip((dens*(1+float(E("STREAK",".28"))*a)-lo_)/(hi_-lo_),0,1.3); dens=d**float(E("CONTR","1.35")); X,Y,Z=axes(n,h); edge=np.minimum(np.minimum((SIZE[0]/2-np.abs(X))/.6,(SIZE[1]/2-np.abs(Y))/.4),(SIZE[2]-Z)/.4).clip(0,1); dens=(dens*edge).astype(f32); print("drawn out",round(time.time()-t0),"s",flush=True)
# ---------------- light: how much of the lamp and of the sky comes through to each place, looked up on a grid half as fine; light that bounces about inside reaches deeper
q=gf(dens,.6)[::2,::2,::2]; I=np.indices(q.shape).astype(f32); s2=2*h; TH=float(E("THICK","9"))
def through(way,far,step=1.4):
    tau=np.zeros(q.shape,f32); st=step; k=.6
    while k*s2<far: tau+=mc(q,[I[a]+way[a]*k for a in range(3)],order=1,mode="constant")*st*s2*TH; k+=st; st*=1.10
    return tau
def lit(tau): return .80*np.exp(-tau)+.16*np.exp(-tau*.30)+.04*np.exp(-tau*.08)
sun=lit(through(SUN,5)); dirs=[(0,0,1),(.75,0,.66),(-.75,0,.66),(0,-.8,.6),(0,.75,.66),(0,-1,.05)]; sky=sum(lit(through(np.array(v),2.6,1.8))*w for v,w in zip(dirs,(.28,.14,.14,.2,.09,.15)))
full=lambda a:zoom(a,[n[i]/a.shape[i] for i in range(3)],order=1,grid_mode=True,mode="nearest").astype(f32)
np.savez(sys.argv[1],dens=dens.clip(0,1.6).astype(np.float16),heat=full(sun).astype(np.float16),sky=full(sky).astype(np.float16),size=SIZE); print("cloud",n,"filled",round(float((dens>.3).mean()),2),"sun",round(float(sun[q>.4].mean()),2),"sky",round(float(sky[q>.4].mean()),2),round(time.time()-t0),"s")
