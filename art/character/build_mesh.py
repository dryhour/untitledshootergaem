"""Stage 1: base body -> sealed, neutral, A-posed, reduced all-quad mesh. Writes work/mesh.npz"""
import sys,os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import numpy as np, json, time, base, cfg
from collections import defaultdict
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
HEIGHT=1.80; TARGET=int(os.environ.get("QUADS","9700"))
V,VT,G=base.load(); q=[tuple(f) for f,_ in G["body"]]; NB=max(max(f) for f in q)+1
seam_src=defaultdict(set)
for f,t in G["body"]:
    for k in range(4):
        a,b=f[k],f[(k+1)%4]; ta,tb=t[k],t[(k+1)%4]
        seam_src[frozenset((a,b))].add((ta,tb) if a<b else (tb,ta))
SEAM={e for e,s in seam_src.items() if len(s)>1}

# ---- skeleton joints and weights that belong to the base
rig=json.load(open(HERE+"/source/rig.json")); rig=rig.get("bones",rig)
def jpos(d):
    if d["strategy"]=="CUBE": return V[sorted({i for f,_ in G[d["cube_name"]] for i in f})].mean(0)
    if d["strategy"]=="VERTEX": return V[d["vertex_index"]]
    return V[d["vertex_indices"]].mean(0)
J={b:[jpos(r["head"]),jpos(r["tail"])] for b,r in rig.items()}
bones=[b for b in rig if b!="Root"]; W=np.zeros((len(V),len(bones)))
for b,l in json.load(open(HERE+"/source/weights.json"))["weights"].items():
    if b in bones:
        for i,w in l: W[i,bones.index(b)]=w
W/=np.maximum(W.sum(1,keepdims=True),1e-9)
kids=defaultdict(list)
for b,r in rig.items(): kids[r["parent"]].append(b)
def chain(b):
    o=[b]
    for k in kids[b]: o+=chain(k)
    return o

# ---- adjacency helpers
def adj(faces):
    EF=defaultdict(list); VE=defaultdict(set)
    for i,f in enumerate(faces):
        for k in range(4):
            a,b=f[k],f[(k+1)%4]; EF[frozenset((a,b))].append(i); VE[a].add(b); VE[b].add(a)
    return EF,VE
EF,VE=adj(q)
def loop(a,b):
    L=[a,b]
    while True:
        p,c=L[-2],L[-1]; near={x for f in EF[frozenset((p,c))] for x in q[f]}
        n=[x for x in VE[c] if x!=p and x not in near]; assert len(VE[c])==4 and len(n)==1
        if n[0]==L[0]: return L
        L.append(n[0])
def flood(ring,seed):
    """faces inside a ring, reached from a seed vertex that lies inside it"""
    re={frozenset((ring[i],ring[(i+1)%len(ring)])) for i in range(len(ring))}
    st=[i for i,f in enumerate(q) if seed in f]; S=set(st)
    while st:
        f=q[st.pop()]
        for k in range(4):
            e=frozenset((f[k],f[(k+1)%4]))
            if e in re: continue
            for g in EF[e]:
                if g not in S: S.add(g); st.append(g)
    return S
from mathutils.kdtree import KDTree
def mirror_map(P,tol=2e-3):
    t=KDTree(len(P)); [t.insert(p,i) for i,p in enumerate(P)]; t.balance(); M=np.empty(len(P),int); worst=0
    for i,p in enumerate(P):
        _,j,d=t.find((-p[0],p[1],p[2])); M[i]=j; worst=max(worst,d)
    assert (M[M]==np.arange(len(P))).all(), "mirror map is not one-to-one"
    print("mirror map ok, worst offset mm",round(worst*1000,4)); return M
MM=mirror_map(V[:NB]); FL=np.array([-1,1,1.])
bmir=[bones.index(b[:-2]+("_r" if b.endswith("_l") else "_l")) if b[-2:] in("_l","_r") else i for i,b in enumerate(bones)]
W[:NB]=(W[:NB]+W[:NB][MM][:,bmir])/2
def symm(): V[:NB]=(V[:NB]+V[:NB][MM]*FL)/2
symm()
def smooth(sel,it,f=.5):
    idx=np.where(sel>0)[0]; nb=[np.array(list(VE[i])) for i in idx]
    for _ in range(it):
        A=np.array([V[n].mean(0) for n in nb]); V[idx]+=(A-V[idx])*(f*sel[idx])[:,None]
