"""The game's own Fire Crackers bang (art/vfx/gas.py "Blast", the picture on Effects.Firecrackers' Bang), kept as gas in 3D instead of a flat picture, and finer.
   nice -n 19 python3 crackers.py out.npz seed [finer=1.5] [frames=6,12,20,32]      frames: of the 64 the game plays, first to last; about 2.5 minutes on one core
   nice -n 19 python3 crackers.py fine in.npz frame out.npz [times=1.5] [crease=1.0]      one frame made finer for a blast close to the eye: torn along small swirls, its creases darker
   nice -n 19 python3 crackers.py torn in.npz frame out.npz seed [width=288] [gaps=1]      one frame torn into tongues of flame, white hot inside, dark gaps and a thin veil of smoke between them
   nice -n 19 python3 crackers.py view plan.json out.npy width      what the eye sees of all of them, without noise (op_pigeon.py writes the plan): light and how much it hides, for a picture as wide as `width`
   nice -n 19 python3 crackers.py burn in.npy out.npy      that view with the fire brighter: hot hearts, dark rims (BURN: gain, folds, how round the balls look, how much darker the far ones, glow)
Per frame: heat_N how much still burns, dens_N smoke; x across, y deep, z up."""
import sys,time
import numpy as np
from scipy.ndimage import map_coordinates,gaussian_filter
from scipy import fft
if sys.argv[1]=="fine":
    src,fr,out=sys.argv[2:5]; M=float(sys.argv[5]) if len(sys.argv)>5 else 1.5; C=float(sys.argv[6]) if len(sys.argv)>6 else 1.0; z=np.load(src); rng=np.random.default_rng(1); f4=np.float32; B,D=[z[f"{k}_{fr}"].astype(f4) for k in("heat","dens")]
    m=(D>.06).astype(f4); mean=lambda s_:gaussian_filter(B*m,s_)/np.maximum(gaussian_filter(m,s_),.05); B=np.clip(B+C*(B-mean(5)*.55-mean(2.2)*.45)*m,0,1.9); n=[int(round(v*M/2))*2 for v in B.shape]      # creases: darker where it is cooler than what is round it
    P=[a.astype(f4) for a in np.meshgrid(*[(np.arange(k,dtype=f4)+.5)*m/k-.5 for k,m in zip(n,B.shape)],indexing="ij",copy=False)]
    for q,amp in((7*M,1.7),(3.2*M,.9),(1.5*M,.45)):
        for a in range(3): w=gaussian_filter(rng.standard_normal(n).astype(f4),q,mode="wrap"); P[a]=P[a]+w*f4(amp/w.std())
    B,D=[np.clip(map_coordinates(v,P,order=1,mode="constant",output=f4),0,None) for v in(B,D)]
    np.savez_compressed(out,size=np.array(n,float)/n[0],**{f"heat_{fr}":B.astype(np.float16),f"dens_{fr}":D.astype(np.float16)}); print("finer",n); sys.exit()
