"""Stage 2b: military uniform. Reads work/rigged.blend, writes work/dressed.blend with every covered part of the body deleted."""
import sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, bmesh, numpy as np, cfg
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=H+f"/work/rigged{cfg.T}.blend"); src=bpy.data.objects["PlayerBase_Body"]; ao=bpy.data.objects["Armature"]; col=bpy.data.collections["PlayerBase"]
G=[g.name for g in src.vertex_groups]; gi={n:i for i,n in enumerate(G)}; me0=src.data
P0=np.array([v.co[:] for v in me0.vertices]); W0=np.zeros((len(P0),len(G)))
for v in me0.vertices:
    for g in v.groups: W0[v.index,g.group]=g.weight
T0=[]; [T0.extend([(p.vertices[0],p.vertices[1],p.vertices[2]),(p.vertices[0],p.vertices[2],p.vertices[3])]) for p in me0.polygons]
BV=BVHTree.FromPolygons([Vector(p) for p in P0],T0); B=ao.data.bones; head=lambda b:B[b].head_local.copy(); tl=lambda b:B[b].tail_local.copy()
armg=[i for i,n in enumerate(G) if n.startswith(("upperarm","lowerarm","hand","thumb","index","middle","ring","pinky"))]
def mat(n,c,r):
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r; m.diffuse_color=(*[x**(1/2.2) for x in c],1); return m
SKIN=src.data.materials[0]; SKIN.name="M_Skin_Neutral"; SKIN.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.45,.30,.22,1); SKIN.diffuse_color=(.70,.58,.50,1)
SHIRT,PANTS=mat("M_Uniform_Shirt",(.095,.105,.062),.85),mat("M_Uniform_Trousers",(.135,.120,.078),.88); LEATHER,SOLE,METAL=mat("M_Boots",(.030,.024,.019),.55),mat("M_Sole",(.012,.012,.012),.8),mat("M_Buckle",(.10,.10,.095),.45)
def start():
    bm=bmesh.new(); bm.from_mesh(me0); return bm
def armw(v,L): d=v[L]; return sum(d.get(i,0) for i in armg)
def cut(bm,faces,co,no,kill=True):
    g=set(faces); [g.update(f.verts) for f in faces]; [g.update(f.edges) for f in faces]
    r=bmesh.ops.bisect_plane(bm,geom=list(g),dist=2.5e-3,plane_co=co,plane_no=no,use_snap_center=True,clear_outer=kill); return r
def kill(bm,faces): bmesh.ops.delete(bm,geom=list(faces),context="FACES")
NC,NN=Vector((0,-.03,1.520)),Vector((0,-.36,1)).normalized()
def wrist(s,t): a,b=head("lowerarm"+s),tl("lowerarm"+s); return a.lerp(b,t),(b-a).normalized()
sideof=lambda f,s:(f.calc_center_median().x>0)==(s=="_l")
WB,WT=1.022,1.062   # belt
# ---------------------------------------------------------------- shaping
def fold(p):
    d=0
    for s in ("_l","_r"):
        for b,amp,lam,w in(("lowerarm",.0045,.052,.085),("calf",.0042,.085,.10),("thigh",.0035,.10,.09)):
            h=head(b+s); ax=(tl(b+s)-h).normalized(); r=p-h; t=r.dot(ax); q=r-ax*t
            if q.length>.16 or abs(t)>.3 or (b=="thigh" and t<-.02): continue
            th=math.atan2(q.dot(B[b+s].matrix_local.col[2].to_3d()),q.dot(B[b+s].matrix_local.col[0].to_3d()))
            d+=amp*math.sin(2*math.pi*t/lam+2.7*math.sin(th+.6)+(.8 if s=="_r" else 0))*math.exp(-(t/w)**2)*(.45+.55*math.sin(th*1.0+(2.2 if b=='calf' else .4)))
    if abs(p.x)<.2 and 1.06<p.z<1.35 and p.y<.2:
        th=math.atan2(p.x,-p.y); d+=.0045*math.sin(9*th+22*(p.z-1.06)+1.1*math.sin(3*th))*math.exp(-((p.z-1.10)/.09)**2)
    return d