# ---- neutral chest and seat: relax the detail away, mannequin style
box=[i for i in range(NB) if .04<V[i,0]<.17 and .28<V[i,2]<.52 and V[i,1]<-.02]
nip=min(box,key=lambda i:np.mean([np.linalg.norm(V[i]-V[j]) for j in VE[i]])); print("chest pole",V[nip].round(3))
for c in (V[nip].copy(),V[nip]*FL):
    # replace the detail with a smooth surface fitted to the ring of chest around it
    dx,dz=V[:NB,0]-c[0],V[:NB,2]-c[2]; d=np.hypot(dx,dz); fr=(V[:NB,1]<c[1]+.05)
    B=lambda x,z:np.stack([np.ones_like(x),x,z,x*x,x*z,z*z,x**3,x*x*z,x*z*z,z**3],1)
    a=np.where((d>.042)&(d<.072)&fr)[0]; k=np.linalg.lstsq(B(dx[a]/.05,dz[a]/.05),V[a,1],rcond=None)[0]
    a=np.where((d<.060)&fr)[0]; w=np.clip((.060-d[a])/.022,0,1); w=w*w*(3-2*w); V[a,1]+=(B(dx[a]/.05,dz[a]/.05)@k-V[a,1])*w
d=np.abs(V[:NB,0]); z=V[:NB,2]; smooth(np.clip((.03-d)/.015,0,1)*((V[:NB,1]>.0)&(z>-.0)&(z<.17)),14)
md=np.where((np.abs(V[:NB,0])<.004)&(V[:NB,2]>-.2)&(V[:NB,2]<.2)&(np.abs(V[:NB,1])<.1))[0]; cr=V[md[V[md,2].argmin()]].copy(); print("crotch",cr.round(3))
r=np.linalg.norm((V[:NB]-cr)*[1.5,1,.9],axis=1); smooth(np.clip((.10-r)/.05,0,1),60,.5)   # plain mannequin surface between the legs
symm()
# ---- eyes: open the lids a touch, then close each socket with an eyeball-shaped cap
ev=sorted({i for f,_ in G["helper-l-eye"] for i in f}); EC=(V[ev].max(0)+V[ev].min(0))/2; ER=.0157
for s in (1,-1):
    c=EC*[s,1,1]
    for i in range(NB):
        p=V[i]; r=p-c
        if np.linalg.norm(r)<.03 and r[1]<-.006:
            zc=-.001; t=r[2]-zc; g=np.exp(-(r[0]/.0105)**2); d0=np.linalg.norm(r)
            r[2]+= ((.0010 if cfg.F else .0026) if t>0 else (0 if cfg.F else -.0007))*g*min(abs(t)/.0025,1)*np.exp(-(t/.011)**2)
            V[i]=c+r*d0/np.linalg.norm(r)
symm()
ringL=loop(7771,next(b for b in VE[7771] if b in set(ringset)) ) if False else None
def ring_through(v,cx):
    for u in VE[v]:
        try: L=loop(v,u)
        except AssertionError: continue
        if len(L)==cx: return L
eyeL=None
for u in VE[7771]:
    try: L=loop(7771,u)
    except AssertionError: continue
    if len(L)==28 and np.ptp(V[L][:,1])<.012: eyeL=L
print("lid ring",len(eyeL),np.ptp(V[eyeL],axis=0).round(4)); deepL=8032
drop=flood(eyeL,deepL); eyeR=[MM[i] for i in eyeL]; drop|=flood(eyeR,MM[deepL])
print("socket faces removed",len(drop))
mouth=None
for u in VE[474]:
    if abs(V[u,0])>1e-5:
        L=loop(474,u)
        if 493 in L: mouth=L; break
