"""Where the Reaper's clothes are patched, darned and torn, painted on their sheets from where each dot lies on the body (build.py leaves
that in tex/*_at.npz):  python3 patches.py  -> tex/P_cloth.png, tex/P_wear.png  (red: which patch cloth, green: stitches, blue: how it lies)"""
import os,numpy as np; from PIL import Image; H=os.path.dirname(os.path.abspath(__file__))
def grow(a): b=np.repeat(np.repeat(a,2,0),2,1).astype(float); return (b+np.roll(b,1,0)+np.roll(b,1,1)+np.roll(np.roll(b,1,0),1,1))/4
def noise(p,size,seed=0):
    q=p/size+seed*17.3; i=np.floor(q).astype(np.int64); f=q-i; f=f*f*(3-2*f); r=0
    for k in range(8):
        o=np.array([k&1,k>>1&1,k>>2&1]); n=i+o; h=(n[...,0]*73856093)^(n[...,1]*19349663)^(n[...,2]*83492791)^(seed*2654435761); h=(h^(h>>13))*1274126177; h=((h^(h>>16))&0xffff)/65535.; r=r+h*np.prod(np.where(o,f,1-f),axis=-1)
    return r*2-1
ss=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def lay(P,L,name,ok=None):
    out=np.zeros(P.shape); wob=noise(P,.11,3)*.014+noise(P,.03,4)*.006
    for c,n,up,w,h,kind in L:      # middle, which way it faces, how far it is turned, size, which cloth
        c,n=np.array(c),np.array(n,float); n/=np.linalg.norm(n); u=np.cross((0,0,1),n); u/=np.linalg.norm(u); v=np.cross(n,u); a=np.radians(up); u,v=u*np.cos(a)+v*np.sin(a),v*np.cos(a)-u*np.sin(a); q=P-c; x,y,d=q@u,q@v,np.abs(q@n)
        e=np.minimum(w/2-np.abs(x)+wob,h/2-np.abs(y)+np.roll(wob,40,0)); on=(e>0)&(d<.20)
        if ok is not None: on&=ok
        if kind>0: out[...,0]=np.where(on,kind,out[...,0]); out[...,2]=np.where(on,.55+.45*ss(e,0,.012),out[...,2]); out[...,1]=np.where(on,0,out[...,1])
        m=(np.abs(e-.018)<.0042)&on; along=np.where(w/2-np.abs(x)<h/2-np.abs(y),y,x); s=((along/.034)%1<.58)&m
        if kind<=0: e2=np.abs(x+wob*1.5); on=(np.abs(y)<h/2)&(d<.2); m=(e2<.004)&on; out[...,2]=np.where(m,.02,out[...,2]); s=(e2<.030)&on&(((y+.3*x)/.040)%1<.20)      # a tear, sewn shut
        out[...,1]=np.where(s,1,out[...,1])
    Image.fromarray((np.clip(out[::-1],0,1)*255).astype(np.uint8)).save(f"{H}/tex/{name}.png"); print(name,(out[...,0]>0).mean())
c=np.load(H+"/tex/cloth_at.npz")["p"].astype(float); w=np.load(H+"/tex/wear_at.npz")
lay(grow(c),[((.42,-.45,2.85),(.4,-1,0),4,.34,.42,.35),((-.55,-.40,2.55),(-.7,-1,0),-7,.30,.30,.65),((-.36,-.42,4.05),(-.4,-1,0),5,.24,.30,.65),((.40,-.40,4.15),(.4,-1,0),0,.05,.30,0),((.35,.45,3.05),(.3,1,0),-5,.40,.44,.95),((-.45,.45,2.55),(-.4,1,0),9,.30,.26,.35),((-.10,.45,4.0),(0,1,0),-3,.30,.24,.35),((.78,0,2.75),(1,0,0),3,.36,.46,.65),((-.78,.0,3.0),(-1,0,0),-4,.05,.40,0),
 ((-.95,-.12,4.70),(-1,-.4,.3),6,.26,.26,.35),((.55,.42,4.72),(.3,1,.2),-8,.34,.30,.65),((.55,-.38,4.72),(.4,-1,.3),7,.22,.24,.95),((-.35,.45,4.65),(-.2,1,.1),12,.05,.28,0)],"P_cloth")
lay(w["p"].astype(float),[((.36,-.30,1.98),(.15,-1,0),4,.32,.34,.35),((-.36,-.30,2.02),(-.15,-1,0),-6,.28,.36,.95),((-.45,-.35,2.70),(-.3,-1,0),3,.22,.24,.65),((.40,.30,2.1),(.1,1,0),0,.28,.30,.65),((1.18,-.03,4.15),(1,-.1,0),5,.24,.28,.65),((-1.17,.05,4.25),(-1,.1,0),0,.05,.24,0),((-.12,-.48,4.05),(0,-1,0),-4,.16,.18,.65)],"P_wear",w["m"])
