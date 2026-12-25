"""The Reaper's face, locs, cloak and clothes, in studs, over the uniformed man (../jumper/base.py). +X = his left, -Y = his front.
The tools are Jumper's and Ace's. What is smooth cloth here is written as a surface P(u,v): the mesh takes few points of it, and its
normals, taken from many more, go into a picture (tex/N_cloth.png) that bake.py lays on."""
import sys,os,math,random,importlib.util as iu; H=os.path.dirname(os.path.abspath(__file__)); AR=os.path.dirname(H); sys.path.insert(0,AR+"/ace")
s_=iu.spec_from_file_location("jshape",AR+"/jumper/shape.py"); J=iu.module_from_spec(s_); s_.loader.exec_module(J)
from kit import *; import kit, bpy, numpy as np; from mathutils.bvhtree import BVHTree; from mathutils.kdtree import KDTree
MForm,smooth,pts_of,let_out,crease,ss,nss=J.MForm,J.smooth,J.pts_of,J.let_out,J.crease,J.ss,J.nss
EYE=(.1062,-.4197,5.8784)
# =================================================================================================================== the face
def face(o):
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); ax=np.abs(c[:,0]); sg=np.sign(c[:,0]); d=np.zeros_like(c)
    keep=nss(np.sqrt((ax-EYE[0])**2+(c[:,1]-EYE[1])**2+(c[:,2]-EYE[2])**2),.060,.095)
    w=lambda p,s:np.exp(-(((ax-p[0])/s[0])**2+((c[:,1]-p[1])/s[1])**2+((c[:,2]-p[2])/s[2])**2))
    d[:,1]+=.010*w((0,-.49,5.875),(.030,.12,.045)); k=w((.050,-.52,5.725),(.040,.08,.036)); d[:,0]+=sg*.020*k; d[:,2]-=.003*k; d[:,0]+=sg*.010*w((.030,-.54,5.80),(.030,.08,.05)); d[:,1]-=.006*w((0,-.56,5.735),(.05,.06,.035))      # a broad nose
    k=w((0,-.50,5.617),(.11,.09,.050)); d[:,2]+=(c[:,2]-5.617)*.26*k; d[:,1]-=.016*w((0,-.50,5.617),(.085,.09,.040)); d[:,0]+=sg*.008*w((.085,-.47,5.617),(.04,.08,.04))      # full lips
    d[:,1]-=.007*w((.090,-.47,5.960),(.085,.09,.028)); d[:,0]+=sg*.012*w((.235,-.33,5.775),(.05,.12,.05)); d[:,0]-=sg*.016*w((.215,-.36,5.640),(.055,.12,.065))      # brow, cheekbones, thin cheeks
    d[:,1]-=.012*w((0,-.47,5.500),(.085,.10,.050)); d[:,0]+=sg*.014*w((.21,-.16,5.52),(.07,.12,.06)); d[:,1]+=.010*w((.150,-.45,5.800),(.045,.08,.028))      # chin, jaw, hollows under the eyes
    k=nss(ax,.285,.33)*(np.abs(c[:,2]-5.83)<.17); d[:,0]-=sg*np.maximum(ax-.29,0)*.30*k
    c+=d*keep[:,None]; me.vertices.foreach_set("co",c.ravel()); me.update()
# =================================================================================================================== the scalp: where every loc grows
HC=V((0,-.115,5.90)); LOCS=[]
def hairline(th): return np.interp(th,[0,.45,.72,.92,1.06,1.20,1.36,1.52,1.72,1.95,2.3,2.7,3.15],[6.105,6.105,6.085,6.02,5.985,5.965,5.955,5.950,5.945,5.80,5.72,5.69,5.68])
def roots(BV):
    """[(where, way it is laid, side)] : three rows a side, front to back, off a middle parting; then the back of the head"""
    out=[]
    def at(d): d=V(d).normalized(); h=BV.ray_cast(HC+d*1.5,-d); return h[0],h[1]
    for ph,PS in((13,(-49,-25,0,25)),(39,(-47,-22,3,28)),(66,(-26,0,24))):
        for j,ps in enumerate(PS):
            for s in(1,-1):
                f,q=math.radians(ph),math.radians(ps); d=(s*math.sin(f)*math.cos(q),math.sin(q),math.cos(f)*math.cos(q)); p,n=at(d); t=j/3
                out.append((p,n,V((s*lerp(.95,.30,t) if ph<60 else s*.35,lerp(.42,.95,t) if ph<60 else .75,0 if ph<60 else -.3)),s))
    for az,z in((112,5.98),(146,6.00),(128,5.83),(163,5.80)):
        for s in(1,-1): r=math.radians(az); p,n=at((s*math.sin(r),-math.cos(r),(z-5.90)*3)); out.append((p,n,V((s*math.sin(r)*.3,-math.cos(r)*.5,-.8)),s))
    return out