# close the lips: both edges meet on one line, the rest of the lip follows
lv0={i:0 for i in mouth}; fr=list(mouth)
for k in range(1,6):
    nx=[]
    for a in fr:
        for b in VE[a]:
            if b not in lv0: lv0[b]=k; nx.append(b)
    fr=nx
ml=np.array([V[i] for i in mouth]); o_=np.argsort(ml[:,0]); xs=np.linspace(ml[:,0].min(),ml[:,0].max(),25); mz_=[]
for x in xs: q_=ml[np.argsort(np.abs(ml[:,0]-x))[:4]]; mz_.append(((q_[:,2].max()+q_[:,2].min())/2,q_[:,1].mean()))
mz_=np.array(mz_); old={i:V[i].copy() for i in lv0}; near_={}
hw=np.abs(xs).max(); fz=np.polyfit((xs/hw)**2,mz_[:,0],2); fy=np.polyfit((ml[:,0]/hw)**2,ml[:,1],2)      # one smooth line, tucked just behind the lips
assert mouth[0]==474 and mouth[19]==493; dz={i:np.polyval(fz,(V[i,0]/hw)**2)+(.00015 if n_<=9 or n_>=29 else -.00015)-V[i,2] for n_,i in enumerate(mouth)}; dy={i:np.polyval(fy,(V[i,0]/hw)**2)+.0012*(1-(V[i,0]/hw)**2)-V[i,1] for i in mouth}; print("lip line moved mm",round(max(map(abs,dy.values()))*1000,2))
mm_=list(mouth); MP=np.array([old[i] for i in mm_])
for i,k in lv0.items():
    j=mm_[int(np.argmin(np.linalg.norm(MP-old[i],axis=1)))] if k else i; V[i,2]+=dz[j]*(1,.92,.75,.5,.28,.1)[k]; V[i,1]+=dy[j]*(1,.6,.2,0,0,0)[k]