def shape(bm,off,its,folds=True):
    bm.normal_update(); vs=list(bm.verts); bnd={v for v in vs if any(e.is_boundary for e in v.link_edges)}
    for v in vs: v.co=v.co+v.normal*off(v.co)
    def push(k=1.):
        for v in vs:
            loc,n,_,d=BV.find_nearest(v.co); o=off(v.co); h=(v.co-loc).dot(n)
            if h<o: v.co+=n*(o-h)*k
    for r in range(its):
        new={}
        for v in vs:
            nb=[e.other_vert(v).co for e in v.link_edges if (v not in bnd or e.is_boundary)]
            a=sum(nb,Vector())/len(nb); new[v]=v.co.lerp(a,.5)
        for v,c in new.items(): v.co=c
        if r%3==2: push(.7)
    push(); bm.normal_update()
    if folds:
        for v in vs: 
            if v not in bnd: v.co+=v.normal*fold(v.co)
    for v in vs:
        if v.co.z<.80 and abs(v.co.x)<.004 and v not in bnd: pass
def rim(bm,sel,depth=.012,ax=None):
    """turn the hem inwards so it has real thickness"""
    es=[e for e in bm.edges if e.is_boundary and all(sel(v.co) for v in e.verts)]
    r=bmesh.ops.extrude_edge_only(bm,edges=es); nv=[g for g in r["geom"] if isinstance(g,bmesh.types.BMVert)]
    for v in nv:
        loc,n,_,d=BV.find_nearest(v.co); v.co=loc+n*.0008+(ax(v.co) if ax else Vector())*depth
def band(bm,fs,amt):
    vs={v for f in fs for v in f.verts}; bm.normal_update(); mv=[(v,v.normal.copy()) for v in vs]
    for v,n in mv: v.co+=n*amt
def finish(bm,name,mats,smooth_uv=False):
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); me=bpy.data.meshes.new(name); 
    for f in bm.faces: f.smooth=True
    bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name,me); col.objects.link(o)
    for m in mats: me.materials.append(m)
    return o
def bind(o,W):
    W=W.copy(); W[W<.004]=0; q=np.argsort(-W,axis=1)
    for r in range(len(W)): W[r,q[r,4:]]=0
    W/=W.sum(1,keepdims=True); o.vertex_groups.clear()
    for j,n in enumerate(G):
        g=o.vertex_groups.new(name=n)
        for i in np.where(W[:,j]>0)[0]: g.add([int(i)],float(W[i,j]),"REPLACE")
    o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
def layerW(o):
    W=np.zeros((len(o.data.vertices),len(G)))
    for v in o.data.vertices:
        for g in v.groups: W[v.index,g.group]=g.weight
    return W
def nearW(co):
    W=np.zeros((len(co),len(G)))
    for i,c in enumerate(co):
        loc,n,f,d=BV.find_nearest(Vector(c)); t=T0[f]; a,b,c3=[Vector(P0[k]) for k in t]
        v0,v1,v2=b-a,c3-a,loc-a; d00,d01,d11,d20,d21=v0.dot(v0),v0.dot(v1),v1.dot(v1),v2.dot(v0),v2.dot(v1); D=d00*d11-d01*d01 or 1
        v=(d11*d20-d01*d21)/D; w=(d00*d21-d01*d20)/D; W[i]=max(1-v-w,0)*W0[t[0]]+max(v,0)*W0[t[1]]+max(w,0)*W0[t[2]]
    return W/np.maximum(W.sum(1,keepdims=True),1e-9)
def relaxW(o,W,it):
    nb=[[] for _ in o.data.vertices]
    for e in o.data.edges: a,b=e.vertices; nb[a].append(b); nb[b].append(a)
    for _ in range(it): W=.5*W+.5*np.array([W[n].mean(0) if n else W[i] for i,n in enumerate(nb)])
    return W