def knots(c,L,n=6):
    """the n places along a path whose straight joins stay closest to it, as shares of its length"""
    m=len(c); cost=np.zeros((m,m))
    for i in range(m):
        for j in range(i+2,m): d=c[j]-c[i]; l=np.linalg.norm(d); q=c[i+1:j]-c[i]; cost[i,j]=(np.linalg.norm(np.cross(q,d/max(l,1e-6)),axis=1)**2).sum()+.004*(l*1.6)**4
    B=np.full((n,m),1e9); A=np.zeros((n,m),int); B[0,0]=0
    for k in range(1,n):
        for j in range(1,m): q=B[k-1,:j]+cost[:j,j]; A[k,j]=int(q.argmin()); B[k,j]=q.min()
    out=[m-1]
    for k in range(n-1,0,-1): out.append(A[k,out[-1]])
    return [float(L[i]/L[-1]) for i in out[::-1]]
def locs(BVhead,BVall,seed=5,sides=5):
    """hangs each loc from its root over the head, the hood and the shoulders; thick, rope-like, each its own length"""
    R=random.Random(seed); T=[]; RT=roots(BVhead); k0=0
    # (which root, where round the head it comes down (degrees from the nose), which layer): top rows over side and back ones
    n=len(RT)//2; TOP=[4,0,5,1,6,2,7,3]; LOW=[8,9,10,11,13,12,14]; HANG={**{i:(80+13.4*k,1) for k,i in enumerate(TOP)},**{i:(87+14.2*k,0) for k,i in enumerate(LOW)}}
    for i in range(n):
        for h in(0,1):
            p,nn,way,s=RT[2*i+h]; az,lay=HANG[i]; az+=R.uniform(-3,3); r=R.uniform(.041,.049); a=math.radians(az); hd=V((s*math.sin(a),-math.cos(a),-.17)).normalized(); d0=(p-HC).normalized(); top=.90*r+lay*.062+R.uniform(0,.012)
            def skull(d,o):
                g=BVhead.ray_cast(HC+d*1.5,-d); return g[0]+g[1]*o
            P=[p-nn*.030,p+nn*.004]; m=9
            for j in range(1,m+1): t=j/m; d=d0.lerp(hd,t).normalized(); P.append(skull(d,lerp(r*.95,top,ss(t,0,.45))))
            q=P[-1].copy(); front=az<99; tip=R.uniform(4.80,4.98) if front else R.uniform(4.86,5.02) if az>125 else R.uniform(4.98,5.12); x0=q.x; dr=V((0,-.20 if front else .10,-1)).normalized(); left=R.uniform(.30,.42)
            for _ in range(70):
                q=q+dr*.026+V((R.gauss(0,.0025),R.gauss(0,.0025),0)); hit=False
                for _ in range(3):
                    g=BVall.find_nearest(q); v=q-g[0]; ins=v.dot(g[1])<0; dist=-v.length if ins else v.length; need=r*.88+lay*.030
                    if dist<need: q=q+(g[1]*(need-dist) if ins or v.length<1e-4 else v.normalized()*(need-dist)); hit=True
                if q.z<5.62 and abs(q.x)>.43: q.x=lerp(q.x,math.copysign(.43,q.x),.4)
                if hit and q.z<5.55: left-=.026; dr=(dr*.7+V((0,-.55 if front else .60,-1)).normalized()*.3).normalized()
                if not hit: dr=(dr*.72+V((0,0,-1))*.28).normalized()
                P.append(q.copy())
                if q.z<tip or left<0: break
            T.append((P,r))
    S=[]; UVS=[]
    for i,(P,r) in enumerate(T):
        c=np.array([p[:] for p in P])
        for _ in range(3): c[1:-1]=c[1:-1]*.5+(c[:-2]+c[2:])*.25
        L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]); K=knots(c,L); u=None; bm=bmesh.new(); uv=bm.loops.layers.uv.new("old"); rings=[]
        for j,t in enumerate(K):
            q=V([np.interp(t*L[-1],L,c[:,k]) for k in range(3)]); a,b=(V([np.interp(np.clip(t+e,0,1)*L[-1],L,c[:,k]) for k in range(3)]) for e in(-.05,.05)); d=(b-a).normalized(); u=frame(d)[0] if u is None else (u-d*u.dot(d)).normalized(); w=d.cross(u); rr=r*(.62,1.06,1.05,1.0,.94,.55)[j]*R.uniform(.95,1.05)
            rings.append([bm.verts.new(q+(u*math.cos(2*math.pi*k/sides)+w*math.sin(2*math.pi*k/sides))*rr) for k in range(sides)])
        for j in range(len(K)-1):
            for k in range(sides):
                f=bm.faces.new((rings[j][k],rings[j][(k+1)%sides],rings[j+1][(k+1)%sides],rings[j+1][k])); f.smooth=True
                for l,(a,b) in zip(f.loops,((k,j),(k+1,j),(k+1,j+1),(k,j+1))): l[uv].uv=(a/sides,K[b])
        f=bm.faces.new(rings[-1]); f.smooth=True
        for l,k in zip(f.loops,range(sides)): l[uv].uv=((k+.5)/sides,1.0)
        bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.normal_update()
        S.append((bm,L[-1],r,rings))
    print("REC locs",len(S),"length",np.round([l for _,l,_,_ in S],2)); return S