symm(); print("lips closed by mm",round(max(abs(x) for x in dz.values())*1000,2))
md=flood(mouth,660 if False else 707); assert len(md)<4000, len(md)
print("mouth bag faces removed",len(md)); drop|=md
faces=[f for i,f in enumerate(q) if i not in drop]
P=[tuple(v) for v in V[:NB]]; PW=[w for w in W[:NB]]; head=np.zeros(len(bones)); head[bones.index("head")]=1
def cap_eye(R,c,flip):
    n=len(R); k=max(range(n),key=lambda i:-abs(V[R[i]][0])) ; a,b=10,4; s=(k-b//2)%n; R=R[s:]+R[:s]
    # sides: R[0..b] (inner corner), R[b..b+a], R[b+a..2b+a], R[2b+a..n]
    g={}
    for j in range(b+1): g[0,j]=R[j]; g[a,j]=R[(2*b+a-j)%n]
    for i in range(a+1): g[i,b]=R[b+i]; g[i,0]=R[(n-i)%n]
    X=lambda i,j:np.array(P[g[i,j]])
    for i in range(1,a):
        for j in range(1,b):
            u,v=i/a,j/b
            p=(1-u)*X(0,j)+u*X(a,j)+(1-v)*X(i,0)+v*X(i,b)-((1-u)*(1-v)*X(0,0)+u*(1-v)*X(a,0)+(1-u)*v*X(0,b)+u*v*X(a,b))
            g[i,j]=("n",p)
    for k2,val in list(g.items()):
        if isinstance(val,tuple):
            p=val[1]-c; p[1]=-np.sqrt(ER**2-p[0]**2-p[2]**2); g[k2]=len(P); P.append(tuple(p+c)); PW.append(head)
    out=[(g[i,j],g[i+1,j],g[i+1,j+1],g[i,j+1]) for i in range(a) for j in range(b)]
    f=out[0]; nrm=np.cross(np.array(P[f[1]])-P[f[0]],np.array(P[f[2]])-P[f[0]])
    f=out[len(out)//2]; nrm=np.cross(np.array(P[f[1]])-P[f[0]],np.array(P[f[2]])-P[f[0]])
    if nrm[1]>0: out=[t[::-1] for t in out]
    faces.extend(out)
cap_eye(eyeL,EC,0); cap_eye(eyeR,EC*FL,1)
R=mouth; assert R[0]==474 and R[19]==493
strip=[(R[k],R[k+1],R[18-k],R[19-k]) for k in range(9)]+[(R[(38-k)%38],R[37-k],R[20+k],R[19+k]) for k in range(9)]
def outward(f): return np.cross(np.array(P[f[1]])-P[f[0]],np.array(P[f[2]])-P[f[0]])[1]<0
def orient(new):
    """wind new faces to match their neighbours"""
    D={(f[k],f[(k+1)%4]) for f in faces for k in range(4)}; todo=list(new)
    while todo:
        for f in todo:
            es=[(f[k],f[(k+1)%4]) for k in range(4)]
            if any(e in D for e in es): f2=f[::-1]
            elif any((b,a) in D for a,b in es): f2=f
            else: continue
            faces.append(f2); D|={(f2[k],f2[(k+1)%4]) for k in range(4)}; todo.remove(f); break
        else: raise SystemExit("orient stuck")
new=faces[-80:]; del faces[-80:]; orient(new); orient(strip)
P=np.array(P); PW=np.array(PW)
used=sorted({i for f in faces for i in f}); mp={o:n for n,o in enumerate(used)}
mp0=dict(mp); SEAM={frozenset(mp[i] for i in e) for e in SEAM if all(i in mp for i in e)}
faces=[tuple(mp[i] for i in f) for f in faces]; P=P[used]; PW=PW[used]
# ---- pose: straight arms about 40 degrees off the body, feet under the hips
def rot(b,axis,ang):
    c=chain(b); w=PW[:,[bones.index(k) for k in c]].sum(1); piv=J[b][0].copy()
    axis=axis/np.linalg.norm(axis)
    def R(p,a):
        a=np.asarray(a)[...,None]; r=p-piv
        return piv+r*np.cos(a)+np.cross(axis,r)*np.sin(a)+axis*(r@axis)[...,None]*(1-np.cos(a))
    P[:]=R(P,ang*w)
    for k in c: J[k]=[R(p[None],np.array([ang]))[0] for p in J[k]]
def ang(a,b): return np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1))
for s,mx in (("_l",1),("_r",-1)):
    u=J["lowerarm"+s][0]-J["upperarm"+s][0]; u/=np.linalg.norm(u); f=J["hand"+s][0]-J["lowerarm"+s][0]; ax=np.cross(f,u)
    print("elbow bend",round(np.degrees(ang(f,u)),1)); rot("lowerarm"+s,ax,ang(f,u)-np.radians(9))
    rot("thigh"+s,np.array([0,1.,0]),mx*np.radians(3)); rot("calf"+s,np.array([0,1.,0]),mx*np.radians(3)); rot("foot"+s,np.array([0,1.,0]),-mx*np.radians(5))