if sys.argv[1]=="torn":      # (the way of tear.py, for these blasts: a noise drawn out along the way the gas flew, bent, takes the heat away: a little inside, nearly all at the rim)
    src,fr,out=sys.argv[2:5]; seed=int(sys.argv[5]); n0=int(sys.argv[6]) if len(sys.argv)>6 else 288; GAP=float(sys.argv[7]) if len(sys.argv)>7 else 1.0; f4=np.float32; z=np.load(src); B,D=[z[f"{k}_{fr}"].astype(f4) for k in("heat","dens")]; rg=np.random.default_rng(seed); q_=n0/B.shape[0]; n=[int(round(v*q_/2))*2 for v in B.shape]; U=20/n[0]; M=112; t0=time.time(); import os; LONG,BEND,EVEN,PULL=[float(v) for v in os.environ.get("TORN",".7,.7,.62,.16").split(",")]      # how short the tongues are, how bent, how much of the tearing has no direction, how far they reach out
    def octs(s0,k,p):
        r=0
        for i in range(k): g=gaussian_filter(rg.standard_normal((M,)*3).astype(f4),s0/2**i,mode="wrap"); r=r+g/g.std()*p**i
        return (r/r.std()).astype(f4)
    look=lambda T,p,k:map_coordinates(T,[(c*k)%M for c in p],order=1,mode="grid-wrap",output=f4); W=[octs(9,3,.55) for _ in range(3)]; ridge=lambda g:1-np.minimum(1,abs(g)*.95); A1,A2,A3=ridge(octs(5,1,1)),ridge(octs(3.6,2,.5)),ridge(octs(3,1,1)); C=octs(7,4,.6); soft=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); H=np.empty(n,np.float16); G=np.empty(n,np.float16)
    for x0 in range(0,n[0],48):
        I=np.meshgrid(np.arange(x0,min(n[0],x0+48),dtype=f4),*[np.arange(k,dtype=f4) for k in n[1:]],indexing="ij"); p=[(I[0]+.5)*U-10,(I[1]+.5)*U-n[1]*U/2,(I[2]+.5)*U-8.6]
        w=[look(T,p,4.2) for T in W]; w2=[look(T,p,13) for T in W[::-1]]; v=[p[i]+w[i]*BEND+w2[i]*.09 for i in range(3)]; r=np.sqrt(v[0]**2+v[1]**2+v[2]**2)+1e-3; k=8+LONG*(r-7); tq=[c/r*k for c in v]
        t=soft(.40*look(A1,tq,4.6)+.34*look(A2,[c*2.1 for c in tq],4.6)+.26*look(A3,[c*3.7 for c in tq],4.6),.18,.80)*(1-EVEN)+EVEN*soft(.5*look(A1,v,3.2)+.32*look(A2,v,7)+.18*look(A3,v,13),.12,.72); s_=look(C,v,6.0); pull=1-PULL*np.clip(t-.35,0,1)*np.clip(1+.5*s_,.3,2); pull=pull*1.10; P=[(v[0]*pull+10)/20*B.shape[0]-.5,(v[1]*pull+n[1]*U/2)/20*B.shape[0]-.5,(v[2]*pull+8.6)/20*B.shape[0]-.5]
        a,b=[map_coordinates(q,P,order=1,mode="constant",output=f4) for q in(B,D)]; edge=1; 
        for c_,m_ in zip(I,n): edge=edge*soft(np.minimum(c_,m_-1-c_)/n[0]+.02*w2[0],.01,.09)
        a=a*edge; b=b*edge; rim=1-soft(a,.15,.95); cut=(1-t)*(.55+.75*rim)*GAP+.09*s_; e=np.clip(a*1.35-cut,0,None); e=e**1.25/(e**1.25+.50)*(2.05-.115*np.clip(r,0,14)+.26*s_)*(.42+.80*t)
        H[x0:x0+48]=np.clip(e,0,1.9); thin=soft(e+.55*b*(t-.25),.02,.32); G[x0:x0+48]=np.clip(b*(.10+.90*thin)*(.6+.6*(1-t))+.10*s_*(b>.05),0,2.2)      # where nothing burns only a thin veil of smoke is left
    H,G=[gaussian_filter(q.astype(f4),.65).astype(np.float16) for q in(H,G)]
    np.savez_compressed(out,size=np.array(n,float)/n[0],**{f"heat_{fr}":H,f"dens_{fr}":G}); print("torn",out.split("/")[-1],n,round(time.time()-t0),"s, heat",[round(float(x),2) for x in np.percentile(H[H>.05].astype(f4),(50,90,99))]); sys.exit()
