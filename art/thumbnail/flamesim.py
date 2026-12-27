"""Fire as a camera sees it: a fine 2D gas solver whose burning edge is drawn; flames.py stands several sheets of it one behind the other.
   nice -n 19 python3 flamesim.py wall|ball|muzzle out.npz seed      (under a minute, one thread)
   Keeps `hot` (how much light: 0 dark, 1 yellow, 3 white) and `soot` (how dense the smoke is), row 0 at the top. wall repeats from left to right."""
import sys,os,time
for k in("OMP_NUM_THREADS","OPENBLAS_NUM_THREADS","VECLIB_MAXIMUM_THREADS"): os.environ.setdefault(k,"1")
import numpy as np
from scipy.ndimage import map_coordinates as mc,gaussian_filter as gf
from scipy import fft
kind,out,seed=sys.argv[1],sys.argv[2],int(sys.argv[3]); rg=np.random.default_rng(seed); f32=np.float32
W,H,steps,dt,nx=dict(wall=(2.6,3.4,100,.014,640),ball=(2.4,1.6,80,.009,896),muzzle=(1.5,1.0,32,.0010,896))[kind]
nz=int(round(nx*H/W/2))*2; h=W/nx; mx,mz=nx//2,nz//2; hh=2*h; wrap="grid-wrap" if kind=="wall" else "nearest"
X,Z=[a.astype(f32) for a in np.meshgrid((np.arange(nx)+.5)*h,(np.arange(nz)+.5)*h,indexing="ij")]; X2,Z2=X[::2,::2],Z[::2,::2]; I=np.indices((nx,nz)).astype(f32); J=np.indices((mx,mz)).astype(f32)
u=np.zeros((2,mx,mz),f32); T=np.zeros((nx,nz),f32); K=T.copy()
kx=2*np.pi*np.fft.fftfreq(mx,hh)[:,None]; kz=2*np.pi*np.fft.rfftfreq(2*mz,hh)[None]; k2=kx*kx+kz*kz; k2[0,0]=1; slow=np.exp(-k2*.10**2)      # the big slow whirls only a flat world has are braked
def project(u,drag):
    a,b=[fft.rfft2(np.concatenate((q,s*q[:,::-1]),1)) for q,s in((u[0],1),(u[1],-1))]; q=(kx*a+kz*b)/k2; d=1-drag*slow; i=lambda a:fft.irfft2(a*d,s=(mx,2*mz))[:,:mz]; return np.stack((i(a-kx*q),i(b-kz*q))).astype(f32)
def curl(l,s):
    p=gf(rg.standard_normal((mx,mz)).astype(f32),l/hh,mode="wrap"); p*=s*l/p.std(); return np.stack((np.gradient(p,hh,axis=1),-np.gradient(p,hh,axis=0))).astype(f32)
def speck(l): p=gf(rg.standard_normal((nx,nz)).astype(f32),l/h,mode="wrap"); return p/p.std()
def carry(a,B,Bf):
    f=mc(a,B,order=1,mode=wrap,prefilter=False); g=mc(f,Bf,order=1,mode=wrap,prefilter=False); return np.clip(f+.5*(a-g),f*.7,f*1.35+.01)