# =================================================================================================================== his own clothes, let out
def clothes(OB,B):
    for n in("Shirt","Trousers"):      # finer, so that the creases have something to stand on
        bm=bmesh.new(); bm.from_mesh(OB[n].data)
        if n=="Trousers":      # no pockets on them
            left=set(bm.verts); comps=[]
            while left:
                st=[left.pop()]; c=set(st)
                while st:
                    for e in st.pop().link_edges:
                        for w in e.verts:
                            if w in left: left.discard(w); c.add(w); st.append(w)
                comps.append(c)
            comps.sort(key=len); bmesh.ops.delete(bm,geom=[v for c in comps[:-1] if max(v.co.z for v in c)-min(v.co.z for v in c)<1.2 for v in c],context="VERTS")
        bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=1,use_grid_fill=True,smooth=.6); bm.to_mesh(OB[n].data); bm.free()
    arm=lambda p:ss(abs(p[0])-(.60+(5.0-p[2])*.10),0,.09) if p[2]<5.05 else ss(abs(p[0]),.62,.80)
    def off(p): a=arm(p); z=p[2]; return lerp(.008+.022*ss(z,3.70,3.80)*(1-ss(z,3.95,4.15)),.036*ss(z,3.86,4.05)-.040*(1-ss(z,3.80,3.95)),a)
    def amp(p):
        a=arm(p); x,y,z=p; cx=lerp(1.,.76,ss(z,4.04,5.0)); th=math.atan2(y,(abs(x)-cx)); s=1 if x>0 else 2.2; r=math.atan2(x,-(y+.045))
        near=math.exp(-((z-4.0)/.26)**2)*.015+math.exp(-((z-4.5)/.3)**2)*.007+.004; chest=(1-a)*(.0075*math.sin(5*r+5.5*z+2*math.sin(2.3*z+x*4))+.006*math.sin(15*r+1.7*math.sin(3*r)+3*z)*(1-ss(z,3.9,4.4))+.005*math.sin(11*x-9*z+2*math.sin(5*x)))*ss(z,3.7,3.8)*(1-ss(z,5.0,5.2))
        return a*near*crease(z,th,.19,s)*ss(z,3.6,3.8)*(1-ss(z,4.75,5.0))+chest
    let_out(OB["Shirt"],off,3,amp)
    def tamp(p):
        x,y,z=p; th=math.atan2(y,abs(x)-.345); return (.018*math.exp(-((z-2.0)/.28)**2)+.016*math.exp(-((z-1.62)/.16)**2)+.011*math.exp(-((z-3.0)/.2)**2)+.007)*crease(z,th,.23,1 if x>0 else 2.6)*(1-ss(z,3.2,3.45))+.006*math.sin(6*th+4*z)
    bm=bmesh.new(); bm.from_mesh(OB["Boots"].data); left=set(bm.verts)
    while left:
        st=[left.pop()]; c=set(st)
        while st:
            for e in st.pop().link_edges:
                for w in e.verts:
                    if w in left: left.discard(w); c.add(w); st.append(w)
        if len(c)<150 and min(v.co.z for v in c)>.14: print("REC boot bit",len(c)); bmesh.ops.delete(bm,geom=list(c),context="VERTS")
    bm.to_mesh(OB["Boots"].data); bm.free()
    let_out(OB["Trousers"],lambda p:.022*ss(p[2],3.45,3.1)+.026*math.exp(-((p[2]-1.80)/.26)**2)-.05*ss(p[2],1.62,1.45),2,tamp)