ss=lambda x,a,b:(lambda t:t*t*(3-2*t))(min(max((x-a)/(b-a),0),1))
# ---------------------------------------------------------------- shirt
bm=start(); L=bm.verts.layers.deform.active
cut(bm,[f for f in bm.faces if all(v.co.z>1.42 and abs(v.co.x)<.125 for v in f.verts)],NC,NN)
for s in("_l","_r"):
    c,n=wrist(s,.88); cut(bm,[f for f in bm.faces if sideof(f,s) and sum(armw(v,L) for v in f.verts)>3.2],c,n)
    c2,_=wrist(s,.72); cut(bm,[f for f in bm.faces if sideof(f,s) and sum(armw(v,L) for v in f.verts)>3.2],c2,n,False)
cut(bm,[f for f in bm.faces if sum(armw(v,L) for v in f.verts)<3.2],Vector((0,0,WB)),Vector((0,0,-1)))
NC2=NC-NN*.022; cut(bm,[f for f in bm.faces if all(v.co.z>1.42 and abs(v.co.x)<.14 for v in f.verts)],NC2,NN,False)
def so(p):
    o=.013+.010*ss(p.z,WT,1.10)*(1-ss(p.z,1.13,1.30)) if abs(p.x)<.24 else .013
    if p.z<WT+.004 and abs(p.x)<.24: o=.006
    if (p-NC).dot(NN)>-.05 and abs(p.x)<.12: o=.007
    for s in("_l","_r"):
        c,n=wrist(s,.80); r=(p-c)
        if r.length<.07: o=min(o,.008)
    return o
shape(bm,so,16)
def drape():                            # cloth hangs across the chest instead of following it
    for ax,amt,wd in((0,.9,.010),(2,.65,.014)):
        fv=[v for v in bm.verts if v.co.y<-.01 and abs(v.co.x)<.17 and 1.07<v.co.z<1.44]; A=np.array([v.co[:] for v in fv]); o=2-ax; Y=A[:,1].copy()
        for i,p in enumerate(A):
            m=np.abs(A[:,o]-p[o])<wd; q=A[m]; l=q[q[:,ax]<=p[ax]+1e-6]; r=q[q[:,ax]>=p[ax]-1e-6]; d=(r[:,ax][None]-l[:,ax][:,None]); t=np.where(d>1e-5,(p[ax]-l[:,ax][:,None])/np.maximum(d,1e-5),0)
            y=(l[:,1][:,None]*(1-t)+r[:,1][None]*t).min(); w=ss(p[2],1.07,1.14)*(1-ss(p[2],1.38,1.44))*(1-ss(abs(p[0]),.13,.17)); Y[i]=p[1]+(min(y,p[1])-p[1])*w*amt
        for v,y in zip(fv,Y): v.co.y=y
if cfg.F: drape(); shape(bm,lambda p:0,5,False)
def cuff(f):
    p=f.calc_center_median()
    if p.z>1.4 and abs(p.x)<.13: return (p-NC2).dot(NN)>0
    for s in("_l","_r"):
        c,n=wrist(s,.72)
        if (p-c).length<.12 and (p-c).dot(n)>0: return True
    return False
band(bm,[f for f in bm.faces if cuff(f)],.0028)
rim(bm,lambda p:p.z>1.03 and not(p.z<1.04 and abs(p.x)<.25),.004,lambda p:-NN if p.z>1.4 else -wrist("_l" if p.x>0 else "_r",.5)[1])
sh=finish(bm,"PlayerBase_Shirt",[SHIRT])
# ---------------------------------------------------------------- trousers
bm=start(); L=bm.verts.layers.deform.active; kill(bm,[f for f in bm.faces if sum(armw(v,L) for v in f.verts)>2 and abs(f.calc_center_median().x)>.2])
PB=.225; cut(bm,bm.faces[:],Vector((0,0,WT-.012)),Vector((0,0,1))); cut(bm,bm.faces[:],Vector((0,0,PB)),Vector((0,0,-1)))
def po(p):
    o=.021+.012*ss(p.z,.275,.33)*(1-ss(p.z,.36,.52)); o=o if not(.52<p.z<.86) else .008+(o-.008)*ss(abs(p.x),.01,.07); o*=1-.75*(1-ss(p.z,.286,.304)); return .007 if p.z>WB-.004 else o
