"""Closes a hand round a gun until palm and fingers rest on it and nothing goes through: searches the hand's place and every joint against the gun's real shape.
fit() finds a grip and returns plain numbers; put() applies them to a pose. All in the gun's space (muzzle -Y, up Z, his left +X, metres)."""
import bpy,math,json
import numpy as np
from mathutils import Vector as V,Matrix
from mathutils.bvhtree import BVHTree
FING=("index","middle","ring","pinky"); SEG=("01","02","03")
def inside(t,p):
    """a ray out of a closed shape crosses it an odd number of times; two of three rays decide"""
    n=0
    for d in(V((.31,.87,.38)),V((-.83,.21,.52)),V((.12,-.45,-.88))):
        d=d.normalized(); o=p.copy(); c=0
        while c<40:
            h=t.ray_cast(o,d)
            if h[0] is None: break
            c+=1; o=h[0]+d*1e-6
        n+=c%2
    return n>=2
class Field:
    """how far a place is from the gun (below 0: inside), on a grid"""
    def __init__(s,root,lo,hi,step=.0025,reach=.03):
        s.lo=np.array(lo); s.h=step; s.reach=reach; n=[int(math.ceil((b-a)/step))+1 for a,b in zip(lo,hi)]; s.d=np.full(n,reach); inv=root.matrix_world.inverted()
        for o in root.children:
            m=inv@o.matrix_world; vs=[m@v.co for v in o.data.vertices]; a=np.array(vs); l=np.maximum(np.floor((a.min(0)-reach-s.lo)/step).astype(int),0); u=np.minimum(np.ceil((a.max(0)+reach-s.lo)/step).astype(int)+1,n)
            if (l>=u).any(): continue
            t=BVHTree.FromPolygons(vs,[tuple(f.vertices) for f in o.data.polygons]); c=(a.min(0)+a.max(0))/2; hs=(a.max(0)-a.min(0))/2
            G=np.stack(np.meshgrid(*[np.arange(p,q) for p,q in zip(l,u)],indexing="ij"),-1).reshape(-1,3); P=s.lo+G*step; far=np.linalg.norm(np.maximum(np.abs(P-c)-hs,0),axis=1); cur=s.d[G[:,0],G[:,1],G[:,2]]
            for i in np.nonzero(far<cur)[0]:
                q,no,_,d=t.find_nearest(V(P[i]))
                if q is None: continue
                if (V(P[i])-q).dot(no)<0 and inside(t,V(P[i])): d=-d
                if d<cur[i]: s.d[tuple(G[i])]=d
    def __call__(s,p):
        q=(p-s.lo)/s.h; n=np.array(s.d.shape); out=((q<0)|(q>n-1.001)).any(1); q=np.clip(q,0,n-1.001); i=q.astype(int); f=q-i; r=0
        for a in(0,1):
            for b in(0,1):
                for c in(0,1): r=r+s.d[i[:,0]+a,i[:,1]+b,i[:,2]+c]*(f[:,0] if a else 1-f[:,0])*(f[:,1] if b else 1-f[:,1])*(f[:,2] if c else 1-f[:,2])
        return np.where(out,s.reach,r)
def rot(ax,deg):
    ax=np.asarray(ax,float); a=math.radians(deg); n=np.linalg.norm(ax)
    if n<1e-9: return np.eye(3)
    x,y,z=ax/n; K=np.array(((0,-z,y),(z,0,-x),(-y,x,0))); return np.eye(3)+math.sin(a)*K+(1-math.cos(a))*K@K
def skin_points(o,vs,step=.006):
    """points all over a mesh, not only its corners, each with the vertex group that moves it most"""
    gi={g.index:g.name for g in o.vertex_groups}; w=[{gi[g.group]:g.weight for g in v.groups} for v in o.data.vertices]; out=[]
    for f in o.data.polygons:
        i=list(f.vertices)
        for t in range(1,len(i)-1):
            c=(i[0],i[t],i[t+1]); P=[vs[k] for k in c]; n=max(1,int(math.ceil(max(np.linalg.norm(P[0]-P[1]),np.linalg.norm(P[1]-P[2]),np.linalg.norm(P[2]-P[0]))/step)))
            for a in range(n+1):
                for b in range(n+1-a):
                    q=(a/n,b/n,1-a/n-b/n); g={}
                    for z,k in zip(q,c):
                        for m,e in w[k].items(): g[m]=g.get(m,0)+e*z
                    if g: out.append((max(g,key=g.get),sum(z*p for z,p in zip(q,P))))
    return out