if sys.argv[1]=="burn":      # the same picture with the fire burning harder, each blast a ball with a white-yellow heart, deep red and soot at its rim, the far ones darker; the folds stay soft
    import os; GAIN,FOLDS,BALL,DEEP,GLOW=[float(v) for v in os.environ.get("BURN","0.96,.92,1.05,.11,.065").split(",")]; SHADE=[float(v) for v in os.environ.get("SHADE",".605,.30,.13,.30,.14").split(",")]      # SHADE: where in the picture it is a little darker (from the left, from the top, how wide, how high) and by how much
    L=np.load(sys.argv[2]).astype(np.float32); K=np.load(sys.argv[2][:-4]+"_balls.npy"); k=L.shape[1]/1920; sm=np.clip(gaussian_filter(K[...,2],1.5*k),.02,None); r,far=[gaussian_filter(K[...,i],1.5*k)/sm for i in(0,1)]; deep=np.clip((far-far[K[...,2]>.5].min())/12,0,1)
    g=np.log(L[...,0]*.6+L[...,1]*.8+L[...,2]*.2+1e-4); m=(L[...,3]>.3).astype(np.float32); near=lambda px:gaussian_filter(g*m,px*k)/np.maximum(gaussian_filter(m,px*k),.02); lo=near(60)
    y,x=np.mgrid[0:L.shape[0],0:L.shape[1]].astype(np.float32); x=x/L.shape[1]; y=y/L.shape[0]; dark=np.exp(-((x-SHADE[0])/SHADE[2])**2-((y-SHADE[1])/SHADE[3])**2)
    r=r+.10*np.clip(near(60)-near(140),-1,1)*-1; ball=np.interp(r,[0,.2,.45,.7,.95,1.2,1.5],[1.0,.86,.67,.50,.33,.19,.12]); h=.55+BALL*(ball-.55)+.06*np.clip(lo-np.log(.30),-1.5,1.5)+.235*FOLDS*np.clip(g-lo,-2,1.3)*np.where(m>0,1,.5)-DEEP*deep-SHADE[4]*dark
    h=np.clip(h*GAIN,0,None); h=np.where(h>.85,.85+.36*(1-np.exp(-(h-.85)/.36)),h)      # and never flat
    X=[0,.12,.26,.42,.60,.80,.98,1.10,1.25]; C=np.array([(0,0,0),(.012,.001,0),(.13,.010,.001),(.70,.085,.004),(1.6,.32,.015),(2.5,.72,.05),(3.8,1.9,.36),(5.2,3.6,1.5),(7.0,5.9,3.6)])
    o=np.stack([np.interp(h,X,C[:,i]) for i in range(3)],-1)*np.clip(L[...,3:]*1.05,0,1)**1.3; hot=np.clip(o-np.array((2.2,.8,.05)),0,None); o+=GLOW*sum(np.stack([gaussian_filter(hot[...,i],p*k) for i in range(3)],-1)*w for p,w in((14,1.0),(60,1.3)))
    L[...,:3]=o; np.save(sys.argv[3],L.astype(np.float32)); sys.exit()