shape(bm,po,40,False)
def loose():                            # hang like cloth instead of following the muscles
    vs=[v for v in bm.verts if .288<v.co.z<1.03]
    for v in vs:
        z=v.co.z
        if z<.84:
            s=1 if v.co.x>0 else -1; b="_l" if s>0 else "_r"; a=head("thigh"+b) if z>.533 else head("calf"+b); e=tl("thigh"+b) if z>.533 else tl("calf"+b); c=a.lerp(e,(a.z-z)/(a.z-e.z)); c.y+=.006
            d=Vector((v.co.x-c.x,v.co.y-c.y,0)); q=d.length; R=float(np.interp(z,[.288,.31,.36,.45,.53,.62,.75,.84],[.066,.082,.090,.087,.087,.094,.106,.112])); k=1-ss(z,.76,.84)
            lim=(abs(c.x)-.006)/max(-d.x*s/q,1e-6) if d.x*s<0 else 9; v.co+=d/q*((min(max(R,q*.35+R*.65),lim)-q)*k) if q<R or q>R else Vector()
    for lo,hi,sg,dep in((.80,1.02,1,.010),(.80,1.02,-1,.007)):
        for v in vs:
            z=v.co.z
            if lo<z<hi and abs(v.co.x)<.10:
                ext=max(((w.co.y*sg) for w in vs if abs(w.co.z-z)<.016),default=0); w=ss(z,lo,lo+.07)*(1-ss(abs(v.co.x),.05,.10))
                if v.co.y*sg>.01: v.co.y+=((ext-dep*(1-abs(v.co.x)/.10))*sg-v.co.y)*w*.9
for _ in range(3): loose(); shape(bm,lambda p:0 if p.z>.31 else 0,3,False)
shape(bm,lambda p:0,4,True)
for v in bm.verts:                      # keep the two legs apart below the crotch
    if v.co.z<.80: 
        s=1 if v[L].get(gi["thigh_l"],0)+v[L].get(gi["calf_l"],0)>v[L].get(gi["thigh_r"],0)+v[L].get(gi["calf_r"],0) else -1
        if v.co.x*s<.004: v.co.x=.004*s
bm.normal_update()
PBV=BVHTree.FromBMesh(bm)
for s in(1,-1):                         # cargo pocket, then its flap on top
    b="thigh"+("_l" if s>0 else "_r"); hi,lo=head(b),tl(b)
    for a0,a1,z0,z1,h,na,nz in((-42,36,.600,.765,.015,6,7),(-46,40,.722,.778,.0205,6,3)):
        g={}
        for i in range(na+1):
            for k in range(nz+1):
                z=z0+(z1-z0)*k/nz; a=math.radians(a0+(a1-a0)*i/na); c=hi.lerp(lo,(hi.z-z)/(hi.z-lo.z)); d=Vector((math.cos(a)*s,-math.sin(a),0)); loc,n,_,_=PBV.ray_cast(c+d*.3,-d)
                edge=i in(0,na) or k in(0,nz); g[i,k]=(loc,d,edge)
        vv={k:bm.verts.new(l+d*(h-(.004 if e else 0))) for k,(l,d,e) in g.items()}; ringk=[(i,0) for i in range(na)]+[(na,k) for k in range(nz)]+[(i,nz) for i in range(na,0,-1)]+[(0,k) for k in range(nz,0,-1)]
        und=[bm.verts.new(g[k][0]-g[k][1]*.004) for k in ringk]
        for i in range(na):
            for k in range(nz): bm.faces.new((vv[i,k],vv[i+1,k],vv[i+1,k+1],vv[i,k+1]))
        for q in range(len(ringk)): q2=(q+1)%len(ringk); bm.faces.new((vv[ringk[q]],vv[ringk[q2]],und[q2],und[q]))