def search(f,x,step,rounds=60,seed=1):
    """steps along each number and at random, shrinking"""
    rng=np.random.default_rng(seed); x=np.array(x,float); step=np.array(step,float); b=f(x); k=1.0
    for _ in range(rounds):
        old=b
        for D in list(np.eye(len(x)))+list(rng.normal(size=(len(x)*2,len(x)))*.6):
            for s in(1,-1):
                y=x+D*step*k*s; v=f(y)
                if v<b: x,b=y,v; break
        if b>old*.995: k*=.7
        if k<.01: break
    return x,b
class Hand:
    def __init__(s,p,meshes,k):
        """rest shape: for every bone of the hand the mesh points that go with it, relative to the wrist, axes: fingers, palm, across"""
        s.k=k; f,n=p.handrest(k); f=f.normalized(); n=(n-f*n.dot(f)).normalized(); R=np.array(Matrix((f,n,f.cross(n)))); w=np.array(p.rest("hand"+k)); s.R=R; ai=p.ao.matrix_world.inverted(); s.pts={}; names=["hand"+k]+[f"{g}_{j}{k}" for g in FING+("thumb",) for j in SEG]; got={n:[] for n in names}
        for o in meshes:
            m=ai@o.matrix_world; vs=[np.array(m@v.co) for v in o.data.vertices]
            if not any(g.name in got for g in o.vertex_groups): continue
            for b,q in skin_points(o,vs):
                if b in got: got[b].append(R@(q-w))
        s.pts={b:np.array(v) for b,v in got.items()}; s.head={b:R@(np.array(p.rest(b))-w) for b in names}
    def place(s,at,f,n):
        """matrix from the hand's own axes to the gun's"""
        f=np.asarray(f,float); f/=np.linalg.norm(f); n=np.asarray(n,float); n=n-f*n.dot(f); n/=np.linalg.norm(n); return np.stack((f,n,np.cross(f,n)),1),np.asarray(at,float)
    def finger(s,g,M,at,turns):
        """turns: (joint 0-2, axis in the gun's space, degrees), one after the other -> points of the three parts"""
        P=[s.pts[f"{g}_{j}{s.k}"]@M.T+at for j in SEG]; J=[M@s.head[f"{g}_{j}{s.k}"]+at for j in SEG]
        for j,ax,d in turns:
            r=rot(ax,d); c=J[j]
            for i in range(j,3): P[i]=(P[i]-c)@r.T+c; J[i]=r@(J[i]-c)+c
        return P,J
def turns(g,M,q,k):
    """finger: sideways, then the three joints; thumb: swing in its first joint (two ways and a roll), then the two others"""
    ax=np.cross(M[:,0],M[:,1])
    if g!="thumb": r=rot(M[:,1],q[0]); return [(0,M[:,1],q[0]),(0,r@ax,q[1]),(1,r@ax,q[2]),(2,r@ax,q[3])]
    r=rot(M[:,0],q[0])@np.eye(3); a2=r@M[:,1]; r2=rot(a2,q[1])@r; a3=r2@ax; r3=rot(a3,q[2])@r2; b=r3@(M[:,0]*.75+M[:,1]*.1+ax*(.0)); return [(0,M[:,0],q[0]),(0,a2,q[1]),(0,a3,q[2]),(1,b,q[3]),(2,b,q[4])]