if sys.argv[1]=="view":
    import json; f4=np.float32; p=json.load(open(sys.argv[2])); w=int(sys.argv[4]); h=w*9//16; R=np.array(p["turn"]); E_=np.array(p["eye"]); tn=np.tan(p["angle"]/2); L=np.zeros((h,w,4),f4); K=np.zeros((h,w,3),f4); t0=time.time()      # columns of R: right, up, back
    XS=[0,.10,.28,.50,.72,.92,1.15]; CS=np.array([(0,0,0),(.08,.004,0),(.50,.035,.001),(1.3,.19,.008),(2.1,.62,.05),(2.8,1.45,.24),(3.2,2.35,.95)])
    for b in sorted(p["bangs"],key=lambda b:-np.linalg.norm(np.array(b["at"])-E_)):      # the far ones first, each laid over what is behind it
        z=np.load(b["file"]); B,D=[z[f"{k}_{b['frame']}"].astype(f4) for k in("heat","dens")]; n=np.array(B.shape); up=np.exp(-np.cumsum(D[:,:,::-1],2)[:,:,::-1]*(19.2*.8/n[0])).astype(f4)
        M=np.array(b["turn"]).T/b["size"]; size=n/n[0]; lo=np.array((-.5,-size[1]/2,-.45)); o=M@(E_-np.array(b["at"])); half=size/2; c=lo+half; corner=np.array([[(i>>k&1)*2-1 for k in range(3)] for i in range(8)])*half+c; q=(np.array(b["at"])+corner@M*b["size"]**2-E_)@R; q=q[:,:2]/-q[:,2:]/tn; x0,x1=np.clip([(q[:,0].min()+1)/2*w,(q[:,0].max()+1)/2*w+1],0,w).astype(int); y0,y1=np.clip([(1-q[:,1].max()*w/h)/2*h,(1-q[:,1].min()*w/h)/2*h+1],0,h).astype(int)
        pc=(np.array(b['at'])-E_)@R; far=-pc[2]; bx,by=(pc[0]/far/tn+1)/2*w,(1-pc[1]/far/tn*w/h)/2*h; br=b['size']*.40/far/tn*w/2      # its heart in the picture and how big it is there
        for ya in range(y0,y1,64):
            Y,X=np.meshgrid(np.arange(ya,min(ya+64,y1)),np.arange(x0,x1),indexing="ij"); d=np.stack([(X+.5)/w*2-1,(1-(Y+.5)/h*2)*h/w,np.full(X.shape,-1/tn)],-1).reshape(-1,3)@R.T; d/=np.linalg.norm(d,axis=1)[:,None]; d=d@M.T*b["size"]      # one step of `d` is one width of the whole blast
            with np.errstate(divide="ignore",invalid="ignore"): a,e=(lo-o)/d,(lo+size-o)/d
            tn_=np.nanmax(np.minimum(a,e),1); tf=np.nanmin(np.maximum(a,e),1); I=np.nonzero(tf>np.maximum(tn_,0))[0]; col=np.zeros((len(d),3)); T=np.ones(len(d)); st=.8/n[0]; t=np.maximum(tn_[I],0)+st*np.random.default_rng(2).random(len(I))*.0+st/2
            while len(I):
                P=((o+d[I]*t[:,None]-lo)*n[0]-.5).T; de=map_coordinates(D,P,order=1,mode="constant",output=f4); on=de>.004; J=I[on]
                if len(J):
                    P=P[:,on]; he=map_coordinates(B,P,order=1,mode="constant",output=f4)*b["heat"]; li=map_coordinates(up,P,order=1,mode="nearest",output=f4); x=19.2*b["soot"]*de[on]*st; em=np.stack([np.interp(he,XS,CS[:,i]) for i in range(3)],1)*(np.minimum(he,1.5)**.7*20.5*b["flame"]*st)[:,None]+(x*(.10+.5*li))[:,None]*np.array((.12,.07,.05)); col[J]+=em*(T[J]*np.exp(-x/2))[:,None]; T[J]*=np.exp(-x)
                t=t+st; go=(t<tf[I])&(T[I]>.004); I=I[go]; t=t[go]
            V_=L[ya:ya+64,x0:x1][:Y.shape[0]]; V_[...]=V_*T.reshape(X.shape)[...,None]; V_[...,:3]+=col.reshape(*X.shape,3); V_[...,3]+=1-T.reshape(X.shape); v_=K[ya:ya+64,x0:x1][:Y.shape[0]]; o_=1-T.reshape(X.shape); v_[...]=v_*(1-o_)[...,None]+np.stack([np.hypot(X-bx,Y-by)/br,np.full(X.shape,far),np.ones(X.shape)],-1)*o_[...,None]
        print("blast",b["file"].split("/")[-1],b["frame"],round(time.time()-t0),"s",flush=True)
    np.save(sys.argv[3],L); np.save(sys.argv[3][:-4]+"_balls.npy",K); sys.exit()      # K: how far from the heart of its blast (1 at the rim), how far from the eye, how much there is
out,seed=sys.argv[1],int(sys.argv[2]); K=float(sys.argv[3]) if len(sys.argv)>3 else 1.5; keep=[int(v) for v in (sys.argv[4] if len(sys.argv)>4 else "6,12,20,32").split(",")]
f4=np.float32; Z,X,Y=[int(round(v*K/2))*2 for v in(128,128,112)]; rng=np.random.default_rng(seed); zz,xx,yy=[a.astype(f4) for a in np.meshgrid(np.arange(Z),np.arange(X),np.arange(Y),indexing="ij")]; grid=np.stack([zz,xx,yy]); W=np.zeros((3,Z,X,Y),f4)
kz,kx,ky=np.meshgrid(fft.fftfreq(Z),fft.fftfreq(X),fft.rfftfreq(Y),indexing="ij"); Q=np.stack([np.sin(2*np.pi*k) for k in(kz,kx,ky)]).astype(f4); Q2=(Q**2).sum(0); Q2[Q2<1e-6]=1e9
border=np.ones((Z,X,Y),f4)
for a,n in((xx,X),(yy,Y),(zz,Z)): border*=np.clip(np.minimum(a,n-1-a)/(6*K),0,1)
def blobs(s): g=gaussian_filter(rng.standard_normal((Z,X,Y)).astype(f4),s*K,mode="wrap"); return g/g.std()
at=lambda f,p:map_coordinates(f,p,order=1,mode="nearest",output=f4)
def carry(f,back,fwd,sharp=True):
    a=at(f,back)
    if not sharp: return a
    b=a+.5*(f-at(a,fwd)); return np.clip(b,a-.12*np.abs(a)-.01,a+.12*np.abs(a)+.01)