pa=finish(bm,"PlayerBase_Trousers",[PANTS])
# ---------------------------------------------------------------- lofts: belt and boots
def hull2(pts):
    pts=sorted(set((round(x,6),round(y,6)) for x,y in pts)); cr=lambda o,a,b:(a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    def half(ps):
        h=[]
        for p in ps:
            while len(h)>1 and cr(h[-2],h[-1],p)<=0: h.pop()
            h.append(p)
        return h[:-1]
    return half(pts)+half(pts[::-1])
def rad(h,th):
    dx,dy=math.cos(th),math.sin(th); best=0
    for i in range(len(h)):
        (x1,y1),(x2,y2)=h[i],h[(i+1)%len(h)]; ex,ey=x2-x1,y2-y1; D=dx*ey-dy*ex
        if abs(D)<1e-12: continue
        t=(x1*ey-y1*ex)/D; u=(x1*dy-y1*dx)/D
        if t>0 and -1e-6<=u<=1+1e-6: best=max(best,t)
    return best
def build(name,V,F,M,mats):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V],[],F); 
    for p,m in zip(me.polygons,M): p.material_index=m; p.use_smooth=True
    for m in mats: me.materials.append(m)
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.dissolve_degenerate(bm,dist=2e-5,edges=bm.edges[:]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); col.objects.link(o); return o
pts=[v.co for o in(sh,pa) for v in o.data.vertices if WB-.012<v.co.z<WT+.004 and abs(v.co.x)<.25]; cy=(min(p.y for p in pts)+max(p.y for p in pts))/2
h=hull2([(p.x,p.y-cy) for p in pts]); K=40; V=[];F=[];M=[]
for z,o in((WB,-.004),(WB,.0055),(WB+.004,.0075),(WT-.004,.0075),(WT,.0055),(WT,-.004)):
    for k in range(K): t=2*math.pi*k/K; r=rad(h,t)+o; V.append(Vector((r*math.cos(t),cy+r*math.sin(t),z)))
for j in range(6):
    for k in range(K): a,b=j*K+k,j*K+(k+1)%K; j2=(j+1)%6; F.append((a,b,j2*K+(k+1)%K,j2*K+k)); M.append(0)
def box(c,ax,V,F,M,m):
    n=len(V)
    for sx in(-1,1):
        for sy in(-1,1):
            for sz in(-1,1): V.append(c+ax[0]*sx+ax[1]*sy+ax[2]*sz)
    for f in((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)): F.append(tuple(n+i for i in f)); M.append(m)