def fit(hand,field,at,f,n,rest,thumb,own={},aim={},gap=.0006,free=(.012,10),flush=.0):
    """rest: finger angles to stay near; aim: {finger: place for its tip}; free: how far hand may move and tilt"""
    rng=np.random.default_rng(3); wr=hand.pts["hand"+hand.k]; f=np.asarray(f,float); n=np.asarray(n,float)
    def H(v): r=rot((v[3],v[4],v[5]),float(np.linalg.norm(v[3:]))); return hand.place(np.asarray(at)+v[:3],r@f,r@n)
    palm=wr[(wr[:,0]>.02)&(wr[:,1]>np.median(wr[:,1]))]
    def cost_hand(v):
        M,a=H(v); w0=hand.pts['thumb_01'+hand.k]@M.T+a if 'thumb' in aim else None; d=field(wr@M.T+a)-gap; e=field(palm@M.T+a)-gap; c=(np.minimum(d,0)**2).mean()*1e6+np.sort(np.maximum(e,0))[:max(4,len(e)//2)].mean()*30+(np.abs(v[:3])/free[0]).dot(np.ones(3))*.02+(np.abs(v[3:])/free[1]).sum()*.02
        for g in FING:      # with fingers half closed they should come close, not start inside the gun
            P,_=hand.finger(g,M,a,turns(g,M,(0,*[x*.5 for x in rest]),hand.k)); c+=(np.minimum(field(P[0])-gap,0)**2).mean()*1e5
        if w0 is not None: c+=(np.minimum(field(w0)-gap,0)**2).mean()*3e5
        return c+1e3*np.maximum(np.abs(v[:3])-free[0],0).sum()+np.maximum(np.abs(v[3:])-free[1],0).sum()
    v,c=search(cost_hand,np.zeros(6),[.006]*3+[5]*3); M,a=H(v); out=dict(at=a.tolist(),f=M[:,0].tolist(),n=M[:,1].tolist(),q={}); print("hand moved",np.round(v,4),"cost",round(c,4))
    for g in FING+("thumb",):
        r0=np.array(own.get(g,(0,*rest)) if g!="thumb" else thumb,float); st=[5,12,12,10] if g!="thumb" else [14,14,14,12,12]
        def cost(q):
            P,J=hand.finger(g,M,a,turns(g,M,q,hand.k)); c=0
            for i,p in enumerate(P):
                d=field(p)-gap; c+=(np.minimum(d,0)**2).mean()*1.2e6+max(0,-float(d.min())-.0006)*400
                if g not in aim: c+=np.sort(np.abs(d))[:max(4,len(d)//12)].mean()*((.0,40,70) if g!="thumb" else (0,30,60))[i]
            if g in aim: c+=np.linalg.norm(P[2].mean(0)-aim[g])*60+(np.minimum(field(P[2])-gap,0)**2).mean()*2e6
            w=np.array((.03,.012,.012,.02) if g!="thumb" else (.012,.012,.012,.015,.015)); c+=((q-r0)**2*w**2).sum()*.35
            lim=((-26,26) if g in aim else (-14,14),(-8,92),(0,108),(0,75)) if g!="thumb" else ((-95,95),(-60,60),(-60,60),(-10,70),(-10,80)); return c+sum(max(a_-x,0,x-b_) for x,(a_,b_) in zip(q,lim))*.5
        best=min((search(cost,r0+(rng.normal(size=len(r0))*np.array(st)*1.2 if t else 0),st,seed=t) for t in range(12 if g in aim or g=='middle' else 5)),key=lambda z:z[1]); q=best[0]; P,_=hand.finger(g,M,a,turns(g,M,q,hand.k)); d=[field(x) for x in P]
        print(f"{g:7s}",np.round(q,0),"cost",round(best[1],3),"nearest mm",[round(float(x.min())*1000,1) for x in d]); out["q"][g]=[float(x) for x in q]
    d=field(wr@M.T+a); print("palm nearest mm",round(float(d.min())*1000,1),"points within 3 mm",int((d<.003).sum()),"of",len(d)); return out
def put(p,k,G,D,g,elbow):
    """G, D: a place / a direction from the gun's space into the armature's"""
    a=p.reach("upperarm"+k,"lowerarm"+k,"hand"+k,G(g["at"]),elbow,(0,1,0)); p.hand(k,D(g["f"]),D(g["n"])); M=np.stack((g["f"],g["n"],np.cross(g["f"],g["n"])),1)
    for n,q in g["q"].items():
        for j,ax,d in turns(n,M,q,k): p.turn(f"{n}_{SEG[j]}{k}",D(ax),d)
    return a
def through(meshes,field,GI,k):
    """the finished mesh against the gun: how deep any point of this hand sits in it (mm)"""
    dg=bpy.context.evaluated_depsgraph_get(); r={}
    for o in meshes:
        if not any(g.name=="hand"+k for g in o.vertex_groups): continue
        e=o.evaluated_get(dg); me=e.to_mesh(); m=GI@e.matrix_world
        for b,q in skin_points(o,[np.array(m@v.co) for v in me.vertices],.003):
            if b.endswith(k) and b.split("_")[0] in FING+("thumb","hand"): r.setdefault(b.split("_")[0],[]).append(q)
        e.to_mesh_clear()
    return {b:round(float(field(np.array(v)).min())*1000,1) for b,v in r.items()}