soft=lambda a,b,v:np.clip((v-a)/(b-a),0,1)**2*(3-2*np.clip((v-a)/(b-a),0,1))
N=6; ax=(np.arange(N)+rg.uniform(.15,.85,N))/N*W; ak=rg.uniform(.6,1.15,N); ap=rg.uniform(0,6.3,N); t0=time.time()
for s in range(steps):
    t=s*dt; wx=np.zeros((mx,mz),f32); wz=wx.copy(); hot2=np.minimum(1,T[::2,::2]*1.5)
    if kind=="wall":      # each tongue draws its fuel in towards its own axis as it speeds up
        d=np.stack([(X2-ax[i]-.10*np.sin(t*4+ap[i]-Z2*2.2)*(.3+Z2)+W/2)%W-W/2 for i in range(N)]); n=abs(d).argmin(0); dn=np.take_along_axis(d,n[None],0)[0]; wx=-1.5*dn*np.minimum(1,Z2/.3); wz=(.9+2.0*np.sqrt(Z2))*(.62+.55*ak[n])*np.exp(-(dn/.30)**2)+.35
        g=ak[abs(d[:,:,0]).argmin(0)]*np.exp(-(abs(d[:,:,0]).min(0)/.21)**2)*(.85+.3*np.sin(t*17+ap[abs(d[:,:,0]).argmin(0)])); src=np.repeat(g,2)[:,None]*np.exp(-(Z/.13)**2)*(1+.35*speck(.045)); CO,BU,ST,DR,V=.80+.55*Z*(1.25-ak[np.repeat(np.repeat(n,2,0),2,1)]),9,(.6,1.0,.5),.10,1
    elif kind=="ball":      # seen from the ball: the air rushes past it
        r=np.hypot(X-1.66,Z-.66); r2=r[::2,::2]; k=np.exp(-((r2/.27)**4)); wx=-3.4*(1-.55*k)+1.1*k*(Z2-.66)/.2; wz=.5+.9*np.clip((1.66-X2)/1.3,0,1)-1.1*k*(X2-1.66)/.2+(.66-Z2)*1.5*np.clip((1.6-X2),0,1)
        src=soft(.25,.17,r)*(.40+.26*speck(.028)+.24*speck(.07))+soft(.12,0,r)*.5; CO,BU,ST,DR,V=2.6,4,(1.7,1.4,.5),.14,1
    else:      # jets out of the brake: one ahead, two aside
        src=np.exp(-(max(t-.024,0)/.012)**2)*np.exp(-((X-.07)/.045)**2-((Z-.5)/.024)**2)*(1.4+.35*speck(.02)); qx,qz=X2-.05,Z2-.5; r=np.hypot(qx,qz)+.02; an=np.arctan2(qz,qx)
        for a,w,v in((0,.20,46),(1.05,.15,22),(-1.0,.15,21),(.45,.11,33),(-.40,.11,34)): q=v*np.exp(-((an-a)/w)**2)/(1+r*1.6); wx+=q*np.cos(a); wz+=q*np.sin(a)
        CO,BU,ST,DR,V=15,0,(1.0,1.0,.3),.30,9
    T=np.maximum(T,src.astype(f32).clip(0,1.5)); K=np.maximum(K,T*.6)
    if s%3==0: turb=curl(.028,ST[0])+curl(.075,ST[1])+curl(.2,ST[2])
    u[1]+=dt*BU*T[::2,::2]; u+=dt*turb*V*V*15*hot2
    w=np.gradient(u[0],hh,axis=1)-np.gradient(u[1],hh,axis=0); aw=gf(abs(w),1); gx,gz=np.gradient(aw,hh); n=np.hypot(gx,gz)+1e-3; u+=dt*V*22*hh*np.stack((gz/n*w,-gx/n*w))*hot2
    u=project(u,DR); c=np.stack((u[0]+wx,u[1]+wz)).astype(f32)
    B2=J-c*(dt/hh); u=np.stack([mc(q,B2,order=1,mode=wrap,prefilter=False) for q in u]).astype(f32)
    C=np.stack([mc(q,(I-.5)/2,order=1,mode=wrap,prefilter=False) for q in c]); B=I-C*(dt/h); Bf=I+C*(dt/h); T,K=[carry(q,B,Bf).clip(0,None).astype(f32) for q in(T,K)]
    T=(T-dt*CO*(.34+.62*T)).clip(0,None); K=(K+dt*.8*T*(kind!="muzzle"))*(1-dt*(.7 if kind!="muzzle" else 9))
    if kind!="wall": e=np.minimum(1,np.minimum(X,np.minimum(Z,H-Z))/.12); T*=e; K*=e
# where the gas burns is a thin skin: bright along its folds, a thinner light inside
g=np.hypot(*np.gradient(gf(T,.9,mode="wrap"))); g=np.minimum(g/(np.percentile(g[T>.05],93)+1e-6),1.3); near=gf(T,.03/h,mode="wrap")
hot=soft(.03,.42,T)*(.20+1.5*T*(.35+near))+soft(.03,.22,T)*g**1.4*.8*(.2+near*1.4)
# the shutter is open a moment: everything is drawn out a little the way it flies
B=C*(dict(wall=.011,ball=.010,muzzle=.0030)[kind]/h); hot=sum(mc(hot.astype(f32),I-B*k,order=1,mode=wrap,prefilter=False)*w_ for k,w_ in zip(np.linspace(-.5,.5,9),(.6,1,1.2,1.2,1.2,1.2,1.2,1,.6)))/9.2
np.savez_compressed(out,hot=hot.T[::-1].astype(np.float16),soot=K.T[::-1].astype(np.float16),size=(W,H)); print(kind,seed,hot.shape,"hot max",round(float(hot.max()),2),"lit",round(float((hot>.1).mean()),2),"speed",round(float(abs(u).max()),1),round(time.time()-t0),"s")