yf=cy-rad(h,-math.pi/2); box(Vector((0,yf-.010,(WB+WT)/2)),(Vector((.026,0,0)),Vector((0,.004,0)),Vector((0,0,.023))),V,F,M,1); box(Vector((0,yf-.0145,(WB+WT)/2)),(Vector((.017,0,0)),Vector((0,.0015,0)),Vector((0,0,.014))),V,F,M,1)
be=build("PlayerBase_Belt",V,F,M,[LEATHER,METAL])
V=[];F=[];M=[]; K=24; ED=np.array([e.vertices[:] for e in me0.edges])
for s in("_l","_r"):
    sg=1 if s=="_l" else -1; leg=[Vector(p) for p,w in zip(P0,W0) if p[2]<.36 and p[0]*sg>0]; ank,ball=head("foot"+s),head("ball"+s); f=(ball-ank); f.z=0; f.normalize(); up=Vector((0,0,1)); lat=f.cross(up)
    Q=ank+f*.052; Q.z=.105; rings=[]
    sta=[("s",z) for z in(.285,.268,.24,.21,.18,.155,.13)]+[("a",a) for a in(15,32,50,70)]+[("f",d) for d in(0,.022,.045,.068,.088,.106)]
    tip=max((p-Q).dot(f) for p in leg)
    for kind,x in sta:
        if kind=="s": n,b,c0=-up,f,Vector((Q.x,Q.y,x))
        elif kind=="a": a=math.radians(x); n=(-up*math.cos(a)+f*math.sin(a)).normalized(); b=(f*math.cos(a)+up*math.sin(a)).normalized(); c0=Q
        else: n,b,c0=f,up,Q+f*(x*(tip-.016)/.106)
        d=(P0-np.array(c0))@np.array(n); e=ED[(d[ED[:,0]]*d[ED[:,1]]<=0)&(P0[ED[:,0],0]*sg>0)&(P0[ED[:,0],2]<.45)]
        k=(d[e[:,0]]/(d[e[:,0]]-d[e[:,1]]+1e-12))[:,None]; pl=[Vector(p) for p in P0[e[:,0]]*(1-k)+P0[e[:,1]]*k]
        uv=[((p-c0).dot(b),(p-c0).dot(lat)) for p in pl]; mu=(min(u for u,_ in uv)+max(u for u,_ in uv))/2; mv=(min(v for _,v in uv)+max(v for _,v in uv))/2
        h=hull2([(u-mu,v-mv) for u,v in uv]); c=c0+b*mu+lat*mv; R=[]
        for k in range(K):
            t=2*math.pi*k/K; o=.013 if kind=="s" else .011; r=rad(h,t)+o
            if kind=="s" and x>.25: r+=.003
            p=c+(b*math.cos(t)+lat*math.sin(t))*r
            if kind=="f": p.z+=.030*max(math.cos(t),0)*ss(x,.02,.09)
            p.z=max(p.z,.016); R.append(p)
        rings.append(R)
    for _ in range(2):                   # ease the joins between the rings
        rings=[rings[0],rings[1]]+[[(rings[i-1][k]+rings[i][k]*2+rings[i+1][k])/4 for k in range(K)] for i in range(2,len(rings)-1)]+[rings[-1]]
    last=rings[-1]; cc=sum(last,Vector())/K
    for q,fw in((.86,.010),(.55,.019)): rings.append([(lambda p:Vector((p.x,p.y,max(p.z,.016))))(cc+(p-cc)*q+f*fw) for p in last])
    for k,p in enumerate(rings[-1]): p.z-=.003*max(-math.cos(2*math.pi*k/K),0)**2
    inner=[(lambda c:[c+(p-c)*.88 for p in rings[0]])(sum(rings[0],Vector())/K)]; inner.append([p-up*.03 for p in inner[0]])
    allr=[inner[1],inner[0]]+rings; n0=len(V)
    for R in allr: V+=R
    for j in range(len(allr)-1):
        for k in range(K): a,b=n0+j*K+k,n0+j*K+(k+1)%K; F.append((a,b,b+K,a+K)); M.append(0)
    e=n0+(len(allr)-1)*K
    for k in range(K//2-1): F.append((e+k if k else e,e+k+1,e+(K-k-2)%K if k+1<K//2 else e,e+(K-k-1)%K)); M.append(0)
    # sole: a closed slab a little wider than the boot
    low=[p for R in rings for p in R if p.z<.045]; lc=sum(low,Vector())/len(low); hh=hull2([((p-lc).dot(f),(p-lc).dot(lat)) for p in low]); N=32; ns=len(V)
    for z,o in((.0,.001),(.004,.0045),(.021,.0045),(.026,.001)):
        for k in range(N): t=2*math.pi*k/N; r=(rad(hh,t)+o)*(1+.03*abs(math.cos(t))**8); p=lc+(f*math.cos(t)+lat*math.sin(t))*r; V.append(Vector((p.x,p.y,z)))
    for j in range(3):
        for k in range(N): a,b=ns+j*N+k,ns+j*N+(k+1)%N; F.append((a,b,b+N,a+N)); M.append(1)
    for base in(ns,ns+3*N):
        for k in range(N//2-1): F.append((base+k,base+k+1,base+N-k-2,base+N-k-1) if k else (base,base+1,base+N-2,base+N-1)); M.append(1)
    for i in range(1,12):                # laces
        if i<=5:
            a,b=rings[i][-2],rings[i][2]; mid=rings[i][0]; nx=(b-a).normalized(); dn=(rings[i+1][0]-rings[i-1][0]).normalized(); no=nx.cross(dn); no=no if no.dot(mid-sum(rings[i],Vector())/K)>0 else -no
            for x,y in((a,mid),(mid,b)):
                d=(y-x)/2; nn=d.normalized().cross(dn).normalized(); nn=nn if nn.dot(no)>0 else -nn; box((x+y)/2+nn*.0015,(d*1.04,dn*.0032,nn*.0022),V,F,M,1)
bo=build("PlayerBase_Boots",V,F,M,[LEATHER,SOLE])
# ---------------------------------------------------------------- body: only what still shows
bm=start(); L=bm.verts.layers.deform.active
hd=[f for f in bm.faces if all(v.co.z>1.40 and abs(v.co.x)<.125 for v in f.verts)]; hands={s:[f for f in bm.faces if sideof(f,s) and sum(armw(v,L) for v in f.verts)>3.2] for s in("_l","_r")}
keep=set(hd)|set(hands["_l"])|set(hands["_r"]); kill(bm,[f for f in bm.faces if f not in keep])
cut(bm,[f for f in bm.faces if f.calc_center_median().z>1.40 and abs(f.calc_center_median().x)<.125],NC-NN*.016,-NN)
for s in("_l","_r"): c,n=wrist(s,.80); cut(bm,[f for f in bm.faces if sideof(f,s) and abs(f.calc_center_median().x)>.15],c,-n)
body=finish(bm,"PlayerBase_HeadHands",[SKIN])
for o in(sh,pa):
    w=layerW(o); z=np.where(w.sum(1)<.5)[0]
    if len(z): w[z]=nearW([o.data.vertices[i].co for i in z])
    w=relaxW(o,w,3); k=np.array([(1-ss(v.co.z,WT+.004,1.13)) if o is sh else ss(v.co.z,.955,WB) for v in o.data.vertices])
    if o is sh: k*=np.array([abs(v.co.x)<.25 for v in o.data.vertices])*(w[:,armg].sum(1)<.4)
    w*=(1-k)[:,None]; w[:,gi["pelvis"]]+=k; bind(o,w)          # waistband sits still under the belt
# ---------------------------------------------------------------- eyes: open sockets and two separate eyeballs
ez=np.load(H+f"/work/mesh{cfg.T}.npz")["eye"]; EYE=mat("M_Eye",(.62,.60,.57),.2); ec=lambda x:Vector((math.copysign(ez[0],x),ez[1],ez[2]))
wb=layerW(body); bm=bmesh.new(); bm.from_mesh(body.data); D=bm.verts.layers.deform.verify()
CP=np.load(H+f"/work/mesh{cfg.T}.npz")["cap"]; cv={v for v in bm.verts if v.co.z>1.6 and np.abs(CP-np.array(v.co)).max(1).min()<2e-6}; ef=[f for f in bm.faces if any(v in cv for v in f.verts)]; nE=len(ef); kill(bm,ef)
es=[e for e in bm.edges if e.is_boundary and all((v.co-ec(v.co.x)).length<.035 for v in e.verts)]; rv={v for e in es for v in e.verts}; dist=[(v.co-ec(v.co.x)).length for v in rv]
RE=min(min(dist)-.0004,ez[3]-.0008); print("eye faces opened",nE,"lid points",len(rv),"lid distance mm",round(min(dist)*1000,2),round(max(dist)*1000,2),"eyeball radius mm",round(RE*1000,2)); assert nE==80 and len(rv)==56,(nE,len(rv),len(cv))
nv=[g for g in bmesh.ops.extrude_edge_only(bm,edges=es)["geom"] if isinstance(g,bmesh.types.BMVert)]
for v in nv: c=ec(v.co.x); v.co=c+(v.co-c).normalized()*(RE-.0009)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.to_mesh(body.data); bm.free(); body.data.polygons.foreach_set("use_smooth",[True]*len(body.data.polygons)); bind(body,layerW(body))
EB=[]; IA=.0062/RE; PA=.0024/RE; TH=[0,PA*.5,PA,(PA+IA)/2,IA,.62,.95,1.4,1.9,2.5,math.pi]; N=20      # rings from the pupil to the back
for s in("_l","_r"):
    c=ec(1 if s=="_l" else -1); V=[];F=[];M=[]
    for t in TH: V+=[c+Vector((RE*math.sin(t)*math.cos(2*math.pi*k/N),-RE*math.cos(t),RE*math.sin(t)*math.sin(2*math.pi*k/N))) for k in range(1 if t in(0,math.pi) else N)]
    ri=lambda j,k:0 if j==0 else (1+(len(TH)-2)*N if j==len(TH)-1 else 1+(j-1)*N+k%N)
    for j in range(len(TH)-1):
        for k in range(N): f=[ri(j,k),ri(j,k+1),ri(j+1,k+1),ri(j+1,k)]; F.append(tuple(dict.fromkeys(f))); M.append(0)
    o=build("PlayerBase_Eye"+s.upper(),V,F,M,[EYE]); uv=o.data.uv_layers.new(name="UVMap"); assert len(o.data.vertices)==len(V)
    for p in o.data.polygons:                               # flat round picture: pupil in the middle, back of the eye round the edge
        for li,vi in zip(p.loop_indices,p.vertices):
            r=(o.data.vertices[vi].co-c)/RE; t=math.acos(max(-1,min(1,-r.y))); a=math.atan2(r.z,r.x)
            if t>3.1: q=[(o.data.vertices[w].co-c) for w in p.vertices if w!=vi]; m_=sum(q,Vector()); a=math.atan2(m_.z,m_.x)
            d=.49*math.sqrt(t/math.pi); uv.data[li].uv=(.5+d*math.cos(a),.5+d*math.sin(a))
    w=np.zeros((len(V),len(G))); w[:,gi["eye"+s]]=1; bind(o,w); EB.append(o)
w=np.zeros((len(be.data.vertices),len(G))); w[:,gi["pelvis"]]=1; bind(be,w)
w=relaxW(bo,nearW([v.co for v in bo.data.vertices]),2)
for i,v in enumerate(bo.data.vertices):                        # heel, sole and upper move as one
    for s in("_l","_r"):
        k=1-ss(v.co.z,.055,.11); a=w[i,gi["calf"+s]]*k; w[i,gi["calf"+s]]-=a; w[i,gi["foot"+s]]+=a
        if (v.co.x>0)==(s=="_l") and v.co.z<.06:
            q=head("foot"+s); b=head("ball"+s); d=(b-q); d.z=0; t=ss((v.co-b).dot(d.normalized()),-.034,.032); w[i]=0; w[i,gi["ball"+s]]=t; w[i,gi["foot"+s]]=1-t
bind(bo,w)
bpy.data.objects.remove(src); bpy.data.meshes.remove(me0)
tot=0
for o in(body,sh,pa,be,bo,*EB):
    if o in EB: tot+=sum(len(p.vertices)-2 for p in o.data.polygons); continue
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o
    if not o.data.uv_layers: o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    if o in(be,bo): bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.006)
    else: bpy.ops.uv.unwrap(method="ANGLE_BASED",margin=.004); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.004)
    bpy.ops.object.mode_set(mode="OBJECT"); t=sum(len(p.vertices)-2 for p in o.data.polygons); tot+=t; q=sum(len(p.vertices)==4 for p in o.data.polygons)/len(o.data.polygons); print(o.name,"tris",t,"quads %.1f%%"%(q*100),"verts",len(o.data.vertices))
print("total tris",tot); bpy.ops.wm.save_as_mainfile(filepath=H+f"/work/dressed{cfg.T}.blend")