def project(W,grow):
    F=[fft.rfftn(v) for v in W]; dv=(sum(k*f for k,f in zip(Q,F))+1j*fft.rfftn(grow))/Q2; return np.stack([fft.irfftn(f-k*dv,s=(Z,X,Y)).astype(f4) for k,f in zip(Q,F)])
def swirl(W,e):
    d=lambda f,a:(np.roll(f,-1,a)-np.roll(f,1,a))*.5; w=np.stack([d(W[2],1)-d(W[1],2),d(W[0],2)-d(W[2],0),d(W[1],0)-d(W[0],1)]); m=np.sqrt((w**2).sum(0))+1e-5; n=np.stack([d(m,a) for a in range(3)]); n/=np.sqrt((n**2).sum(0))+1e-5; return e*np.stack([n[1]*w[2]-n[2]*w[1],n[2]*w[0]-n[0]*w[2],n[0]*w[1]-n[1]*w[0]])
D=np.zeros((Z,X,Y),f4); H=np.zeros_like(D); B=np.zeros_like(D); t0=time.time(); res={}; cz,cx,cy=Z*.43,(X-1)/2,(Y-1)/2
for i in range(13):
    q_=1-2*(i+.5)/13; a_=i*2.39996+rng.uniform(-.3,.3); d=np.array([q_,np.cos(a_)*np.sqrt(1-q_*q_),np.sin(a_)*np.sqrt(1-q_*q_)])+rng.normal(0,.15,3); d[0]=d[0]*.9+.1; r=rng.uniform(4,13)*K; s_=rng.uniform(6,11)*K; p=np.array([cz,cx,cy])+d*r
    m=np.exp(-((zz-p[0])**2+(xx-p[1])**2+(yy-p[2])**2)/s_**2); D+=m*1.2; H+=m; B+=m; sp=rng.uniform(2.2,6.2)*K; W+=np.stack([m*c*sp for c in d])
b=np.clip(1+.75*blobs(3.2)+.5*blobs(1.7),0,2.6); D*=b; B=np.clip(B*b,0,1.6); H=np.clip(H*b,0,1.6)
for s_ in(5,2.4): W+=np.stack([blobs(s_) for _ in range(3)])*1.5*K*np.clip(D,0,1)
lumps=np.clip(1+.9*blobs(4),0,3)
for s in range(3+max(keep)+1):
    W[0]+=.030*K*H; W+=swirl(W,.34*K); W*=.955; W*=border*.15+.85
    if s<26 and s%3==0: W+=np.stack([blobs(3.4) for _ in range(3)])*.42*K*np.clip(D,0,1)
    W=project(W,.36*np.exp(-s/9)*np.clip(D,0,1)*lumps); mid=grid-.5*W; vm=np.stack([at(v,mid) for v in W]); back=grid-vm; fwd=grid+vm
    W=np.stack([carry(v,back,fwd,False) for v in W]); D,H,B=[np.clip(carry(q,back,fwd),0,None) for q in(D,H,B)]; B=np.clip(B*.982-.013,0,1.6); H*=.955; D*=.990; n=s-3
    if n in keep:
        for k,a in(("heat",B),("dens",D)): res[f"{k}_{n}"]=(a*border).transpose(1,2,0).astype(np.float16)
        print("frame",n,round(time.time()-t0),"s, hottest",round(float(B.max()),2),flush=True)
np.savez_compressed(out,size=np.array((X,Y,Z),float)/X,**res)