# =================================================================================================================== cloth as surfaces
HN=1024; SHEET=np.full((HN,HN,3),.5); SPOS=np.zeros((HN,HN,3)); SHEETS=[]
def sheet(P,us,vs,rect,skip=None,inner=None,th=.020,hi=200,name="s",wrap=False):
    """a cloth of which the mesh has the points (us x vs); inner(u,v): where it has a lining. Its fine normals go to rect (x0,y0,x1,y1) of the cloth picture"""
    x0,y0,x1,y1=rect; m=.012; U=np.linspace(0,1,hi); G=np.array([[P(u,v,True)[:] for u in U] for v in U]); du=np.gradient(G,axis=1); dv=np.gradient(G,axis=0)
    if wrap: du[:,0]=du[:,-1]=(G[:,1]-G[:,-2])/2
    n=np.cross(du,dv); n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-9); mid=G.mean((0,1)); 
    bm=bmesh.new(); uv=bm.loops.layers.uv.new("old"); mid_=bm.faces.layers.int.new("lining"); g=[[bm.verts.new(P(u,v,False)) for u in us] for v in vs]; F=[]; hold={}
    uvof=lambda u,v:(x0+m+(x1-x0-2*m)*u,y0+m+(y1-y0-2*m)*v)
    if wrap:
        for r in g: bm.verts.remove(r[-1]); r[-1]=r[0]
    for j in range(len(vs)-1):
        for i in range(len(us)-1):
            um,vm=(us[i]+us[i+1])/2,(vs[j]+vs[j+1])/2
            if skip and skip(um,vm): continue
            f=bm.faces.new((g[j][i],g[j][i+1],g[j+1][i+1],g[j+1][i])); f.smooth=True; F.append((f,[(i,j),(i+1,j),(i+1,j+1),(i,j+1)],um,vm))
            for l,(a,b) in zip(f.loops,F[-1][1]): l[uv].uv=uvof(us[a],vs[b])
    bm.normal_update(); f=F[len(F)//2]; k=1 if f[0].normal.dot(V(n[int(f[3]*(hi-1)),int(f[2]*(hi-1))]))>0 else -1
    # which way is out: away from the body's middle line
    fc=f[0].calc_center_median(); out=1 if f[0].normal.dot(V((fc.x-MID[0](fc),fc.y-MID[1](fc),0)))>0 else -1
    if out<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    n*=out*k if True else 1
    if inner:
        bm.normal_update(); low={}
        def q(v):
            if v not in low: low[v]=bm.verts.new(v.co-v.normal*th)
            return low[v]
        L=[f for f,_,u,v in F if inner(u,v)]; S=set(L); rim=[]
        for f in L:
            for l in f.loops:
                e=l.edge; nb=[x for x in e.link_faces if x in S]
                if len(nb)==1 and len([x for x in e.link_faces if x in {a[0] for a in F}])==1: rim.append((l.vert,l.link_loop_next.vert,l[uv].uv.copy(),l.link_loop_next[uv].uv.copy()))
        for f in L:
            h=bm.faces.new([q(l.vert) for l in f.loops][::-1]); h.smooth=True; h[mid_]=1
            for l,t in zip(h.loops,[l[uv].uv.copy() for l in f.loops][::-1]): l[uv].uv=t
        for a,b,ta,tb in rim:
            h=bm.faces.new((b,a,q(a),q(b))); h.smooth=True; h[mid_]=2
            for l,t in zip(h.loops,(tb,ta,ta,tb)): l[uv].uv=t
    bmesh.ops.triangulate(bm,faces=bm.faces[:],quad_method="BEAUTY"); bm.normal_update()
    X0,X1,Y0,Y1=(int(q_*HN) for q_ in(x0,x1,y0,y1)); a=np.clip(((np.arange(X0,X1)+.5)/HN-x0-m)/(x1-x0-2*m),0,1)*(hi-1); b=np.clip(((np.arange(Y0,Y1)+.5)/HN-y0-m)/(y1-y0-2*m),0,1)*(hi-1); ia,ib=np.minimum(a.astype(int),hi-2),np.minimum(b.astype(int),hi-2); fa,fb=(a-ia)[None,:,None],(b-ib)[:,None,None]
    bil=lambda G:(G[ib][:,ia]*(1-fa)+G[ib][:,ia+1]*fa)*(1-fb)+(G[ib+1][:,ia]*(1-fa)+G[ib+1][:,ia+1]*fa)*fb
    q_=bil(n); q_/=np.maximum(np.linalg.norm(q_,axis=2,keepdims=True),1e-9); SHEET[Y0:Y1,X0:X1]=q_*.5+.5; SPOS[Y0:Y1,X0:X1]=bil(G); return bm
MID=[lambda p:0,lambda p:-.045]
def tri(x): return abs((x%1)*2-1)
def fold(a,k,ph=0): x=math.radians(a)*k+ph; return math.sin(x)+.35*math.sin(2*x+1.1)      # a full side and a sharp side
class Cloak: pass
def _tmp(bm): me=bpy.data.meshes.new('_t'); bm.to_mesh(me); return me
def cloak(OB,B):
    """the pieces of the cloak: [(bmesh, kind)]. Open at the front, tied at the waist with rope, torn up the back"""
    C=Cloak(); rnd=random.Random(3); rag=[rnd.uniform(-1,1) for _ in range(400)]; ragf=lambda x:(lambda i,f:rag[i%400]*(1-f)+rag[(i+1)%400]*f)(int(x),x-int(x))
    body=np.concatenate([pts_of(OB["Trousers"],lambda p:p[2]>1.85),pts_of(OB["Shirt"],lambda p:p[2]<5.15 and abs(p[0])<.60)]); BF=C.BF=MForm(body,lambda z:(0,-.045),1.95,5.05,31,3)
    offs=([2.05,2.4,2.8,3.2,3.5,3.62,3.70,3.78,3.92,4.2,4.6,5.1],[.165,.145,.110,.085,.070,.045,.026,.045,.060,.044,.020,.012])
    def edge(z): return np.interp(z,[2.1,2.6,3.2,3.7,4.2,4.6,5.0],[27,26,23,19,25,31,33])
    def panel(u,v,hi):
        z0=4.74; a_=lerp(26,334,u); hem=2.12-.05*math.cos(math.radians(a_))+.05*math.sin(math.radians(a_*3)+1)+.085*ragf(u*27); z=lerp(z0,hem,v); e=edge(z); a=lerp(e,360-e,u); low=ss(3.7-z,.0,1.25); up=ss(z,3.70,3.95)*(1-ss(z,4.2,4.7))
        w=low*(.050*fold(a,7,.4+.25*math.sin(z*2.1))+.012*fold(a,3,1.9))+up*.010*fold(a,9,z*1.3)
        if hi: w+=(.010*math.sin(math.radians(a)*24+2.5*math.sin(math.radians(a)*3+z))*math.exp(-((z-3.70)/.32)**2)+low*.006*math.sin(math.radians(a)*17+3*z+2*math.sin(math.radians(a)*4))+.0045*math.sin(9*z+3*math.sin(math.radians(a)*5)+a*.05))*ss(abs(z-3.7),.0,.05)
        o=np.interp(z,*offs); ed=min(u,1-u); o+=.014*(1-ss(ed,0,.03))*low; back=ss(1-abs(a-180)/9,0,1)*low*.0
        p=BF.P(a,z,o+w-back); p.x=max(min(p.x,.815),-.815); return p
    vent=.5; us=[0,.035,.075]+[.075+(vent-.012-.075)*k/10 for k in range(1,11)]; us=us+[1-u for u in us[::-1]]; vs=[0,.20,.345,.40,.425,.455,.52,.65,.82,1.0]
    C.zs=[lerp(4.74,2.30,v) for v in vs]; C.panel=sheet(panel,us,vs,(0,0,1,.5),skip=lambda u,v:abs(u-.5)<.011 and v>.62,inner=lambda u,v:v>.45,hi=230)
    # ---- the mantle over the shoulders: to the middle of the upper arms
    al=pts_of(OB["Shirt"],lambda p:p[2]>4.15); MF=C.MF=MForm(al,lambda z:(0,-.02),4.20,5.42,26,2)
    ov=bmesh.new(); ov.from_mesh(OB["Shirt"].data); ov.from_mesh(_tmp(C.panel)); OV=BVHTree.FromBMesh(ov); ov.free()
    def over(p,need,OV=OV):      # nothing under it may show through it
        for _ in range(4):
            q,n,_i,d=OV.find_nearest(p); v=p-q
            if v.dot(n)<0 or d<need: p=q+n*need
            else: break
        return p
    def mant(u,v,hi):
        a=lerp(lerp(20,30,v),360-lerp(20,30,v),u); r=math.radians(a); hem=4.42+.13*abs(math.sin(r))**2-.10*max(-math.cos(r),0)+.035*math.sin(5*r+1)+.040*ragf(u*25+100); z=lerp(5.375,hem,v**1.25); k=ss(v,.25,1); w=k*(.016*fold(a,8,.9+z*.6)+.008*fold(a,3,z*2))
        if hi: w+=.007*math.sin(17*r+6*z+2*math.sin(3*r))*ss(v,.1,.5)+.005*math.sin(11*z+4*math.sin(4*r))
        p=MF.P(a,z,.034+.022*k+w); n=1-ss(v,0,.18); p=V((p.x*(1-.34*n*abs(math.sin(r))),p.y*(1-.10*n),p.z+.035*n)); return over(p,.044) if not hi else p      # (in under the hood, up to the neck)
    mu=[k/24 for k in range(25)]; C.mantle=sheet(mant,mu,[0,.18,.36,.56,.78,1],(0,.5,1,.76),inner=lambda u,v:v>.75,hi=200)
    # ---- the hood, down on his back
    ov=bmesh.new(); ov.from_mesh(_tmp(C.mantle)); OM=BVHTree.FromBMesh(ov); ov.free()
    def hood(u,v,hi):
        a=lerp(22,338,u); r=math.radians(a); bk=max(-math.cos(r),0)**1.3; f=max(math.cos(r),0)**1.5; sd=abs(math.sin(r))
        R=np.interp(v,[0,.18,.38,.62,.84,1],[.262,.300,.358+.020*bk,.410+.050*bk,.415+.050*bk,.365+.045*bk]); Z=np.interp(v,[0,.18,.38,.62,.84,1],[5.33,5.455+.015*bk,5.435,5.31-.09*bk,5.19-.22*bk,5.15-.25*bk])
        Z+=-.115*f*(.5+v)+.012*math.sin(3*r+1); R+=.012*math.sin(5*r+2+3*v)*ss(v,.2,.5)
        if hi: w=.010*math.sin(9*r*.6+13*v+2*math.sin(2*r))+.007*math.sin(21*v+5*math.sin(3*r)+r*4); R+=w*ss(v,.15,.35); Z+=w*.5
        p=V((math.sin(r)*R,-.025-math.cos(r)*R*(1.04+.02*bk),Z)); return over(p,.045,OM) if not hi and v>.5 else p
    C.hood=sheet(hood,[k/18 for k in range(19)],[0,.18,.38,.62,.84,1],(0,.76,.6,1),hi=160); C.hoodf,C.mantf,C.panelf=hood,mant,panel
    return C
# =================================================================================================================== rope, wraps, bag, straps
def bmtube(P,r,n=5,closed=False,uvk=1.):
    """a rope along P: uv "old" goes round it and along it, in studs, for its strands"""
    bm=bmesh.new(); uv=bm.loops.layers.uv.new("old"); P=[V(p) for p in P]; m=len(P); u=None; R=[]; L=[0]
    for i in range(1,m+(1 if closed else 0)): L.append(L[-1]+(P[i%m]-P[i-1]).length)
    for i in range(m):
        a,b=(P[(i-1)%m],P[(i+1)%m]) if closed else (P[max(i-1,0)],P[min(i+1,m-1)]); d=(b-a).normalized(); u=frame(d)[0] if u is None else (u-d*u.dot(d)).normalized(); w=d.cross(u); rr=r(i) if callable(r) else r
        R.append([bm.verts.new(P[i]+(u*math.cos(2*math.pi*k/n)+w*math.sin(2*math.pi*k/n))*rr) for k in range(n)])
    for i in range(m if closed else m-1):
        for k in range(n):
            f=bm.faces.new((R[i][k],R[i][(k+1)%n],R[(i+1)%m][(k+1)%n],R[(i+1)%m][k])); f.smooth=True
            for l,(a,b) in zip(f.loops,((k,i),(k+1,i),(k+1,i+1),(k,i+1))): l[uv].uv=(a/n,L[b]*uvk)
    if not closed:
        for q,i in((R[0][::-1],0),(R[-1],m-1)):
            f=bm.faces.new(q); f.smooth=True
            for l in f.loops: l[uv].uv=(.5,L[i]*uvk)
    bmesh.ops.triangulate(bm,faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); return bm
def ribbon(P,N,w,t,bone,mat,sink=.03):
    S=[]; n=len(P)
    for i in range(n): d=(P[min(i+1,n-1)]-P[max(i-1,0)]).normalized(); q=(N[i]-d*N[i].dot(d)).normalized(); s=d.cross(q)*w/2; S.append([P[i]-s-q*sink,P[i]-s*.94+q*t,P[i]+s*.94+q*t,P[i]+s-q*sink])
    return loft(S,bone,mat,caps=(1,1))
def gear(OB,B,C):
    """what is tied on. -> [(bmesh, how it moves, material, mesh)]"""
    out=[]; BF=C.BF; bs=bmesh.new(); bs.from_mesh(OB["Shirt"].data); BV=BVHTree.FromBMesh(bs); bs.free()
    # rope round the waist, twice round, crossing at the knot
    for j,(dz,k) in enumerate(((.022,1),(-.022,-1))): out.append((bmtube([BF.P(360*i/22,3.705+dz+.010*math.sin(math.radians(360*i/22)*2+j),.052+.004*k) for i in range(22)],.0235,4,True),"waist","Rope","Cloak"))
    k=BF.P(9,3.70,.088)
    out.append((bmtube([k+V((-.055,.006,.012)),k+V((-.02,-.022,.02)),k+V((.03,-.020,-.012)),k+V((.058,.006,-.004))],lambda i:(.018,.036,.036,.018)[i],5),"waist","Rope","Cloak"))
    for x,L_,s in((-.030,.50,-1),(.030,.62,1)): out.append((bmtube([k+V((x*.4,-.006,-.01)),k+V((x+s*.012,-.020,-.12)),k+V((x+s*.030,-.026,-L_*.6)),k+V((x+s*.022,-.020,-L_+.05)),k+V((x+s*.024,-.020,-L_))],lambda i:(.021,.021,.020,.029,.020)[i],4),"tail","Rope","Cloak"))
    # the tie at the collar bones
    a,b=C.mantf(0,.16,False),C.mantf(1,.16,False); out.append((bmtube([a+V((.03,.0,.0)),a+V((-.03,-.030,-.012)),V((0,min(a.y,b.y)-.040,a.z-.045)),b+V((.03,-.030,-.012)),b+V((-.03,0,0))],.0125,4),"spine_03","Rope","Cloak"))
    # an old webbing strap over the chest and the bag's own
    def across(x0,z0,x1,z1,w,mat,n=7,o=.006):
        P,N=[],[]
        for i in range(n):
            t=i/(n-1); h=BV.ray_cast(V((lerp(x0,x1,t),-2,lerp(z0,z1,t))),V((0,1,0))); P.append(h[0]+h[1]*o); N.append(h[1])
        for _ in range(1): P=[P[0]]+[V((P[i].x,min(P[i].y,(P[i-1].y+P[i+1].y)/2),P[i].z)) for i in range(1,n-1)]+[P[-1]]
        ribbon(P,N,w,.013,"shirt",mat); return P,N
    P,N=across(.36,5.00,-.36,3.80,.085,"Web"); q,n=P[3],N[3]; box(q+n*.020,(.100,.014,.050),"shirt","Steel",rot=(0,math.degrees(math.atan2(1.2,.72))-90,0),ch=0); 
    across(-.30,5.02,.33,3.80,.045,"Strap",o=.016)
    # a small cloth bag at his left hip, a belt pouch at his right
    def bag(a,z,w,h,d,mat):
        c=BF.P(a,z,.085); r=math.radians(a); n=V((math.sin(r),-math.cos(r),0)); s=V((math.cos(r),math.sin(r),0)); S=[]; N_=8
        for zz,kw,kd in((h*.50,.42,.30),(h*.34,.62,.55),(h*.10,.92,.92),(-h*.25,1.05,1.05),(-h*.44,.86,.80),(-h*.50,.45,.40)): S.append([c+n*d*.55+s*(w/2*kw*math.cos(2*math.pi*(i+.5)/N_))+n*(d/2*kd*math.sin(2*math.pi*(i+.5)/N_))+V((0,0,zz+.010*math.sin(i*2.1+zz*20))) for i in range(N_)])
        bm=loft(S,"hip",mat); smooth(bm,2)
        P_=[c+n*(d*.55+.02)+V((0,0,h*.42)),c+n*(d*.35)+V((0,0,h*.62)),BF.P(a,3.70,.10)]; ribbon(P_,[n]*3,.035,.006,"hip","Strap",.01); return c
    bag(52,3.33,.27,.34,.15,"Bag"); a=-47; r=math.radians(a); c=BF.P(a,3.47,.075); n=V((math.sin(r),-math.cos(r),0)); box(c+n*.045,(.20,.090,.22),"hip","Pouch",rot=(0,0,a),ch=0,taper=(.94,.92)); box(c+n*.050+V((0,0,.070)),(.21,.098,.095),"hip","Pouch",rot=(0,0,a),ch=0); box(c+n*.103+V((0,0,.022)),(.050,.012,.035),"hip","Steel",rot=(0,0,a),ch=0); box(c+n*.02+V((0,0,.15)),(.07,.03,.14),"hip","Web",rot=(0,0,a),ch=0)
    return out
def wraps(OB,B):
    """strips of cloth wound round the forearms and the shins: [(bmesh, bone, mesh)]"""
    def sel(o,names,lo=.5):
        gi={OB[o].vertex_groups[n].index for n in names if n in OB[o].vertex_groups}; w=np.array([sum(g.weight for g in v.groups if g.group in gi) for v in OB[o].data.vertices]); c=np.array([v.co[:] for v in OB[o].data.vertices]); return c[w>lo]
    line=lambda b:(lambda z:(lambda a,c:(lambda t:(a.x+(c.x-a.x)*t,a.y+(c.y-a.y)*t))((z-a.z)/(c.z-a.z)))(*B[b])); out=[]
    F1=MForm(sel("Shirt",["lowerarm_l","lowerarm_twist_01_l"],.6),line("lowerarm_l"),3.22,3.98,12,2); F2=MForm(np.concatenate([sel("Trousers",["calf_l"],.6),sel("Boots",["calf_l"],.8)]),lambda z:(.355,.035),.72,1.72,14,2)
    def wind(F,z0,z1,N,t,o0,rect,us,vs,low):
        def P(u,v,hi):
            a=360*u; z=lerp(z1,z0,v); x=v*N; s=x%1 if v<.999 else 1; o=o0+t*ss(s,0,.10)*(1-.75*s)-.3*t-(.045*ss(v,.88,1) if low else 0)
            if hi: o+=.0035*math.sin(2*math.pi*u*9+x*7)+.003*math.sin(2*math.pi*u*17+x*3.1)
            return F.P(a,z+(.016*math.sin(2*math.pi*u+1+x//1*1.3))*ss(v,0,.1)*ss(1-v,0,.1),o)
        MID[0]=lambda p,F=F:F.base(0,p.z).x*0+(F.base(90,p.z).x+F.base(270,p.z).x)/2; bm=sheet(P,us,vs,rect,hi=170,wrap=True); MID[0]=lambda p:0; return bm
    out.append((wind(F1,3.235,3.90,4,.030,.012,(.6,.76,1,.88),[k/11 for k in range(12)],[0,.027,.24,.277,.49,.527,.74,.777,1],False),"lowerarm_l","Shirt")); out.append((wind(F2,.97,1.60,4,.034,.004,(.6,.88,1,1),[k/10 for k in range(11)],[0,.027,.24,.277,.49,.527,.74,.777,1],True),"calf_l","Trousers")); return out