M2=mirror_map(P); P=(P+P[M2]*FL)/2
sc=HEIGHT/np.ptp(P[:,2]); off=np.array([0,-J["pelvis"][0][1],-P[:,2].min()]); P=(P+off)*sc
for b in J: J[b]=[(p+off)*sc for p in J[b]]
eyeC=(EC+off)*sc; ER2=ER*sc
if cfg.F:          # fit this body onto the first character's joints, so both share one skeleton
    MD=np.load(HERE+"/work/mesh.npz"); MJ={str(b):(j[:3],j[3:]) for b,j in zip(MD["bones"],MD["J"])}; nxt={"spine_01":"spine_02","spine_02":"spine_03","spine_03":"neck_01","neck_01":"head"}
    for s in("_l","_r"):
        for a,b in(("clavicle","upperarm"),("upperarm","lowerarm"),("lowerarm","hand"),("thigh","calf"),("calf","foot"),("foot","ball"),("hand","middle_01")): nxt[a+s]=b+s
        for f in("thumb","index","middle","ring","pinky"): nxt[f+"_01"+s]=f+"_02"+s; nxt[f+"_02"+s]=f+"_03"+s
    X=np.zeros_like(P); 
    def xf(b,p):
        h,m=J[b][0],MJ[b][0]
        if b=="head": k=(HEIGHT-m[2])/(P[:,2].max()-h[2]); return m+(p-h)*k
        if b=="pelvis": return m+(p-h)
        e,g=(J[nxt[b]][0],MJ[nxt[b]][0]) if b in nxt else (J[b][1],MJ[b][1]); u,v=e-h,g-m; k=np.linalg.norm(v)/np.linalg.norm(u); c=k if b[:4] in("foot","ball") else (.92 if b[:5] in("upper","lower","neck_") else 1.)
        u=u/np.linalg.norm(u); v=v/np.linalg.norm(v); R=np.array(Vector(u).rotation_difference(Vector(v)).to_matrix()); r=p-h; t=(r@u)[...,None]*u
        return m+(t*k+(r-t)*c)@R.T
    for i,b in enumerate(bones): X+=PW[:,[i]]*xf(b,P)
    kh=(HEIGHT-MJ["head"][0][2])/(P[:,2].max()-J["head"][0][2]); eyeC=xf("head",eyeC[None])[0]; P=X; ER2*=kh; me_=MD["eye"][:3]; d_=me_-eyeC; print("head scale",kh.round(3),"eye shift mm",(d_*1000).round(1),"max joint move mm",round(max(np.linalg.norm(J[b][0]-MJ[b][0]) for b in bones)*1000))
    g=PW[:,bones.index("head")]*np.exp(-((P[:,2]-eyeC[2])/.10)**2); P[:,0]*=1+(me_[0]/eyeC[0]-1)*g; P[:,1]+=d_[1]*g; P[:,2]+=d_[2]*g; eyeC=me_.copy()
    for b in bones: J[b]=[x.copy() for x in MJ[b]]
    J["Root"]=[MD["root"][:3],MD["root"][3:]]; print("floor mm",(P[:,2].min()*1000).round(1),"top",P[:,2].max().round(4)); P=(P+P[mirror_map(P,4e-3)]*FL)/2
FULL=(P.copy(),[tuple(f) for f in faces],PW.copy()); print("sealed mesh: quads",len(faces),"verts",len(P))
# ---- reduce: collapse whole quad strips (keeps every face a quad and both halves the same)
dom=PW.argmax(1); names=np.array(bones)[dom]
imp=np.ones(len(P))
for i,n in enumerate(names):
    if n[:4] in("thum","inde","midd","ring","pink"): imp[i]=2.6
    elif n[:4]=="hand": imp[i]=1.5
    elif n[:4]=="ball": imp[i]=.95
    elif n[:4]=="head":
        x,y,zz=P[i]; face=y<eyeC[1]+.045 and zz<eyeC[2]+.03
        imp[i]=1.8 if face else (1.7 if abs(x)>.071*sc and abs(zz-eyeC[2]+.012)<.05 else 1.2)
        de=np.hypot(abs(x)-eyeC[0],zz-eyeC[2])
        if face and de<.021*sc and y<eyeC[1]+.004: imp[i]=5
for j in ("elbow","hand","knee","ankle"): 
    pass
lv={mp0[i]:0 for i in mouth}; fr=list(lv); ad=adj(faces)[1]
for k in range(1,7):
    nx=[]
    for a in fr:
        for b in ad[a]:
            if b not in lv: lv[b]=k; nx.append(b)
    fr=nx
for i in lv: imp[i]=5                       # keep the lips exactly as they are
for i in used:
    if i>=NB: imp[mp0[i]]=5.5            # the surface of the eye itself
def vnorm(P,faces):
    F=np.array(faces); n=np.cross(P[F[:,2]]-P[F[:,0]],P[F[:,3]]-P[F[:,1]]); N=np.zeros_like(P)
    for k in range(4): np.add.at(N,F[:,k],n)
    return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
def chords(faces):
    EF=defaultdict(list)
    for i,f in enumerate(faces):
        for k in range(4): EF[frozenset((f[k],f[(k+1)%4]))].append(i)
    seen=set(); out=[]
    for e in EF:
        if e in seen: continue
        seen.add(e); st=[e]; c=[]; fs=[]
        while st:
            x=st.pop(); c.append(x)
            for fi in EF[x]:
                fs.append(fi); o=frozenset(set(faces[fi])-x)
                if o not in seen: seen.add(o); st.append(o)
        out.append((c,fs))
    return out
def collapse(P,faces,PWi,seam,edges):
    par=list(range(len(P)))
    def fd(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for e in edges:
        a,b=e; par[fd(a)]=fd(b)
    r=[fd(i) for i in range(len(P))]; nf=[]
    for f in faces:
        g=tuple(r[i] for i in f); s=set(g)
        if len(s)==4: nf.append(g)
        elif len(s)==2 or len(s)==1: continue
        else: return None
    if len({frozenset(f) for f in nf})!=len(nf): return None
    val=defaultdict(int); cnt=defaultdict(int)
    for f in nf:
        for k in range(4): cnt[frozenset((f[k],f[(k+1)%4]))]+=1
    if any(v!=2 for v in cnt.values()): return None
    for e in cnt:
        for i in e: val[i]+=1
    if min(val.values())<3 or max(val.values())>7: return None
    keep=sorted(val); mp={o:n for n,o in enumerate(keep)}
    grp=defaultdict(list)
    for i,x in enumerate(r): grp[x].append(i)
    if any(len(g)>3 for g in grp.values()): return None
    P2=np.array([P[grp[k]].mean(0) for k in keep]); W2=np.array([PWi[grp[k]].mean(0) for k in keep])
    s2={frozenset(mp[r[i]] for i in e) for e in seam if all(r[i] in mp for i in e)}; s2={e for e in s2 if len(e)==2}
    imp2=np.array([imp[grp[k]].max() for k in keep])
    return P2,[tuple(mp[i] for i in f) for f in nf],W2,s2,imp2
bad=set(); t0=time.time(); sig=lambda c:frozenset(tuple(np.round((P[list(e)[0]]+P[list(e)[1]])*500).astype(int)) for e in c[:6])
lim=float(os.environ.get("MAXEDGE",".05"))
while len(faces)>TARGET and time.time()-t0<240:
    N=vnorm(P,faces); C=chords(faces); M=mirror_map.__wrapped__(P) if hasattr(mirror_map,"__wrapped__") else None
    t=KDTree(len(P)); [t.insert(p,i) for i,p in enumerate(P)]; t.balance(); mi=[t.find((-p[0],p[1],p[2]))[1] for p in P]
    own={e:k for k,(c,_) in enumerate(C) for e in c}; cand=[]
    for k,(c,fs) in enumerate(C):
        E=np.array([tuple(e) for e in c]); m=own.get(frozenset(mi[i] for i in c[0]),None)
        if m is None or m<k: continue
        L=np.linalg.norm(P[E[:,0]]-P[E[:,1]],axis=1); A=np.arccos(np.clip((N[E[:,0]]*N[E[:,1]]).sum(1),-1,1)); I=imp[E].max(1)
        cand.append((float(np.mean(L*I*(.35+1.3*A))),k,m))
    cand.sort(); done=False; usedv=set(); batch=[]
    for cost,k,m in cand:
        E=set(C[k][0])|set(C[m][0]); 
        if cost>lim: break
        key=(len(E),round(cost,7))
        if key in bad: continue
        r=collapse(P,faces,PW,SEAM,E)
        if r is None: bad.add(key); continue
        P,faces,PW,SEAM,imp=r; done=True; break
    if not done: print("no more safe strips"); break
print("reduced to quads",len(faces),"tris",2*len(faces),"verts",len(P),"in",round(time.time()-t0,1),"s, last cost",round(cost,5))
# ---- extra loops where elbows and knees fold
def split(chord):
    global P,PW,imp,faces,SEAM
    mid={}; Pn=list(P); Wn=list(PW); In=list(imp)
    for e in chord:
        a,b=e; mid[e]=len(Pn); Pn.append((P[a]+P[b])/2); Wn.append((PW[a]+PW[b])/2); In.append(1.)
        if e in SEAM: SEAM.discard(e); SEAM|={frozenset((a,mid[e])),frozenset((b,mid[e]))}
    out=[]
    for f in faces:
        ks=[k for k in range(4) if frozenset((f[k],f[(k+1)%4])) in mid]
        if not ks: out.append(f); continue
        assert len(ks)==2 and ks[1]-ks[0]==2
        k=ks[0]; a,b,c,d=[f[(k+i)%4] for i in range(4)]; m,n=mid[frozenset((a,b))],mid[frozenset((c,d))]
        out+=[(a,m,n,d),(m,b,c,n)]
    P=np.array(Pn); PW=np.array(Wn); imp=np.array(In); faces=out
for b in ("lowerarm_l","lowerarm_r","calf_l","calf_r"):
    c=J[b][0]; ax=J[b][1]-c; ax/=np.linalg.norm(ax); C=[]
    for ch,fs in chords(faces):
        if len(ch)>26: continue
        m=np.array([(P[list(e)[0]]+P[list(e)[1]])/2 for e in ch]).mean(0)
        dd=np.array([P[list(e)[0]]-P[list(e)[1]] for e in ch]); al=np.abs(dd@ax).mean()/np.linalg.norm(dd,axis=1).mean()
        if np.linalg.norm(m-c)<.12 and al>.7: C.append((abs((m-c)@ax),ch))
    C.sort(key=lambda x:x[0]); print(b,"loops added at mm",[round(x[0]*1000) for x in C[:3]])
    for _,ch in C[:3]: split(ch)
print("with joint loops: quads",len(faces),"tris",2*len(faces))
# ---- settle onto the original surface, evening the spacing without losing shape
FP,FF,FW=FULL; bv=BVHTree.FromPolygons([Vector(p) for p in FP],[(f[0],f[1],f[2]) for f in FF]+[(f[0],f[2],f[3]) for f in FF])
EF,VE=adj(faces); nb=[np.array(sorted(VE[i])) for i in range(len(P))]
toe=np.isin(np.array(bones)[PW.argmax(1)],['ball_l','ball_r'])
for it in range(6):
    N=vnorm(P,faces); A=np.array([P[n].mean(0) for n in nb])-P; A-=N*(A*N).sum(1,keepdims=True)
    f=np.where((imp>=4)|toe,0,np.where(imp>1.6,.10,.22))[:,None]; P=P+A*f
    for i in np.where((imp<4)&~toe)[0]:
        loc,nr,_,d=bv.find_nearest(Vector(P[i]))
        if nr.dot(Vector(N[i]))>.3: P[i]=loc
    t=KDTree(len(P)); [t.insert(p,i) for i,p in enumerate(P)]; t.balance(); mi=[t.find((-p[0],p[1],p[2]))[1] for p in P]; P=(P+P[mi]*FL)/2
N=vnorm(P,faces); conc=np.array([((P[nb[i]].mean(0)-P[i])@N[i])/np.linalg.norm(P[nb[i]]-P[i],axis=1).mean() for i in range(len(P))])
c=(conc>.05)&(PW[:,bones.index('ball_l')]+PW[:,bones.index('ball_r')]>.15); g=c.astype(float)
for i in np.where(c)[0]: g[nb[i]]=np.maximum(g[nb[i]],.6)
for _ in range(12): A=np.array([P[n].mean(0) for n in nb]); P=P+(A-P)*(.45*g)[:,None]
print("toe crease points eased",int(c.sum())); P=(P+P[mi]*FL)/2
os.makedirs(HERE+"/work",exist_ok=True)
np.savez(HERE+f"/work/mesh{cfg.T}.npz",cap=P[imp==5.5],lid=np.array([mp0[i] for i in eyeL]),lip=np.array([mp0[i] for i in mouth]),P=P,F=np.array(faces),W=PW,bones=np.array(bones),seam=np.array([tuple(e) for e in SEAM]),FP=FP,FF=np.array(FF),FW=FW,
  eye=np.array([*eyeC,ER2]),J=np.array([np.concatenate(J[b]) for b in bones]),root=np.concatenate(J["Root"]))
