import bpy, json, math, random, sys, collections
import numpy as np
from mathutils import Vector, Matrix
from mathutils.geometry import delaunay_2d_cdt, convex_hull_2d
D='/private/tmp/claude-501/s/928775789549/scratchpad/towers/'
rows=[r for r in json.load(open(D+'layout.json')) if r['folder']!='Signs']; FLOOR=1.0; HEAD=19.5
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
def B(p): return (p[0],-p[2],p[1])
# ---------------------------------------------------------------- materials
MATS={}
def img(n,data=False):
    i=bpy.data.images.load(D+'tex_v2/'+n+'.png',check_existing=True)
    if data: i.colorspace_settings.name='Non-Color'
    return i
import os
def mat(name,tint=None):
    key=name+(str(tint) if tint else '')
    if key in MATS: return MATS[key]
    m=bpy.data.materials.new(key); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Specular IOR Level'].default_value=.35
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=img(name+'_Color')
    if tint:
        mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; mx.inputs[7].default_value=(*tint,1); nt.links.new(t.outputs[0],mx.inputs[6]); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    else: nt.links.new(t.outputs[0],b.inputs['Base Color'])
    n=nt.nodes.new('ShaderNodeTexImage'); n.image=img(name+'_Normal',True); nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0],nm.inputs['Color']); nt.links.new(nm.outputs[0],b.inputs['Normal'])
    r=nt.nodes.new('ShaderNodeTexImage'); r.image=img(name+'_Rough',True); nt.links.new(r.outputs[0],b.inputs['Roughness'])
    if os.path.exists(D+'tex_v2/'+name+'_Metal.png'):
        q=nt.nodes.new('ShaderNodeTexImage'); q.image=img(name+'_Metal',True); nt.links.new(q.outputs[0],b.inputs['Metallic'])
    MATS[key]=m; return m
# ---------------------------------------------------------------- mesh builder (Roblox axes in, Blender out)
class MB:
    def __init__(s): s.v=[]; s.f=[]; s.uv=[]
    def face(s,pts,uvs):
        i=len(s.v); s.v+= [tuple(p) for p in pts]; s.f.append(tuple(range(i,i+len(pts)))); s.uv+=[tuple(u) for u in uvs]
    def tris(s): return sum(len(f)-2 for f in s.f)
    def mesh(s,name,material,smooth=False,weld=True):
        m=bpy.data.meshes.new(name); m.from_pydata([B(p) for p in s.v],[],s.f); l=m.uv_layers.new(name='UVMap')
        l.data.foreach_set('uv',[c for u in s.uv for c in u]); m.materials.append(material)
        if weld:
            import bmesh; bm=bmesh.new(); bm.from_mesh(m); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-4); bmesh.ops.dissolve_degenerate(bm,edges=bm.edges,dist=1e-5); bmesh.ops.triangulate(bm,faces=bm.faces); bm.to_mesh(m); bm.free()
        if smooth: m.shade_smooth()
        m.update(); return m
def cell(k,a,b):   # a,b 0..1 inside atlas cell
    e=.012; return ((k%4+e+(1-2*e)*a)/4, 1-(k//4+1)/4+(e+(1-2*e)*b)/4)
def quad(mb,p,k,w,h,rng=random,full=False,rot=False):
    if rot: w,h=h,w
    a,b=(1,1) if full else (min(1,w/5),min(1,h/5)); x=rng.random()*(1-a); y=rng.random()*(1-b)
    c=[(x,y),(x+a,y),(x+a,y+b),(x,y+b)]
    if rot: c=c[1:]+c[:1]
    mb.face(p,[cell(k,*q) for q in c])
def box(mb,lo,hi,k,skip='',full='',rot=False,M=None,rng=random):
    x0,y0,z0=lo; x1,y1,z1=hi; X,Y,Z=x1-x0,y1-y0,z1-z0
    F={'z+':([(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)],X,Y),'z-':([(x1,y0,z0),(x0,y0,z0),(x0,y1,z0),(x1,y1,z0)],X,Y),
       'x+':([(x1,y0,z1),(x1,y0,z0),(x1,y1,z0),(x1,y1,z1)],Z,Y),'x-':([(x0,y0,z0),(x0,y0,z1),(x0,y1,z1),(x0,y1,z0)],Z,Y),
       'y+':([(x0,y1,z1),(x1,y1,z1),(x1,y1,z0),(x0,y1,z0)],X,Z),'y-':([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)],X,Z)}
    for n,(p,w,h) in F.items():
        if n in skip.split(): continue
        if M is not None: p=[tuple(M@Vector(q)) for q in p]
        quad(mb,p,k,w,h,rng,n in full.split(),rot)
def tube(mb,pts,r,k,n=5,cap=False):
    pts=[Vector(p) for p in pts]; rings=[]
    for i,p in enumerate(pts):
        d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); a=d.cross(Vector((0,1,0)) if abs(d.y)<.9 else Vector((1,0,0))).normalized(); b=d.cross(a)
        rings.append([p+a*math.cos(t*2*math.pi/n)*r+b*math.sin(t*2*math.pi/n)*r for t in range(n)])
    for i in range(len(rings)-1):
        for j in range(n):
            q=(j+1)%n; mb.face([rings[i][j],rings[i][q],rings[i+1][q],rings[i+1][j]],[cell(k,(j)/n*.3,.0),cell(k,(j+1)/n*.3,.0),cell(k,(j+1)/n*.3,.6),cell(k,j/n*.3,.6)])
    if cap:
        for R,s in ((rings[0],1),(rings[-1],-1)): mb.face(R[::s],[cell(k,.5+.1*math.cos(t),.5+.1*math.sin(t)) for t in range(n)][::s])
def chunk(mb,c,s,k,rng,flat=1.0):   # broken lump: jittered cube with cut corner
    M=Matrix.Rotation(rng.uniform(0,6.28),3,'Y')@Matrix.Rotation(rng.uniform(-.5,.5),3,'X')@Matrix.Rotation(rng.uniform(-.5,.5),3,'Z')
    P=[Vector((sx*s*rng.uniform(.55,1.1),sy*s*flat*rng.uniform(.5,1.0),sz*s*rng.uniform(.55,1.1))) for sx in(-1,1) for sy in(-1,1) for sz in(-1,1)]
    P=[M@p+Vector(c) for p in P]; 
    for f in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)):
        a=rng.random()*.6; b=rng.random()*.6; w=min(.38,s*.4); mb.face([P[i] for i in f],[cell(k,a,b),cell(k,a+w,b),cell(k,a+w,b+w),cell(k,a,b+w)])
# ---------------------------------------------------------------- layout solids as vertical prisms
class Prism: pass
def hull(pts):
    pts=[Vector(p) for p in pts]; h=[pts[i] for i in convex_hull_2d(pts)]; 
    out=[]
    for p in h:
        if not out or (p-out[-1]).length>1e-3: out.append(p)
    if (out[0]-out[-1]).length<1e-3: out.pop()
    n=len(out); return [out[i] for i in range(n) if abs((out[i]-out[i-1]).cross(out[(i+1)%n]-out[i]))>1e-3]
def solid(r):
    x,y,z=[v/2 for v in r['size']]; R=Matrix([r['rot'][0:3],r['rot'][3:6],r['rot'][6:9]]); p=Vector(r['pos'])
    L=[(a*x,b*y,c*z) for a in(-1,1) for b in(-1,1) for c in(-1,1)]
    if r['kind'] in('PW','W'): L=[q for q in L if not(q[1]>0 and q[2]<0)]
    V=[R@Vector(q)+p for q in L]; P=Prism(); P.V=V; P.y0=min(v.y for v in V); P.y1=max(v.y for v in V); P.r=r
    lo=hull([(v.x,v.z) for v in V if v.y<P.y0+.01]); hi=hull([(v.x,v.z) for v in V if v.y>P.y1-.01]) if len([v for v in V if v.y>P.y1-.01])>2 else []
    P.poly=lo; P.prism=len(lo)==len(hi) and all(min((a-b).length for b in hi)<.02 for a in lo); return P
W=[solid(r) for r in rows if r['folder']=='Walls']; ramps=[solid(r) for r in rows if r['folder']=='Ramps' and r['kind']!='U']
walls=[w for w in W if w.prism]; ramps+=[w for w in W if not w.prism]
for i,w in enumerate(walls): w.i=i; w.low=w.y1<20
deck=Prism(); deck.y0,deck.y1=1,9; deck.poly=hull([(-83.88,-410.85),(-55.2,-421.28),(-44.75,-392.6),(-50,-380),(-50,-360),(-70,-360),(-70,-374)]); 
decks=[p for p in ramps]+[deck]
def inpoly(poly,x,z,e=0):
    s=None
    for i in range(len(poly)):
        a,b=poly[i-1],poly[i]; d=b-a; c=(d.x*(z-a.y)-d.y*(x-a.x))/d.length
        if s is None: s=polysign(poly)
        if c*s<-e: return False
    return True
def polysign(poly):
    return 1 if sum(poly[i-1].x*poly[i].y-poly[i].x*poly[i-1].y for i in range(len(poly)))>0 else -1
def clip(poly,o,d,L):   # interval of the line o+d*t inside convex poly
    t0,t1=0.0,L; s=polysign(poly)
    for i in range(len(poly)):
        a,b=poly[i-1],poly[i]; e=(b-a).normalized(); n=Vector((-e.y,e.x))*s; q=(o-a).dot(n); w=d.dot(n)
        if abs(w)<1e-7:
            if q<0: return None
        elif w>0: t0=max(t0,-q/w)
        else: t1=min(t1,-q/w)
    return (t0,t1) if t1-t0>1e-3 else None
# reachability raster per height band
ys=sorted({FLOOR}|{round(w.y0,3) for w in walls if w.y0>FLOOR+.05}|{round(w.y1,3) for w in walls}); bands=[(a,b) for a,b in zip(ys,ys[1:]) if b-a>.05]
G=1.0; X0,X1,Z0,Z1=-175,175,-533,-105; nx=int((X1-X0)/G); nz=int((Z1-Z0)/G)
gx=X0+(np.arange(nx)+.5)*G; gz=Z0+(np.arange(nz)+.5)*G; GX,GZ=np.meshgrid(gx,gz,indexing='ij')
def pmask(poly,grow=0):
    s=polysign(poly); m=np.ones(GX.shape,bool)
    for i in range(len(poly)):
        a,b=poly[i-1],poly[i]; e=(b-a).normalized(); m&=((e.x*(GZ-a.y)-e.y*(GX-a.x))*s>=-grow)
    return m
def reach(ymid):
    free=np.ones(GX.shape,bool)
    for w in walls:
        if w.y0<=ymid<=w.y1: free&=~pmask(w.poly)
    out=np.zeros(GX.shape,bool); st=[(int((0-X0)/G),int((-147-Z0)/G))]
    while st:
        i,j=st.pop()
        if 0<=i<nx and 0<=j<nz and free[i,j] and not out[i,j]: out[i,j]=True; st+=[(i+1,j),(i-1,j),(i,j+1),(i,j-1)]
    return out
RE={b:reach((b[0]+b[1])/2) for b in bands}
ground=RE[bands[0]]; leak=ground[0].any() or ground[-1].any() or ground[:,0].any() or ground[:,-1].any(); print('BANDS',bands,'leak',leak,'free studs2',int(ground.sum()))
# visible pieces of every wall face
raw=[]
for w in walls:
    n=len(w.poly); s=polysign(w.poly)
    for i in range(n):
        a,b=w.poly[i],w.poly[(i+1)%n]; e=(b-a).normalized(); L=(b-a).length; N=Vector((e.y,-e.x))*s   # outward
        for bd in bands:
            ym=(bd[0]+bd[1])/2
            if not(w.y0<=ym<=w.y1): continue
            cov=[]
            for o in walls:
                if o is w or not(o.y0<=ym<=o.y1): continue
                c=clip(o.poly,a+N*.03,e,L)
                if c: cov.append(c)
                if o.i<w.i:
                    same=False
                    so=polysign(o.poly)
                    for k in range(len(o.poly)):
                        p,q=o.poly[k-1],o.poly[k]; ee=(q-p).normalized(); No=Vector((ee.y,-ee.x))*so
                        if No.dot(N)>.9999 and abs((p-a).dot(N))<.04: same=True
                    if same:
                        c=clip(o.poly,a-N*.08,e,L)
                        if c: cov.append(c)
            cov.sort(); t=0; free=[]
            for c0,c1 in cov:
                if c0>t+.05: free.append((t,c0))
                t=max(t,c1)
            if t<L-.05: free.append((t,L))
            R=RE[bd]
            for t0,t1 in free:
                ok=0; tot=max(3,int(t1-t0)); 
                for k in range(tot):
                    p=a+e*(t0+(t1-t0)*(k+.5)/tot)+N*1.0; ii,jj=int((p.x-X0)/G),int((p.y-Z0)/G); ok+= 0<=ii<nx and 0<=jj<nz and R[ii,jj]
                if ok==0: continue
                raw.append([a+e*t0,a+e*t1,N,bd[0],bd[1],w.low])
# merge vertically then sideways; U = Y x N in Roblox axes: for N=(nx,nz) U=(nz,-nx)
def norm(q):
    a,b,N,y0,y1,l=q; U=Vector((N.y,-N.x)); return [a,b,N,y0,y1,l] if (b-a).dot(U)>0 else [b,a,N,y0,y1,l]
P=[norm(q) for q in raw]; ch=True
while ch:
    ch=False
    for i in range(len(P)):
        for j in range(len(P)):
            if i==j or not P[i] or not P[j]: continue
            p,q=P[i],P[j]
            if p[2].dot(q[2])<.9999 or p[5]!=q[5]: continue
            if (p[0]-q[0]).length<.06 and (p[1]-q[1]).length<.06 and abs(p[4]-q[3])<.01 and abs(p[4]-25)>.01: p[4]=q[4]; P[j]=None; ch=True
            elif abs(p[3]-q[3])<.01 and abs(p[4]-q[4])<.01 and (p[1]-q[0]).length<.06: p[1]=q[1]; P[j]=None; ch=True
    P=[p for p in P if p]
print('PANELS',len(P),'length',round(sum((p[1]-p[0]).length for p in P)))
# convex corners
def near(a,b): return (a-b).length<.08
corner={}
for i,p in enumerate(P):
    for j,q in enumerate(P):
        if i!=j and near(p[1],q[0]) and min(p[4],q[4])-max(p[3],q[3])>.5:
            U=(p[1]-p[0]).normalized()
            if q[2].dot(U)>.15: corner[(i,1)]=j; corner[(j,0)]=i
par=list(range(len(P)))
def find(i):
    while par[i]!=i: i=par[i]
    return i
for (i,e),j in corner.items(): par[find(i)]=find(j)
WM=['WallPlaster','WallConcrete','WallBlock']; cm={}
def chips(pt):      # offsets of the broken edge at a corner, the same for both walls that meet there
    r=random.Random(int(round(pt.x*8))*7919+int(round(pt.y*8))); y=FLOOR; out=[]
    big=r.uniform(3,22)
    while y<45: out.append((y,r.choice([.03,.05,.07,.10]) if y<21.6 else r.choice([.12,.2,.35,.5]))); y+=r.uniform(.8,2.4) if y<17 or y>20.5 else .7
    return out
def edge(pt,y0,y1):
    c=chips(pt); f=lambda y: next((a[1]+(b[1]-a[1])*(y-a[0])/(b[0]-a[0]) for a,b in zip(c,c[1:]) if a[0]<=y<=b[0]),.1)
    return [(y0,f(y0))]+[q for q in c if y0+.05<q[0]<y1-.05]+[(y1,f(y1))]
shells=collections.defaultdict(MB); kitwall=collections.defaultdict(MB); INST=[]; signs=[r for r in rows if r['folder']=='Signs']
def zone(p): return (int((p.x+160)//107),int((p.y+518)//100))
def blocked(pt,N,y0,y1):   # is something of the layout in front of this bit of wall
    for t in (.4,):
        q=pt+N*t
        for d in decks+[w for w in walls if w.low]:
            if inpoly(d.poly,q.x,q.y,.3) and d.y1>y0+.05 and d.y0<y1: return True
        for r in rows:
            if r['folder']=='Signs':
                hx=9.6 if abs(r['rot'][0])<.5 else .5; 
                if abs(q.x-r['pos'][0])<(1.6 if abs(r['rot'][0])<.5 else 7.6) and abs(q.y-r['pos'][2])<(9.6 if abs(r['rot'][0])<.5 else 1.6) and y1>r['pos'][1]-3.9 and y0<r['pos'][1]+3.9: return True
    return False
def put(kind,pt,N,y,sc=(1,1,1),out=0.0,roll=0): INST.append((kind,pt.x+N.x*out,y,pt.y+N.y*out,math.atan2(N.x,N.y),sc,roll))
SEG=[]
for i,p in enumerate(P):
    a,b,N,y0,y1,low=p; L=(b-a).length; U=(b-a).normalized()
    if low: n=1
    else: n=max(1,round(L/22))
    cut=[L*k/n for k in range(n+1)]
    for k in range(n): SEG.append((i,k,n,cut[k],cut[k+1]))

winpos=[]; LINTEL=[]; KIT=mat('Kit'); DET=collections.defaultdict(MB); pi=math.pi
# ---------------------------------------------------------------- how each kind of building looks
STYLE={'town':dict(m='WallPlaster',tints=[(1,1,1),(1,.88,.74),(.86,.92,.88)],bay=8.6,up=(1.6,5.0,14.0),kinds=['shut','shut','shut','glass','board','dark'],low='bars',pu=.95,pl=.42),
 'arch':dict(m='WallPlaster',tints=[(1,.88,.74),(1,1,1)],bay=7.6,up=(1.5,5.8,13.4),kinds=['arch','arch','archdark'],low='door',pu=.9,pl=.5),
 'slab':dict(m='WallConcrete',tints=[(1,1,1),(.92,.89,.83)],bay=9.6,up=(3.1,3.3,15.2),kinds=['wide','wide','wide','widedark'],low='vent',pu=1.0,pl=.55),
 'depot':dict(m='WallBlock',tints=[(1,1,1)],bay=12.5,up=(2.3,1.9,18.0),kinds=['mill','dark'],low='roller',pu=.85,pl=.75),
 'mill':dict(m='WallBrick',tints=[(1,1,1)],bay=8.2,up=(2.2,6.8,12.4),kinds=['mill','mill','brick','mill'],low='bricked',pu=.92,pl=.5),
 'ruin':dict(m='WallConcrete',tints=[(.92,.89,.83)],bay=11,up=(1.7,4.6,14.4),kinds=['dark','board','dark'],low='none',pu=.6,pl=0)}
NAMES=list(STYLE); sty={}; last=None; count=collections.Counter(); DH=collections.defaultdict(list); lastex=None; prev=None; OPN=[]; DOORS=[]; BAYS=[]; FLAT=[(65.0, -159.8), (22.4, -430.3), (-117.2, -241.0), (119.7, -329.2), (119.7, -249.8), (-37.0, -169.7), (19.7, -243.7), (100.2, -314.5), (-25.7, -181.6), (33.2, -229.7), (-50.4, -441.7), (93.0, -298.8), (-9.2, -194.5), (-68.0, -277.7), (100.3, -266.3), (-129.7, -171.6), (50.3, -386.9), (66.7, -319.3), (3.2, -210.3), (-104.9, -257.3), (-66.0, -443.8), (50.2, -335.0)]
class Fr:       # a wall's own axes: x along it, y up, z out of it
    def __init__(s,o,U,N): s.o,s.U,s.N=o,U,N; s.M=Matrix(((U.x,0,N.x,o.x),(0,1,0,0),(U.y,0,N.y,o.y),(0,0,0,1)))
    def p(s,x,y,z=0): return (s.o.x+s.U.x*x+s.N.x*z,y,s.o.y+s.U.y*x+s.N.y*z)
def bx(m,F,x0,x1,y0,y1,z0,z1,k,skip='z-',full='',rot=False,T=None,rng=random): box(m,(x0,y0,z0),(x1,y1,z1),k,skip,full,rot,F.M@T if T is not None else F.M,rng)
def qd(m,F,x0,x1,y0,y1,z,k,full=True): quad(m,[F.p(x0,y0,z),F.p(x1,y0,z),F.p(x1,y1,z),F.p(x0,y1,z)],k,abs(x1-x0),y1-y0,full=full)
def tb(m,F,pts,r,k,n=3): tube(m,[F.p(*p) for p in pts],r,k,n)
def zone2(p): return (int((p.x+160)//160),int((p.y+518)//200))
BT=12.0; BR=collections.defaultdict(MB); PV=collections.defaultdict(MB); PA=MB()
def bq(m,p,u0,v0,w,h,turn=False):        # brickwork at true scale: 12 studs a tile
    c=[(u0,v0),(u0+w,v0),(u0+w,v0+h),(u0,v0+h)]; c=[(b_,a_) for a_,b_ in c] if turn else c; m.face(p,[(a_/BT,b_/BT) for a_,b_ in c])
def bb(m,F,x0,x1,y0,y1,z0,z1,skip='z-',turn=False,k=0):
    P_=F.p; f={'z+':([P_(x0,y0,z1),P_(x1,y0,z1),P_(x1,y1,z1),P_(x0,y1,z1)],x0,y0,x1-x0,y1-y0),'x+':([P_(x1,y0,z1),P_(x1,y0,z0),P_(x1,y1,z0),P_(x1,y1,z1)],z0,y0,z1-z0,y1-y0),'x-':([P_(x0,y0,z0),P_(x0,y0,z1),P_(x0,y1,z1),P_(x0,y1,z0)],z0,y0,z1-z0,y1-y0),'y+':([P_(x0,y1,z1),P_(x1,y1,z1),P_(x1,y1,z0),P_(x0,y1,z0)],x0,z0,x1-x0,z1-z0),'y-':([P_(x0,y0,z0),P_(x1,y0,z0),P_(x1,y0,z1),P_(x0,y0,z1)],x0,z0,x1-x0,z1-z0),'z-':([P_(x1,y0,z0),P_(x0,y0,z0),P_(x0,y1,z0),P_(x1,y1,z0)],x0,y0,x1-x0,y1-y0)}
    for n,(p,u,v,w,h) in f.items():
        if n not in skip.split(): bq(m,p,u+k,v,w,h,turn)
def archring(m,F,cx,cy,R,wd,z,n,rg,a0=0,a1=pi,zi=0,uz=0):   # a ring of bricks on end round an opening
    for q in range(n):
        s0,s1=a0+(a1-a0)*q/n,a0+(a1-a0)*(q+1)/n; e=lambda r,t,z_:F.p(cx+r*math.cos(t),cy+r*math.sin(t),z_); W0=R+wd
        bq(m,[e(R,s1,z),e(R,s0,z),e(W0,s0,z),e(W0,s1,z)],0,R*s0,wd,R*(s1-s0),False) if False else m.face([e(R,s0,z),e(W0,s0,z),e(W0,s1,z),e(R,s1,z)],[(uz/BT,R*s0/BT),((uz+wd)/BT,R*s0/BT),((uz+wd)/BT,R*s1/BT),(uz/BT,R*s1/BT)])
        m.face([e(W0,s0,z),e(W0,s0,zi),e(W0,s1,zi),e(W0,s1,z)],[(0,R*s0/BT),(.03,R*s0/BT),(.03,R*s1/BT),(0,R*s1/BT)])
        m.face([e(R,s0,zi),e(R,s0,z),e(R,s1,z),e(R,s1,zi)],[(0,R*s0/BT),(.03,R*s0/BT),(.03,R*s1/BT),(0,R*s1/BT)])
def gate(m,F,cx,R,cy,z,rg,y0=1.0,two=True,sheet=False,arc=None):       # a wrought iron gate in a round-headed opening
    R-=.05; bz=lambda x0,x1,a,b,d=.07,k=8,sk='z-':bx(m,F,x0,x1,a,b,z-d,z+d,k,sk,rng=rg); Rr,cc_,an=arc or (R,cy,pi/2); top=lambda x:cc_+math.sqrt(max(0,Rr*Rr-(x-cx)**2)); b0=y0+.18
    for x in(cx-R,cx+R-.16): bz(x,x+.16,b0,cy)
    n=5 if arc else 8; A=[(cx+(Rr-.08)*math.cos(pi/2-an+2*an*t/n),cc_+(Rr-.08)*math.sin(pi/2-an+2*an*t/n)) for t in range(n+1)]
    for (xa,ya),(xb,yb) in zip(A,A[1:]):       # the hoop
        c_=lambda x,y,g:(cx+(x-cx)*g,cc_+(y-cc_)*g); q1,q2,q3,q4=(xa,ya),(xb,yb),c_(xb,yb,1-.15/Rr),c_(xa,ya,1-.15/Rr); quad(m,[F.p(*q4,z+.07),F.p(*q1,z+.07),F.p(*q2,z+.07),F.p(*q3,z+.07)],8,.3,.7,rg); quad(m,[F.p(*q3,z-.07),F.p(*q4,z-.07),F.p(*q4,z+.07),F.p(*q3,z+.07)][::-1],8,.3,.7,rg)
    mid=y0+(cy-y0)*.42
    for y,h in((b0,.17),(mid,.13),(cy-.07,.15)): bz(cx-R+.1,cx+R-.1,y,y+h,.085,8,'z- x- x+')
    if two: bz(cx-.13,cx+.13,b0,top(cx)-.1,.10)
    nb=max(4,round(2*R/.42))
    for q in range(1,nb):
        x=cx-R+2*R*q/nb
        if two and abs(x-cx)<.16: continue
        bx(m,F,x-.035,x+.035,b0,top(x)-.08,z-.035,z+.035,8,'z- y- y+',rng=rg)
        if q%3==1: bx(m,F,x-.07,x+.07,mid+(cy-mid)*.5-.09,mid+(cy-mid)*.5+.09,z-.05,z+.075,8,'z-',rng=rg)       # collars
    if sheet:                                   # plated below, to keep dogs out
        qd(m,F,cx-R+.12,cx+R-.12,b0+.1,mid+.04,z-.01,8 if rg.random()<.5 else 9,full=False)
    for x in(cx-R-.06,cx+R-.18):
        for y in(b0+.5,cy-.75): bx(m,F,x,x+.24,y,y+.34,z-.05,z+.13,8,'z-',rng=rg)                             # hinges
    if two:
        bx(m,F,cx-.24,cx+.24,mid+.28,mid+.85,z+.08,z+.17,9,'z-',rng=rg); bx(m,F,cx-.10,cx+.10,mid-.52,mid-.22,z+.12,z+.24,9,'z-',rng=rg)         # lock case, padlock
        tb(m,F,[(cx-.30,mid-.02,z+.11),(cx-.12,mid-.24,z+.15),(cx+.10,mid-.24,z+.15),(cx+.30,mid+.0,z+.11)],.035,9)
def lamp(F,x,y,PA_=None):         # cast iron wall lantern: six dirty panes in a tapered cage, hung from a bracket
    m=PA; bk=12; o_=.62; pb_=lambda *a:box(m,(a[0],a[2],a[4]),(a[1],a[3],a[5]),bk,'z-','',False,F.M,rg)
    pb_(x-.16,x+.16,y+.55,y+1.55,0,.07); pb_(x-.10,x+.10,y+.40,y+.55,0,.05); tb(m,F,[(x,y+.75,.06),(x,y+1.02,.30),(x,y+1.42,.44),(x,y+1.52,o_)],.045,bk,4); tb(m,F,[(x,y+1.35,.06),(x,y+1.52,.30),(x,y+1.52,o_+.05)],.04,bk,4); tb(m,F,[(x,y+1.52,o_),(x,y+1.28,o_)],.03,bk,3)
    c=F.p(x,y,o_); turned(c,[(.0,-.16),(.07,-.10),(.05,-.03),(.19,0),(.19,.07)],bk,6); turned(c,[(.165,.07),(.255,.80)],13,6); turned(c,[(.31,.80),(.31,.87),(.24,.95),(.10,1.13),(.12,1.18),(.05,1.24),(.0,1.31)],bk,6); turned(c,[(.255,.80),(.31,.80)],bk,6)
    for j in range(6): a_=2*pi*j/6; e=lambda r,h:(c[0]+r*math.cos(a_),c[1]+h,c[2]+r*math.sin(a_)); tube(m,[e(.172,.07),e(.264,.80)],.020,bk,3)
def lump(m,F,x,y,z,s,k,rg):          # a small stone: four sides leaning to a slanted top, nothing underneath
    c=F.p(x,y,z); a0=rg.uniform(0,1.57); lo=[(c[0]+s*1.25*rg.uniform(.7,1)*math.cos(a0-q*pi/2),c[1]-s*.6,c[2]+s*1.25*rg.uniform(.7,1)*math.sin(a0-q*pi/2)) for q in range(4)]; ap=(c[0]+s*rg.uniform(-.3,.3),c[1]+s*.65,c[2]+s*rg.uniform(-.3,.3)); u,v=rg.random()*.6,rg.random()*.6; w=min(.38,s*.6)
    for q in range(4): m.face([lo[q],lo[(q+1)%4],ap],[cell(k,u,v),cell(k,u+w,v),cell(k,u+w/2,v+w)])
for i,k,n,s0,s1 in SEG:
    a,b,N,y0,y1,low=P[i]; U=(b-a).normalized(); rg=random.Random(i*101+k*7+3)
    c0=(i,0) in corner and k==0; c1=(i,1) in corner and k==n-1; root=find(i); L=s1-s0; o=a+U*s0; F=Fr(o,U,N); F.ex=0
    def pick(big):
        global last
        w=[q for q in NAMES if q!=last and not(q=='depot' and not big)]; w.sort(key=lambda q:count[q]*(.55 if q=='town' else 1)+rg.random()*2.0); last=w[0]; count[last]+=1; return last,rg.randrange(9)
    if root not in sty: sty[root]=pick(L>12)
    st,ti=sty[root] if (c0 or c1 or n==1) else pick(L>12)
    if low: st,ti='slab',0
    if abs(a.x-75)<.1 and abs(b.x-75)<.1 and -387<o.y<-347: st,ti='town',0
    Q=STYLE[st]; tint=Q['tints'][ti%len(Q['tints'])]; m=Q['m']; TW=48 if m=='WallPlaster' else 24
    uo=rg.random(); mir=-1 if rg.random()<.5 else 1
    left=[(y,q) for y,q in edge(a,y0,y1)] if c0 else [(y0,0),(y1,0)]; right=[(y,q) for y,q in edge(b,y0,y1)] if c1 else [(y0,0),(y1,0)]
    holes=[]; keep=[]; full=not low and y1-y0>17 and L>5; street=y0<1.5; dt=DET[zone(o+U*(L/2))]
    for vx0,vx1,vz0,vz1,vy0,vy1 in((78,112,-432,-418,0,25),(74,76,-386,-348,1,14.6)):
        for t in np.linspace(.3,L-.3,max(3,int(L))):
            p_=o+U*float(t)
            if vx0<p_.x<vx1 and vz0<p_.y<vz1: keep.append((float(t)-.6,float(t)+.6,vy0,vy1))
    ex=dh=0.0; near_door=bool(keep)
    if full and not near_door:
        ex=(.5 if (k+i)%2==0 else 0) if n>1 else (.45 if L>12 and rg.random()<.65 else 0)
        near=lambda q: any(r['folder']=='Cover' and r['name']=='HalfCover' and abs(q.x-r['pos'][0])<r['size'][0]/2+.3 and abs(q.y-r['pos'][2])<r['size'][2]/2+.3 for r in rows)
        tight=any(inpoly(w.poly,(o+U*(L*t_)+N*g_).x,(o+U*(L*t_)+N*g_).y) for w in walls if w.y0<9 and w.y1>9 for t_ in(.04,.3,.5,.7,.96) for g_ in(1.5,3,4.5,6,7.5))
        if tight or any(near(o+U*(L*t_)+N*.3) for t_ in(.01,.1,.5,.9,.99)): ex=0
        if any(abs((o+U*(L/2)).x-q[0])+abs((o+U*(L/2)).y-q[1])<2.2 for q in FLAT): ex=0
        hb=o+U*(L/2)-N*.5
        if 24.5<y1<26 and not any(w.y1>y1+1 and inpoly(w.poly,hb.x,hb.y) for w in walls): dh=rg.choice([d_ for d_ in(0,0,1.4,2.6,3.6,4.8) if prev is None or prev[0]!=i or abs(d_-prev[1])>.9]); prev=(i,dh)
    if 20.5<y0<21.5 and near_door: ex=.35
    mL=2.2 if ex and c0 and y0<2 else 0; mR=2.2 if ex and c1 and y0<2 else 0; xa,xb=mL,L-mR; F=Fr(o+N*ex,U,N); F.ex=ex; F0=Fr(o,U,N); DH[i].append((s0+xa,s0+xb,dh)); ex and BAYS.append([list(F.p(x_,y_,z_)) for x_ in(xa,xb) for y_ in(y0,y1) for z_ in(0,-ex)])
    def clear(x0,x1,h0,h1,pad=.7):
        for q0,q1,g0,g1 in [h[:4] for h in holes]+keep:
            if x0<q1+pad and x1>q0-pad and h0<g1+pad and h1>g0-pad: return False
        for x in np.linspace(x0-.4,x1+.4,4):
            if blocked(o+U*float(x),N,h0-.3,h1+.4): return False
        return x0>1.0+mL and x1<L-1.0-mR
    def sill(cx,w,y): bx(dt,F,cx-w-.3,cx+w+.3,y-.3,y+.02,-.02,.24,14,'z-',rng=rg)
    def ring(cx,w,y,h,k=14,t=.34,d=.12):
        bx(dt,F,cx-w-t,cx-w,y,y+h+t,-.02,d,k,'z- y-',rng=rg); bx(dt,F,cx+w,cx+w+t,y,y+h+t,-.02,d,k,'z- y-',rng=rg); bx(dt,F,cx-w,cx+w,y+h,y+h+t,-.02,d,k,'z- x- x+',rng=rg)
    def planks(cx,w,y,h):
        c=max(2,int(h/1.15))
        for q in range(c):
            if rg.random()<.15: continue
            T=Matrix.Translation((cx,y+h*(q+.5)/c+rg.uniform(-.12,.12),.06)).to_4x4()@Matrix.Rotation(rg.uniform(-.11,.11),4,'Z'); bx(dt,F,-w-.28,w+.28,-.34,.34,0,.12,12,'z-',rot=True,T=T,rng=rg)
    def window(cx,w,h,y,kd):
        if not clear(cx-w,cx+w,y,y+h): return False
        back={'glass':4,'shut':4,'bars':4,'arch':4,'wide':7,'mill':7,'brick':11,'archbrick':11,'dark':5,'archdark':5,'widedark':5,'board':5}[kd]
        ar=kd.startswith('arch'); holes.append((cx-w,cx+w,y,y+h,'arch' if ar else 'rect',back,.5 if back!=11 else .28))
        if ar:
            pts=[(cx+w*math.cos(t),y+h-w*.9+w*.9*math.sin(t)) for t in [pi*q/6 for q in range(7)]]; 
            for p,q in zip(pts,pts[1:]):
                e=lambda p,g:(cx+(p[0]-cx)*g,y+h-w*.9+(p[1]-(y+h-w*.9))*g); f=[F.p(*p,.1),F.p(*q,.1)][::-1]; quad(dt,[F.p(*q,.12),F.p(*p,.12),F.p(*e(p,1.24),.12),F.p(*e(q,1.24),.12)],14,.8,.4,rg)
        elif st in('town','ruin'): ring(cx,w,y,h)
        elif st=='mill': bx(dt,F,cx-w-.3,cx+w+.3,y+h,y+h+.7,-.02,.14,14,'z-',rng=rg)
        elif st=='slab': bx(dt,F,cx-w-.5,cx+w+.5,y+h,y+h+.32,-.02,.7 if y+h>19.5 else .3,6,'z-',rng=rg)
        sill(cx,w,y)
        if kd=='shut':
            for s_ in(-1,1):
                if rg.random()<.12: continue
                T=Matrix.Translation((cx+s_*(w+.02),y+.05,.14)).to_4x4()@Matrix.Rotation(-s_*rg.choice([0,0,.10,.2]),4,'Y')@Matrix.Rotation(rg.choice([0,0,0,.05*s_]),4,'Z'); lo,hi=((-w,0),(0,1)) if s_<0 else ((0,0),(w,1)); box(dt,(lo[0],0,0),(hi[0],h-.1,.11),0,'z- y-','z+',False,F.M@T,rg)
        if kd=='board': planks(cx,w,y,h)
        if kd=='bars':
            for q in range(4): x=cx-w+.25+(2*w-.5)*q/3; bx(dt,F,x-.05,x+.05,y,y+h,.12,.22,8,'z- y- y+',rng=rg)
            for q in(.2,.8): bx(dt,F,cx-w,cx+w,y+h*q-.05,y+h*q+.05,.14,.25,8,'z- x- x+',rng=rg)
        return True
    if full:
        FL_=12.5; SP={'town':(8.2,1.6,4.8,2.9),'arch':(7.8,1.45,5.6,2.4),'slab':(9.6,2.9,3.4,3.2),'depot':(12.0,2.3,2.4,4.9),'mill':(8.4,2.1,6.0,2.2),'ruin':(9.6,1.7,4.6,2.9)}[st]
        nb=max(1,round((L-1)/SP[0])); bw=L/nb; w,h=SP[1],SP[2]; uy=FL_+SP[3]; C_=[bw*(q+.5) for q in range(nb)]
        def tall(v): return any(inpoly(t_.poly,v.x,v.y) for t_ in walls if t_.y1>20 and t_.y0<2)
        def deep(x0,x1):            # how much building stands behind this stretch
            d_=0
            while d_<9 and all(tall(o+U*x_-N*(d_+.3)) for x_ in(x0,(x0+x1)/2,x1)): d_+=.5
            return d_
        def stuff(v,e=.2): return any(r['folder']=='Cover' and abs(v.x-r['pos'][0])<r['size'][0]/2+e and abs(v.y-r['pos'][2])<r['size'][2]/2+e for r in rows) or any(inpoly(t_.poly,v.x,v.y,e) and t_.y1>1.6 and t_.y0<8 for t_ in decks+[t_ for t_ in walls if t_.low])
        def usable(cx,hw):          # somebody can walk up to it: ground in front, no crate or ramp, clear of corners, not next to another door
            pt=o+U*cx
            if not street or cx-hw<1.8+mL or cx+hw>L-1.8-mR or deep(cx-hw,cx+hw)<7.5: return False
            if any(stuff(pt+N*z_+U*t_) for z_ in(1.2,2.6,4.2) for t_ in(-hw-.3,0,hw+.3)) or any(tall(pt+N*z_+U*t_) for z_ in(1.2,3,5,7,8.5) for t_ in(-hw-1.5,0,hw+1.5)): return False
            return all((pt-q_).length>24 for q_ in DOORS)
        real=[deep(c_-w,c_+w)>=7.5 for c_ in C_]; solid_=sum(real)>nb/2; blind=not solid_ and L>7 and rg.random()<.45
        # upstairs: the same window over and over, a few of them broken
        main={'town':rg.choice(['shut','shut','glass']),'arch':'arch','slab':'wide','depot':'mill','mill':'mill','ruin':'dark'}[st]; hurt={'town':['board','dark','glass'],'arch':['archdark'],'slab':['widedark'],'depot':['dark'],'mill':['dark','brick'],'ruin':['board','dark']}[st]; acs=0
        for q in range(nb):
            cx=C_[q]
            if y1<=20.5: break
            if not real[q]:
                if blind and st!='depot': window(cx,w,h,uy,'archbrick' if st=='arch' else 'brick')
                continue
            kd=rg.choice(hurt) if rg.random()<.28 else main
            if window(cx,w,h,uy,kd):
                winpos.append((o+U*cx,N))
                if st=='town' and main=='glass' and q%2==0:
                    T=Matrix.Translation((cx,uy+h+.75,0)).to_4x4()@Matrix.Rotation(.42,4,'X'); bx(dt,F,-w-.5,w+.5,-.03,.05,0,1.5,1,'z-','y+ y-',T=T,rng=rg)
                if st in('town','slab','ruin') and acs<1 and rg.random()<.3 and clear(cx+w+.5,cx+w+2.9,uy-.2,uy+1.6,.05): acs+=1; X=cx+w+.6; bx(dt,F,X,X+2.2,uy,uy+1.5,.06,.78,9,'z-',rng=rg); qd(dt,F,X+.2,X+1.6,uy+.12,uy+1.38,.79,3); keep.append((X,X+2.2,uy,uy+1.5))
        # the ground floor: one way in, in the middle bay or the nearest one that works
        order=sorted(range(nb),key=lambda q:abs(C_[q]-L/2)); din=None
        def leaf_(cx,hw,top,k,wood):
            bx(dt,F,cx-hw-.45,cx-hw,1,top+.45,-.02,.16,14,'z- y-',rng=rg); bx(dt,F,cx+hw,cx+hw+.45,1,top+.45,-.02,.16,14,'z- y-',rng=rg); bx(dt,F,cx-hw,cx+hw,top,top+.45,-.02,.16,14,'z- x- x+',rng=rg)
            bx(dt,F,cx-hw-.45,cx+hw+.45,1,1.28,-.45,.42,14,'z- y-',rng=rg)                                                       # the step
            qd(dt,F,cx-hw,cx+hw,1.28,8.7,-.38,k)
            if wood: [bx(dt,F,cx-hw+.12,cx+hw-.5,y_,y_+.24,-.38,-.31,8,'z-',rng=rg) for y_ in(2.5,6.9)]
            bx(dt,F,cx+hw-.55,cx+hw-.33,4.35,5.0,-.38,-.27,8,'z-',rng=rg); bx(dt,F,cx+hw-.75,cx+hw-.4,4.68,4.78,-.27,-.18,9,'z-',rng=rg)     # lock plate and handle, a metre up
        if L>=10 and st!='ruin':
            for q in order:
                cx=C_[q]
                if st=='depot':
                    if usable(cx,4.7) and clear(cx-4.7,cx+4.7,1.2,11.2):
                        holes.append((cx-4.2,cx+4.2,1.0,10.2,'roller',1,.34)); bx(dt,F,cx-4.7,cx+4.7,10.2,11.1,-.02,.30,9,'z-',rng=rg); [bx(dt,F,x-.25,x+.25,1,10.2,-.02,.2,8,'z- y- y+',rng=rg) for x in(cx-4.4,cx+4.4)]; din=q; break
                elif st=='arch':
                    R_,cy_=2.2,7.2
                    if usable(cx,2.9) and clear(cx-2.9,cx+2.9,1.2,10.2):
                        holes.append((cx-R_,cx+R_,1.0,cy_+R_,'gate',5,.75)); m_=BR[zone2(o+U*cx)]; archring(m_,F,cx,cy_,R_,.6,.12,9,rg); [(bb(m_,F,x_,x_+.6,1.9,cy_-.35,0,.12,'z- y- y+'),bx(dt,F,x_-.06,x_+.66,cy_-.35,cy_,0,.2,14,'z-',rng=rg),bx(dt,F,x_-.06,x_+.66,1,1.9,0,.2,14,'z- y-',rng=rg)) for x_ in(cx-R_-.6,cx+R_)]
                        gate(dt,F,cx,R_,cy_,-.32,rg,1.0,True,rg.random()<.5); din=q; break
                elif usable(cx,2.5) and clear(cx-2.5,cx+2.5,1.2,10.7):
                    if st=='town':          # planks on iron straps, a barred light over them
                        holes.append((cx-2,cx+2,1.0,10.2,'door',5,.42)); leaf_(cx,2.0,10.2,12,True); bx(dt,F,cx-2,cx+2,8.7,9.0,-.42,-.2,12,'z- x- x+',rng=rg); [bx(dt,F,x-.04,x+.04,9.0,10.2,-.32,-.24,8,'z- y- y+',rng=rg) for x in(cx-1.2,cx-.4,cx+.4,cx+1.2)]
                    else:                   # steel, under a thin concrete hood
                        holes.append((cx-1.9,cx+1.9,1.0,8.7,'door',5,.42)); leaf_(cx,1.9,8.7,2,False); bx(dt,F,cx-2.7,cx+2.7,9.7,10.0,-.02,.6,6 if st=='slab' else 14,'z-',rng=rg)
                    if rg.random()<.18: planks(cx,2,3.4,3.4)
                    din=q; break
            if din is not None: DOORS.append(o+U*C_[din])
        if street and solid_:       # the rest of the street side keeps to itself: small, barred, over your head
            for q in range(nb):
                cx=C_[q]
                if q==din or not real[q]: continue
                if st in('town','arch'): (q+i)%2 and window(cx,1.0,2.5,7.3,'bars')
                elif st=='mill': window(cx,1.9,4.2,6.0,'brick')
                elif st in('slab','depot') and q%2==0 and clear(cx-1.3,cx+1.3,8.0,10.0): bx(dt,F,cx-1.2,cx+1.2,8.2,9.8,-.02,.16,3,'z-','z+',rng=rg); keep.append((cx-1.2,cx+1.2,8.2,9.8))
        if street and not solid_ and not blind and L>9:      # a yard wall: buttresses, nothing else
            for q in range(nb+1):
                x=min(max(bw*q,.9+mL),L-.9-mR)
                if not any(blocked(o+U*x,N,t_,t_+1) for t_ in(1.2,8,16)) and clear(x-.7,x+.7,1.2,20,.1): bx(dt,F,x-.6,x+.6,1,17.5,-.02,.24,14 if m!='WallBrick' else 6,'z- y-',rng=rg); keep.append((x-.6,x+.6,1,17.5))
        for q in range(int(L//(15 if st=='ruin' else 34))+(rg.random()<.3)):
            for _ in range(8):
                r=rg.uniform(.8,1.7); cx=rg.uniform(2.6,max(2.7,L-2.6)); cy=rg.uniform(3.8,19.5)
                if L>6 and clear(cx-r*1.35,cx+r*1.35,cy-r*1.2,cy+r*1.2): holes.append((cx-r*1.3,cx+r*1.3,cy-r*1.15,cy+r*1.15,'blast',cx,cy,r)); break
    # the wall, with its openings cut out
    outl=[(q,y) for y,q in left][::-1]+[(L-q,y) for y,q in right] if not ex else [(xa,y1),(xa,y0),(xb,y0),(xb,y1)]; loops=[outl]; info=[]
    for hh in holes:
        x0,x1,g0,g1,kd=hh[:5]
        if kd=='blast': nn=13; ph=rg.uniform(0,6.28); rad=[hh[7]*(.86+.20*math.sin(4*pi*t/nn+ph)+rg.uniform(-.20,.16)) for t in range(nn)]; lp=[(hh[5]+rad[t]*math.cos(2*pi*t/nn)*1.12,hh[6]+rad[t]*math.sin(2*pi*t/nn)) for t in range(nn)]
        elif kd in('arch','gate'): w_=(x1-x0)/2; f_=.9 if kd=='arch' else 1; lp=[(x0,g0),(x1,g0)]+[((x0+x1)/2+w_*math.cos(pi*q/6),g1-w_*f_+w_*f_*math.sin(pi*q/6)) for q in range(7)]
        elif kd in('door','roller'): lp=[(x0,y0),(x1,y0),(x1,g1),(x0,g1)]
        else: lp=[(x0,g0),(x1,g0),(x1,g1),(x0,g1)]
        loops.append(lp); info.append((hh,lp))
    for hh in holes: OPN.append(dict(kind=hh[4],back=hh[5] if hh[4]!='blast' else 0,w=hh[1]-hh[0],y0=hh[2],y1=hh[3],x=(hh[0]+hh[1])/2,L=L,seg=[i,k],st=st,p=list(F.p((hh[0]+hh[1])/2,0,0)),U=[U.x,U.y],N=[N.x,N.y],base=y0))
    V=[];E=[]
    for lp in loops:
        z=len(V); V+=lp; E+=[(z+t,z+(t+1)%len(lp)) for t in range(len(lp))]
    vo,eo,fo,*_=delaunay_2d_cdt([Vector(v) for v in V],E,[],0,1e-4)
    def pin(lp,x,y):
        c=False
        for t in range(len(lp)):
            (x1_,y1_),(x2_,y2_)=lp[t-1],lp[t]
            if (y1_>y)!=(y2_>y) and x<(x2_-x1_)*(y-y1_)/(y2_-y1_)+x1_: c=not c
        return c
    mb=shells[(m,tint)+zone2(o+U*(L/2))]; uv=(lambda x,y:(mir*(x+s0)/TW+uo,1-(y-25)/24)) if y0>24.9 else (lambda x,y:(mir*(x+s0)/TW+uo,(y-1)/24))
    if 20.5<y0<21.5 and abs(N.y)>.99 and -431<o.y<-419 and 79<min(a.x,b.x)<111: LINTEL.append((F,o.x,U.x,uv,mb))
    if ex:       # the wall steps forward here: its sides, and what stays back at the corners
        for x_,s_ in((xa,-1),(xb,1)):
            p_=[F.p(x_,y0,0),F.p(x_,y0,-ex),F.p(x_,y1,-ex),F.p(x_,y1,0)]; w_=[uv(x_,y0),uv(x_+ex*s_,y0),uv(x_+ex*s_,y1),uv(x_,y1)]; (mb.face(p_,w_) if s_>0 else mb.face([p_[1],p_[0],p_[3],p_[2]],[w_[1],w_[0],w_[3],w_[2]]))
            if street and st in('town','arch','mill') and rg.random()<.4 and not blocked(o+U*x_,N,1.2,24):      # dressed corner stones
                y_=2.3; t_=0
                while y_<y1-1.6: h_=rg.uniform(1.45,1.8); w_=1.15 if t_%2 else .7; d_=.7 if t_%2 else 1.15; bx(dt,F,x_-(w_ if s_>0 else .07),x_+(.07 if s_>0 else w_),y_,y_+h_-.05,-ex*(1 if t_%2 else .6),.07,14 if m!='WallBrick' else 6,'z- y-' if t_%2 else 'z- y- y+',rng=rg); y_+=h_; t_+=1
        if mL: p_=[(xa,y0),(xa,y1)]+[(q,y) for y,q in left][::-1]; mb.face([F.p(x,y,-ex) for x,y in p_],[uv(x,y) for x,y in p_])
        if mR: p_=[(xb,y1),(xb,y0)]+[(L-q,y) for y,q in right]; mb.face([F.p(x,y,-ex) for x,y in p_],[uv(x,y) for x,y in p_])
    if dh:       # and this one is taller than its neighbours
        bk_=o+U*(L/2)-N*3.3; DEP=(3.0 if any(inpoly(w.poly,bk_.x,bk_.y) and w.y1>24 and w.y0<2 for w in walls) else .9); yt=y1+dh; vv=lambda x,y:(mir*(x+s0)/TW+uo,1-(y-25)/24); z_=-ex-DEP
        for p_ in([(xa,y1,0),(xb,y1,0),(xb,yt,0),(xa,yt,0)],[(xb,y1,z_),(xa,y1,z_),(xa,yt,z_),(xb,yt,z_)]): mb.face([F.p(*q) for q in p_],[vv(q[0],q[1]) for q in p_])
        for p_ in([(xa,y1,z_),(xa,y1,0),(xa,yt,0),(xa,yt,z_)],[(xb,y1,0),(xb,y1,z_),(xb,yt,z_),(xb,yt,0)],[(xa,yt,0),(xb,yt,0),(xb,yt,z_),(xa,yt,z_)]): mb.face([F.p(*q) for q in p_],[vv(q[0]+q[2],q[1]+(q[2] if p_[0][1]>y1+.01 else 0)) for q in p_])
    for f in fo:
        q=[vo[t] for t in f]; x=sum(v.x for v in q)/3; y=sum(v.y for v in q)/3
        if not pin(outl,x,y) or any(pin(lp,x,y) for _,lp in info): continue
        if (q[1]-q[0]).cross(q[2]-q[0])<0: q=q[::-1]
        mb.face([F.p(v.x,v.y) for v in q],[uv(v.x,v.y) for v in q])
    for hh,lp in info:
        nn=len(lp); bl=hh[4]=='blast'; back=11 if bl else hh[5]; dp=-.7 if bl else -hh[6]; cx=sum(v[0] for v in lp)/nn; cy=sum(v[1] for v in lp)/nn; bk=[(cx+(x-cx)*.8,cy+(y-cy)*.8) for x,y in lp] if bl else lp
        for t in range(nn):
            if hh[4] in('door','roller','gate') and t==0: continue
            u=(t+1)%nn; quad(dt,[F.p(*lp[t]),F.p(*lp[u]),F.p(*bk[u],dp),F.p(*bk[t],dp)],6 if bl else 14,math.dist(lp[t],lp[u]),.9,rg)
        if hh[4]=='roller':
            for gx_ in(0,1):
                for gy_ in(0,1): X=(hh[1]-hh[0])/2; Y=(hh[3]-hh[2])/2; qd(dt,F,hh[0]+X*gx_,hh[0]+X*(gx_+1),y0+(hh[3]-y0)/2*gy_,y0+(hh[3]-y0)/2*(gy_+1),dp,1)
        else:
            bot=y0 if hh[4]=='door' else hh[2]; fl=rg.random()<.5; dt.face([F.p(*v,dp) for v in bk],[cell(back,abs(fl-min(1,max(0,(v[0]-hh[0])/(hh[1]-hh[0])))),min(1,max(0,(v[1]-bot)/(hh[3]-bot)))) for v in bk])
        if bl:
            r=hh[7]
            for x in(-.6,-.1,.45): tb(dt,F,[(hh[5]+x*r,hh[6]-r*.95,-.4),(hh[5]+x*r+rg.uniform(-.1,.1),hh[6]+r*.95,-.3)],.05,8)
            for y in(-.35,.35): tb(dt,F,[(hh[5]-r,hh[6]+y*r,-.32),(hh[5]+r,hh[6]+y*r+rg.uniform(-.2,.2),-.36)],.05,8)
            tb(dt,F,[(hh[5]+.3*r,hh[6]-.3*r,-.35),(hh[5]+.45*r,hh[6]-.4*r,.1),(hh[5]+.4*r,hh[6]-.8*r,.3)],.05,8)
            if hh[6]<9 and street and not blocked(o+U*hh[5],N,1,1.5):
                for _ in range(5): lump(dt,F,hh[5]+rg.gauss(0,r*.7),1.1,.12+abs(rg.gauss(0,.2)),rg.choice([.12,.16,.22]),6 if m!='WallBrick' else 11,rg)
    if c1:
        j=corner[(i,1)]; U2=(P[j][1]-P[j][0]).normalized(); hi=min(y1,P[j][4]); lo=max(y0,P[j][3]); ed=edge(b,lo,hi); A=lambda y,q:(b.x-U.x*q,y,b.y-U.y*q); C=lambda y,q:(b.x+U2.x*q,y,b.y+U2.y*q)
        for (ya,qa),(yb,qb) in zip(ed,ed[1:]): mb.face([A(ya,qa),C(ya,qa),C(yb,qb),A(yb,qb)],[uv(L-qa,ya),uv(L+qa,ya),uv(L+qb,yb),uv(L-qb,yb)])
    # ---- where the wall meets the ground: a broken plinth and a drift of dirt and grit against it
    if street:
        doors=[(hh[0]-.45,hh[1]+.45) for hh in holes if hh[4] in('door','roller','gate')]; x=0.0; ph=rg.uniform(.7,1.3) if not low else .5; pz=.20
        nx_=max(1,round(L/2.6)); xs=[0]+[L*(q+rg.uniform(-.28,.28))/nx_ for q in range(1,nx_)]+[L]; wd=[rg.uniform(.75,1.7) for _ in xs]; ht=[rg.uniform(.10,.26) for _ in xs]; tp=[ph+rg.uniform(-.12,.12) for _ in xs]; zz=[pz+rg.uniform(-.05,.04) for _ in xs]
        for d0,d1 in doors:
            for e_ in(d0,d1):
                if .3<e_<L-.3:
                    near_=min(range(len(xs)),key=lambda t:abs(xs[t]-e_))
                    if abs(xs[near_]-e_)<.5 and 0<near_<len(xs)-1: xs[near_]=e_
                    else: at_=next(t for t in range(len(xs)) if xs[t]>e_); [l_.insert(at_,v_) for l_,v_ in((xs,e_),(wd,wd[at_-1]),(ht,ht[at_-1]),(tp,tp[at_-1]),(zz,zz[at_-1]))]
        nx_=len(xs)-1; on=[False]*(nx_+2)
        for q in range(nx_):
            mid=(xs[q]+xs[q+1])/2; on[q+1]=not blocked(o+U*mid,N,1.0,1.5) and not any(d0-.02<mid<d1+.02 for d0,d1 in doors) and not(rg.random()<.06 and not low and xs[q+1]-xs[q]>1.2)
        if not c0: wd[0]=1.1; ht[0]=.18
        if not c1: wd[-1]=1.1; ht[-1]=.18
        for q in range(nx_):
            p,r=xs[q],xs[q+1]; mid=(p+r)/2; dr=any(d0-.02<mid<d1+.02 for d0,d1 in doors)
            if blocked(o+U*mid,N,1.0,1.5): continue
            e0=-.0 if q or not c0 else -wd[0]*.7; e1=.0 if q+1<nx_ or not c1 else wd[-1]*.7       # carry it round outside corners
            k0,k1=(rg.random()*.45,0); f=.45; cc=lambda u,v:cell(13,k0+u*f,v*.42+.05)
            dt.face([F.p(p+e0,1.015,wd[q]),F.p(r+e1,1.015,wd[q+1]),F.p(r,1+ht[q+1],-ex),F.p(p,1+ht[q],-ex)],[cc(0,0),cc(1,0),cc(1,1),cc(0,1)])
            if dr: continue
            if not on[q+1]:
                if rg.random()<.8: [lump(dt,F,mid+rg.uniform(-.5,.5),1.08,.35+rg.uniform(-.1,.3),rg.choice([.13,.18,.25]),rg.choice([6,14]),rg) for _ in range(3)]
                continue
            for x_,t_,g_,nb_,s_ in((p,tp[q],zz[q],on[q],-1),(r,tp[q+1],zz[q+1],on[q+2],1)):
                if not nb_ and (ex or (not(s_<0 and q==0) and not(s_>0 and q==nx_-1))): e_=[F.p(x_,1,-ex),F.p(x_,1,g_),F.p(x_,1+t_,g_),F.p(x_,1+t_+.16,-ex)]; quad(dt,e_ if s_<0 else e_[::-1],14,.3,1.1,rg)
            t0,t1=tp[q],tp[q+1]; g0,g1=zz[q],zz[q+1]; pk=14
            quad(dt,[F.p(p,1,g0),F.p(r,1,g1),F.p(r,1+t1,g1),F.p(p,1+t0,g0)],pk,r-p,1.1,rg); quad(dt,[F.p(p,1+t0,g0),F.p(r,1+t1,g1),F.p(r,1+t1+.16,-ex),F.p(p,1+t0+.16,-ex)],pk,r-p,.35,rg)
        for q in range(int(L/15)+(rg.random()<.5)):
            x=rg.uniform(.8,max(.9,L-.8))
            if blocked(o+U*x,N,1,1.5) or any(d0<x<d1 for d0,d1 in doors): continue
            for _ in range(rg.randint(3,6)): z=abs(rg.gauss(0,.24)); s_=rg.choice([.10,.13,.18,.26])*(1.1-z); (z<.55) and lump(dt,F,max(.2,min(L-.2,x+rg.gauss(0,.8))),1.05+s_*.3,z+.2,s_,rg.choice([6,6,14,11]),rg)
    if not low and y1>24:       # the top edge: a moulding in stretches, bitten away here and there
        big=.55 if st in('town','arch','mill') else .26
        def mould(Fm,x0,x1,yt,caps):
            nx_=max(1,round((x1-x0)/7)); xs=[x0+(x1-x0)*q/nx_ for q in range(nx_+1)]; bt=[1 if rg.random()>.2 else rg.uniform(.15,.6) for _ in xs]; bt[0]=bt[-1]=1; y=yt-.8
            pr=lambda x,t:[Fm.p(x,y-.12,0),Fm.p(x,y+.28,.16*t),Fm.p(x,y+.42,big*t),Fm.p(x,y+.86-.4*(1-t),big*t),Fm.p(x,y+.9,-.5)]
            for q in range(nx_):
                b0,b1=bt[q],bt[q+1]; A_,B_=pr(xs[q],b0),pr(xs[q+1],b1)
                for v in range(4): quad(dt,[A_[v],B_[v],B_[v+1],A_[v+1]],6 if min(b0,b1)<.6 else 14,5,.5 if v<3 else 1.0,rg)
            if caps:
                for x,r_ in((x0,1),(x1,-1)): p_=pr(x,1)[::-r_]; dt.face(p_,[cell(14,.2+.1*v,.3+.1*(v%2)) for v in range(5)])
        mould(F,xa,xb,y1+dh,ex or dh); mL and mould(F0,0,xa,y1,0); mR and mould(F0,xb,L,y1,0)
    if full:
        if st in('town','mill','arch') and rg.random()<.7:      # a course between the floors
            x=xa; y=12.08
            while x<xb-.1:
                r=min(xb,x+rg.uniform(4,7)); 
                if rg.random()>.12 and not blocked(o+U*((x+r)/2),N,y,y+.5): 
                    cut=[(max(x,hh[0]-.4),min(r,hh[1]+.4)) for hh in holes if hh[2]<y+.7 and hh[3]>y-.2 and hh[0]<r and hh[1]>x]
                    if not cut: bx(dt,F,x,r,y,y+.42,-.02,.2,14,'z- x- x+',rng=rg)
                x=r
        if ex: lastex=(i,k)
        if n>1 and k>0 and not ex and lastex!=(i,k-1) and not blocked(o,N,1.2,24):             # what stands between two buildings
            w_=rg.choice([.5,.8]); [bx(dt,F,-w_,w_,1+23*q/5,1+23*(q+1)/5,-.05,.26,14 if rg.random()<.5 else 6,'z- y- y+',rng=rg) for q in range(5)]
        if L>9 and street:
            if rg.random()<.62:
                for t_ in range(10):
                    x=[1.35+mL,L-1.35-mR][t_] if t_<2 else rg.uniform(1,L-1)
                    if clear(x-.35,x+.35,1.2,23,.2): tb(dt,F,[(x,1.3,.17),(x,23.4,.17)],.16,rg.choice([8,9]),5); [bx(dt,F,x-.25,x+.25,y,y+.16,-.02,.36,9,'z-',rng=rg) for y in(2.4,9.5,17)]; keep.append((x-.3,x+.3,1,23.5)); break
            if L>15 and rg.random()<.45:
                y=rg.uniform(11.4,12.8)
                for _ in range(8):
                    x=rg.uniform(6.5,max(6.6,L-6.5)); l=rg.uniform(3.5,6)
                    if clear(x-l,x+l,y-.6,y+.4,.1):
                        for d in(0,.2): tb(dt,F,[(x-l+2*l*t/4,y+d-(.45-d)*(t%2),.1) for t in range(5)],.045,5)
                        break
            for _ in range(6):
                x=rg.uniform(2,L-2)
                if rg.random()<.4 and clear(x-1.6,x+2.8,4.6,8.0): 
                    w_=1.1; g=rg.randrange(4); u0,v0=(g%2)*.5,(g//2)*.5
                    for q in range(rg.choice([1,2,3])): X=x-1.2+q*1.25; Y=5.1+rg.uniform(-.1,.2); g=(g+1)%4; u0,v0=(g%2)*.5,(g//2)*.5; dt.face([F.p(X,Y,.03),F.p(X+1.1,Y,.03),F.p(X+1.1,Y+1.7,.03),F.p(X,Y+1.7,.03)],[cell(10,u0+.02,v0+.02),cell(10,u0+.48,v0+.02),cell(10,u0+.48,v0+.48),cell(10,u0+.02,v0+.48)])
                    keep.append((x-1.4,x+2.6,4.8,7.4)); break
            for _ in range(5):
                x=rg.uniform(2,L-2)
                if rg.random()<.3 and clear(x-.8,x+.8,4.8,7.4): bx(dt,F,x-.5,x+.5,5.0,6.5,-.02,.34,9,'z-',rng=rg); tb(dt,F,[(x-.2,6.5,.12),(x-.2,11,.12)],.07,9); keep.append((x-.6,x+.6,4.4,11)); break
# ---- broken wall tops, floor plates and bars over the inner streets
def on_outer(x,z): return x<-138 or x>138 or z<-494 or z>-136
for i,p in enumerate(P):
    a,b,N,y0,y1,low=p; L=(b-a).length; mid=(a+b)/2; rg=random.Random(i*13+5)
    if low or y1<24.5 or y1>26 or on_outer(mid.x-N.x*3,mid.y-N.y*3) or L<7.5 or rg.random()<.32: continue
    U=(b-a).normalized(); F=Fr(a-N*.75,U,N); st,ti=sty[find(i)]; Q=STYLE[st]; mb=shells[(Q['m'],Q['tints'][ti%len(Q['tints'])])+zone2(mid)]; dt=DET[zone(mid)]; TW=48 if Q['m']=='WallPlaster' else 24; uo=rg.random(); T=.55
    x=rg.uniform(.2,2.5); h=rg.uniform(.5,2.5); pv=0; uv=lambda x,y:(x/TW+uo,(y-18)/24)
    while x<L-1.5:
        if rg.random()<.10 and pv<2:            # a gap
            x+=rg.uniform(3,9); h=rg.uniform(.4,1.5); pv=0; continue
        w=min(rg.uniform(1.3,3.1),L-.2-x); h=max(.35,min(8.5,h+rg.choice([-2.4,-1.2,-.6,.5,.9,1.6,2.6]))); a0,a1=25+max(.3,h+rg.uniform(-.25,.25)),25+max(.3,h+rg.uniform(-.25,.25)); X=x+w; dd=next((d for a_,b_,d in DH[i] if a_-.1<=x+w/2<=b_+.1),0); Y0=24.9+dd; a0+=dd; a1+=dd
        mb.face([F.p(x,Y0,T),F.p(X,Y0,T),F.p(X,a1,T),F.p(x,a0,T)],[uv(x,Y0),uv(X,Y0),uv(X,a1),uv(x,a0)]); mb.face([F.p(X,Y0,-T),F.p(x,Y0,-T),F.p(x,a0,-T),F.p(X,a1,-T)],[uv(X,Y0),uv(x,Y0),uv(x,a0),uv(X,a1)]); mb.face([F.p(x,a0,T),F.p(X,a1,T),F.p(X,a1,-T),F.p(x,a0,-T)],[uv(x,a0),uv(X,a1),uv(X,a1+1),uv(x,a0+1)])
        mb.face([F.p(x,Y0,-T),F.p(x,Y0,T),F.p(x,a0,T),F.p(x,a0,-T)],[uv(x,Y0),uv(x+1,Y0),uv(x+1,a0),uv(x,a0)]); mb.face([F.p(X,Y0,T),F.p(X,Y0,-T),F.p(X,a1,-T),F.p(X,a1,T)],[uv(X,Y0),uv(X+1,Y0),uv(X+1,a1),uv(X,a1)])
        if h>1 and rg.random()<.22:
            for q in range(2): X_=x+w*(q+.5)/2; tb(dt,F,[(X_,a0-.4,0),(X_+rg.uniform(-.1,.1),a0+.8,0),(X_+rg.uniform(-.7,.7),a0+rg.uniform(1.1,2),rg.uniform(-.6,.6))],.05,8)
        pv=h; x=X
    if L>14 and rg.random()<.5:                 # a floor plate torn off over the street, above everyone
        x=rg.uniform(4,L-4); c=[(-3.6,0),(-3.6,1.7),(-2.4,2.3),(-1.4,1.9),(-.3,2.9),(.9,2.2),(2.1,2.7),(3.6,1.4),(3.6,0)]; c=[(p_+rg.uniform(-.2,.2),q_*rg.uniform(.85,1.2)) for p_,q_ in c]
        dt.face([F.p(x+p_,25.6,q_) for p_,q_ in c],[cell(6,(p_+4)/8,q_/4) for p_,q_ in c]); dt.face([F.p(x+p_,25.05,q_) for p_,q_ in c[::-1]],[cell(6,(p_+4)/8,q_/4) for p_,q_ in c[::-1]])
        for (p_,q_),(p2,q2) in zip(c,c[1:]): quad(dt,[F.p(x+p_,25.05,q_),F.p(x+p2,25.05,q2),F.p(x+p2,25.6,q2),F.p(x+p_,25.6,q_)],6,1.5,.5,rg)
        for p_,q_ in c[1:-1]: l=rg.uniform(.6,1.6); tb(dt,F,[(x+p_,25.3,q_-.1),(x+p_+rg.uniform(-.2,.2),25.25,q_+l*.4),(x+p_+rg.uniform(-.4,.4),25.3-l*rg.uniform(.3,.9),q_+l*.55)],.05,8)
# faces that lie flat: roofs, sills, undersides
roof=collections.defaultdict(MB)
for w in walls:
    s=polysign(w.poly); pl=w.poly if s<0 else w.poly[::-1]; c=sum(w.poly,Vector((0,0)))/len(w.poly); mb=roof[zone2(c)]; ry=w.y1-(0 if w.low else .008*w.i); mb.face([(p.x,ry,p.y) for p in pl],[(p.x/24,-p.y/24) for p in pl])
    if w.y0>1.6: mb.face([(p.x,w.y0,p.y) for p in pl[::-1]],[(p.x/24,-p.y/24) for p in pl[::-1]])
# ---------------------------------------------------------------- the catwalk and the ramps
def hidden(q,me,y):
    return any(inpoly(w.poly,q.x,q.y,.02) and w.y0<=y<=w.y1 for w in walls) or any(d is not me and inpoly(d.poly,q.x,q.y,.02) and not(getattr(d,'r',None) and d.r['kind'] in('W','PW')) for d in decks)
rg=random.Random(44)
def footing(dt,F,x0,x1):        # grit against anything that stands on the ground
    n=max(1,round((x1-x0)/2.4)); xs=[x0+(x1-x0)*q/n for q in range(n+1)]; w=[rg.uniform(.6,1.4) for _ in xs]; h=[rg.uniform(.1,.24) for _ in xs]; h[0]=h[-1]=.03
    for q in range(n): k=rg.random()*.5; dt.face([F.p(xs[q],1.015,w[q]),F.p(xs[q+1],1.015,w[q+1]),F.p(xs[q+1],1+h[q+1],0),F.p(xs[q],1+h[q],0)],[cell(13,k,.05),cell(13,k+.45,.05),cell(13,k+.45,.45),cell(13,k,.45)])
def stepped(d): return getattr(d,'r',None) and d.r['kind'] in('W','PW') and d.r['mat']=='Diam'
for d in decks:
    flat=not(getattr(d,'r',None) and d.r['kind'] in('W','PW')); sg=polysign(d.poly)
    if flat:
        for i in range(len(d.poly)):
            a,b=d.poly[i],d.poly[(i+1)%len(d.poly)]; e=(b-a).normalized(); N=Vector((e.y,-e.x))*sg; U=Vector((N.y,-N.x)); a,b=(a,b) if (b-a).dot(U)>0 else (b,a); L=(b-a).length; nb=max(1,round(L/6.4)); F=Fr(a,U,N); dt=DET[zone((a+b)/2)]; m=BR[zone2((a+b)/2)]; H=d.y1; w=L/nb
            def runs(x0,x1): return hidden(a+U*((x0+x1)/2)+N*.5,d,5)
            for q in range(nb):
                x0,x1=w*q,w*(q+1)
                if runs(x0,x1): bq(m,[F.p(x0,1),F.p(x1,1),F.p(x1,H-.05),F.p(x0,H-.05)],x0,1,w,H-1.05); continue
                bx(dt,F,x0+.02,x1-.02,H-.55,H+.05,-.75,.24,14,'z-' if rg.random()<.5 else 'z- x- x+',rng=rg)            # worn stone coping, tells you where the edge is
                bb(m,F,x0,x1,H-.95,H-.55,0,.12,'z- x- x+ y+')
                for x_ in([x0] if q else [x0+.45])+([x1-.45] if q==nb-1 else []): bb(m,F,x_-.45,x_+.45,1.75,H-.95,0,.24,'z- y- y+',k=x_); bx(dt,F,x_-.55,x_+.55,1,1.75,0,.36,14,'z- y-',rng=rg)
                footing(dt,F,x0,x1); wl=lambda a_,b_,c_,d_:b_-a_>.01 and d_-c_>.01 and bq(m,[F.p(a_,c_,0),F.p(b_,c_,0),F.p(b_,d_,0),F.p(a_,d_,0)],a_,c_,b_-a_,d_-c_)
                if w<4.2: wl(x0,x1,1,H-.55); continue
                cx=(x0+x1)/2; k=[1,0,1,2][(q+i)%4] if nb>2 else 0; hw=min(1.9,w/2-1.05); sp_=7.3; T_=7.92; rs=T_-sp_; Rb=(hw*hw+rs*rs)/(2*rs); cb=T_-Rb; an=math.asin(hw/Rb)
                def ground_free(): return not any(r['folder']=='Cover' and abs((a+U*cx+N*z_).x-r['pos'][0])<r['size'][0]/2+1.5 and abs((a+U*cx+N*z_).y-r['pos'][2])<r['size'][2]/2+1.5 for r in rows for z_ in(1.5,4)) and not any(d_ is not d and inpoly(d_.poly,(a+U*(cx+t_)+N*z_).x,(a+U*(cx+t_)+N*z_).y) for d_ in decks+walls for z_ in(1.5,4,6.5) for t_ in(-hw,hw))
                if k==1 or not ground_free(): wl(x0,x1,1,H-.55); continue
                n_=6; A_=[(cx+Rb*math.cos(pi/2-an+2*an*t/n_),cb+Rb*math.sin(pi/2-an+2*an*t/n_)) for t in range(n_+1)]; R_=hw
                wl(x0,cx-R_,1,H-.55); wl(cx+R_,x1,1,H-.55); wl(cx-R_,cx+R_,T_,H-.55); OPN.append(dict(kind='gate',back=5,w=2*hw,y0=1.0,y1=T_,x=cx,L=L,seg=[900+i,q],st='catwalk',p=list(F.p(cx,0,0)),U=[U.x,U.y],N=[N.x,N.y],base=1))
                for t in range(n_): p_,q_=A_[t],A_[t+1]; c_=(cx+R_,T_) if t<n_/2 else (cx-R_,T_); m.face([F.p(*c_),F.p(*q_),F.p(*p_)],[(v[0]/BT,v[1]/BT) for v in(c_,q_,p_)])
                archring(m,F,cx,cb,Rb,.5,.14,8,rg,pi/2-an,pi/2+an,zi=-.8); [(bb(m,F,x,x+.55,1.9,sp_-.3,0,.14,'z- y- y+'),bx(dt,F,x-.05,x+.6,1,1.9,0,.2,14,'z- y-',rng=rg),bx(dt,F,x-.05,x+.6,sp_-.3,sp_+.12,0,.2,14,'z-',rng=rg)) for x in(cx-R_-.55,cx+R_)]
                for x,s_ in((cx-R_,1),(cx+R_,-1)): p_=[F.p(x,1,.14),F.p(x,1,-.8),F.p(x,sp_,-.8),F.p(x,sp_,.14)]; bq(m,p_ if s_>0 else [p_[1],p_[0],p_[3],p_[2]],0,1,.94,sp_-1)
                pts=[(cx-R_,1.0),(cx+R_,1.0)]+A_
                if k==0: dt.face([F.p(x,y,-.8) for x,y in pts],[cell(5,.5+(x-cx)/(2*R_)*.9,(y-1)/(T_-1)*.95) for x,y in pts]); gate(dt,F,cx,R_,sp_,-.34,rg,1.0,True,q%8>3,(Rb,cb,an))
                else:           # plank doors on iron straps
                    pd=lambda x,y:cell(12,min(1,max(0,.5+(x-cx)/(2*R_)*.98)),(y-1)/(T_-1)*.95); dt.face([F.p(x,y,-.5) for x,y in pts],[pd(x,y) for x,y in pts]); bx(dt,F,cx-.06,cx+.06,1,T_-.05,-.5,-.42,8,'z- y- y+',rng=rg)
                    for y in(2.3,6.2): [bx(dt,F,a_,b_,y,y+.24,-.5,-.43,8,'z-',rng=rg) for a_,b_ in((cx-R_,cx-.35),(cx+.35,cx+R_))]
                    for x in(cx-.3,cx+.3): tb(dt,F,[(x,4.9,-.42),(x,4.7,-.34),(x,4.2,-.34),(x,4.0,-.42)],.035,8)
        continue
    top=[v for v in d.V if v.y>d.y1-.05]; t0,t1=max(((p,q) for p in top for q in top),key=lambda c:(c[0]-c[1]).length); lowv=[v for v in d.V if v.y<d.y0+.05]; mt=(t0+t1)/2; toe=sorted(lowv,key=lambda v:-abs((v-mt).dot((t1-t0).normalized().cross(Vector((0,1,0))))))[:2]; mb_=(toe[0]+toe[1])/2
    run=mt-mb_; W_=(t1-t0).length; f=Vector((run.x,run.z)); RL=f.length; f.normalize(); rise=d.y1-d.y0; N=-f; U=Vector((N.y,-N.x)); g0=Vector((mb_.x,mb_.z)); F=Fr(g0-U*(W_/2),U,N); dt=DET[zone(g0)]; m=BR[zone2(g0)]
    side_open={s_:not hidden(g0+f*(RL*.55)+U*s_*(W_/2+.5),d,1.6) for s_ in(-1,1)}
    if stepped(d):          # a brick-paved ramp: stone ribs across for grip, stone kerbs, an iron drain at the foot
        tl=math.hypot(RL,rise); T=Matrix.Translation((0,d.y0,0)).to_4x4()@Matrix.Rotation(math.atan2(rise,RL),4,'X'); n=max(3,round(tl/2.3))
        for k in range(1,n):
            zc=-(tl*k/n+rg.uniform(-.08,.08)); x=.62
            while x<W_-.7:
                x1=min(W_-.62,x+rg.uniform(1.5,3.0)); x1=W_-.62 if W_-.62-x1<.7 else x1; dp=rg.choice([0,0,.015,.03]); rg.random()<.94 and bx(dt,F,x+.03,x1-.03,-.12,.07-dp,zc-.19,zc+.19,14,'y-',T=T,rng=rg); x=x1
        for s_,x0,x1 in((-1,-.10 if side_open[-1] else 0,.62),(1,W_-.62,W_+(.10 if side_open[1] else 0))):
            q=0
            while q<tl-.1: e_=min(tl,q+rg.uniform(2.0,3.4)); e_=tl if tl-e_<.8 else e_; bx(dt,F,x0,x1,-.42,rg.uniform(.11,.16),-e_+.02,-q-.02,14,'y-',T=T,rng=rg); q=e_
        bx(dt,F,.62,W_-.62,-.12,.05,-tl,-tl+.5,14,'y- x- x+',T=T,rng=rg)
        bx(dt,F,.0,W_,1.0,1.05,.05,.95,8,'y-',rng=rg); nq=int(W_/.55)                                      # drain
        for q in range(nq): x=W_*(q+.5)/nq; bx(dt,F,x-.17,x+.17,1.05,1.052,.18,.82,5,'z- z+ x- x+ y-',rng=rg)
        footing(dt,Fr(g0-U*(W_/2)+N*.95,U,N),0,W_)
        for s_ in(-1,1):
            if not side_open[s_]: continue
            Ns=U*s_; Us=Vector((Ns.y,-Ns.x)); up_=Us.dot(f)>0; Fs=Fr(g0+Ns*(W_/2)+(Vector((0,0)) if up_ else f*RL),Us,Ns); X=lambda l:l if up_ else RL-l; ha=lambda l:1+rise*l/RL
            c=max(1,int(RL/5.2))
            for q in range(1,c+1):
                l=RL*q/c-.45; Hh=ha(l-.45)-.42; x0,x1=sorted((X(l-.45),X(l+.45))); Hh>1.9 and (bb(m,Fs,x0,x1,1.6,Hh,0,.24,'z- y-',k=q),bx(dt,Fs,x0-.1,x1+.1,1,1.6,0,.36,14,'z- y-',rng=rg))
            if False:           # a low store under the high end
                cx=X(RL-RL/c*.5-.45); R_=1.35; cy=3.7; pts=[(cx-R_,1.0),(cx+R_,1.0)]+[(cx+R_*math.cos(pi*t/8),cy+R_*math.sin(pi*t/8)) for t in range(9)]; dt.face([Fs.p(x,y,.03) for x,y in pts],[cell(5,.5+(x-cx)/3,(y-1)/4.2) for x,y in pts]); archring(m,Fs,cx,cy,R_,.55,.24,8,rg); [bb(m,Fs,x,x+.55,1,cy,0,.24,'z- y- y+') for x in(cx-R_-.55,cx+R_)]; gate(dt,Fs,cx,R_,cy,.12,rg,1.0,True,False)
            footing(dt,Fs,0,RL)
    else:                   # the way up to the patio: tiled, brick kerbs, glazed strips across
        tl=math.hypot(RL,rise); T=Matrix.Translation((0,d.y0,0)).to_4x4()@Matrix.Rotation(math.atan2(rise,RL),4,'X')
        class S_: pass
        RF=S_(); RF.p=lambda x,y,z:tuple((F.M@T)@Vector((x,y,z)))
        for x0,x1 in((0,.7),(W_-.7,W_)):
            q=0
            while q<tl-.1: e_=min(tl,q+rg.uniform(2.5,4)); bb(m,RF,x0,x1,-.3,rg.uniform(.09,.15),-e_+.02,-q-.02,'y-',True); q=e_
        bb(m,RF,.7,W_-.7,-.1,.035,-.62,.02,'z- y- x- x+',True); bb(m,RF,.7,W_-.7,-.1,.035,-tl,-tl+.62,'z- y- x- x+',True)
        for zc in(tl*.34,tl*.67):
            nq=round((W_-1.4)/1.5); wq=(W_-1.4)/nq
            for q in range(nq):
                if rg.random()<.93: x=.7+q*wq; v=rg.randrange(3)/3; PA.face([RF.p(x,.03,-zc+.5),RF.p(x+wq,.03,-zc+.5),RF.p(x+wq,.03,-zc-.5),RF.p(x,.03,-zc-.5)],[cell(2,0,v+.005),cell(2,.5,v+.005),cell(2,.5,v+.328),cell(2,0,v+.328)])
        footing(dt,F,0,W_)
        for s_,x in((-1,0),(1,W_)):
            if side_open[s_]: Ns=U*s_; Us=Vector((Ns.y,-Ns.x)); footing(dt,Fr(g0+Ns*(W_/2)+(Vector((0,0)) if Us.dot(f)>0 else f*RL),Us,Ns),0,RL)
# ---- the two doorways on B: round heads
for F,ox,ux,uv,mb in LINTEL:
    zs=F.p(0,0,0)[2]; m=BR[zone2(Vector((95,-425)))]; dt=DET[zone(Vector((95,-425)))]
    for wa,wb in((80.0,92.215),(98.005,110.0)):
        x0,x1=sorted(((wa-ox)*ux,(wb-ox)*ux)); R_=(x1-x0)/2; cx=(x0+x1)/2; cy=21-R_; n_=16; A_=[(cx+R_*math.cos(pi*t/n_),cy+R_*math.sin(pi*t/n_)) for t in range(n_+1)]
        for (p,q),cn in[((A_[t],A_[t+1]),(x1,21) if t<n_/2 else (x0,21)) for t in range(n_)]:      # the corners filled in, same wall
            tr=[cn,q,p]; ar=(tr[1][0]-tr[0][0])*(tr[2][1]-tr[0][1])-(tr[1][1]-tr[0][1])*(tr[2][0]-tr[0][0]); tr=tr if ar>0 else tr[::-1]; mb.face([F.p(x,y) for x,y in tr],[uv(x,y) for x,y in tr])
        archring(m,F,cx,cy,R_,.95,.14,n_,rg,zi=-F.ex-.02)
        for x in(x0-.95,x1): bb(m,F,x,x+.95,1.9,cy-.45,-F.ex,.14,'z- y- y+',True); bx(dt,F,x-.1,x+1.05,cy-.45,cy,-F.ex,.24,14,'z-',rng=rg); bx(dt,F,x-.08,x+1.03,1,1.9,-F.ex,.24,14,'z- y-',rng=rg)
        k=[(cx-.42,21-.12),(cx+.42,21-.12),(cx+.62,22.25),(cx-.62,22.25)]; dt.face([F.p(x,y,.3) for x,y in k],[cell(14,x_,y_) for x_,y_ in((.1,.1),(.3,.1),(.35,.4),(.05,.4))])      # keystone
        for t in range(4): p,q=k[t],k[(t+1)%4]; quad(dt,[F.p(*q,.3),F.p(*p,.3),F.p(*p,-.05),F.p(*q,-.05)],14,1.2,.35,rg)
        if F.N.y>0:         # the vault between the two faces, once
            for t in range(n_):
                p,q=A_[t],A_[t+1]
                for z0,z1 in((0,-5-F.ex),(-5-F.ex,-10-2*F.ex)): m.face([F.p(*p,z1),F.p(*p,z0),F.p(*q,z0),F.p(*q,z1)],[(z1/BT,R_*pi*t/n_/BT),(z0/BT,R_*pi*t/n_/BT),(z0/BT,R_*pi*(t+1)/n_/BT),(z1/BT,R_*pi*(t+1)/n_/BT)])
# raised concrete: the B platform's edge and grit round the low blocks
bs=solid([r for r in rows if r['name']=='BSite'][0])
for i in range(4):
    a,b=bs.poly[i],bs.poly[(i+1)%4]; sg=polysign(bs.poly); e=(b-a).normalized(); N=Vector((e.y,-e.x))*sg; U=Vector((N.y,-N.x)); a,b=(a,b) if (b-a).dot(U)>0 else (b,a); F=Fr(a,U,N); L=(b-a).length; dt=DET[zone((a+b)/2)]; q=0
    while q<L-.2:
        r=min(L,q+rg.uniform(3,5)); mid=a+U*((q+r)/2)+N*.4
        if not any(inpoly(w.poly,mid.x,mid.y) for w in walls) and not any(inpoly(solid(x_).poly,mid.x,mid.y) for x_ in rows if x_['folder']=='Cover'): 
            bb(BR[zone2(mid)],F,q+.02,r-.02,bs.y1-.5,bs.y1+.04,-.62,.14,'z- x- x+',True); bb(BR[zone2(mid)],F,q,r,1,bs.y1-.5,0,.03,'z- x- x+ y- y+')
            if not any(inpoly(d.poly,mid.x,mid.y) for d in decks): footing(dt,F,q,r)
        q=r
# ---------------------------------------------------------------- the patio on B
rg=random.Random(77); PY=3.4; pc=lambda k,a,b:cell(k,a,b)
def pq(p,k,u0=0,u1=1,v0=0,v1=1): PA.face(p,[pc(k,u0,v0),pc(k,u1,v0),pc(k,u1,v1),pc(k,u0,v1)])
def pb(F,x0,x1,y0,y1,z0,z1,k,skip='z-',T=None): box(PA,(x0,y0,z0),(x1,y1,z1),k,skip,'',False,F.M@T if T is not None else F.M,rg)
def flat(x0,x1,z0,z1,y,k): pq([(x0,y,z1),(x1,y,z1),(x1,y,z0),(x0,y,z0)],k)
def leaf(c,dr,up,l,w,k):        # one stiff leaf, two triangles, bent along the middle
    c,dr=Vector(c),Vector(dr).normalized(); s=dr.cross(Vector(up)); s=s.normalized() if s.length>1e-3 else Vector((1,0,0)); n=s.cross(dr); m_=c+dr*l*.5+n*l*.10; PA.face([c,m_+s*w*.5,c+dr*l,m_-s*w*.5],[pc(k,.5,0),pc(k,1,.5),pc(k,.5,1),pc(k,0,.5)])
def bush(c,rad,n,k,l=.55,flower=0,hem=None):      # leaves lying over a rounded mass, all facing out
    for _ in range(n):
        v=Vector((rg.gauss(0,1),rg.gauss(0,1),rg.gauss(0,1))).normalized()
        if hem and v.dot(Vector(hem))<-.1: v=-v
        p=Vector(c)+Vector((v.x*rad[0],v.y*rad[1],v.z*rad[2]))*rg.uniform(.75,1); t=v.cross(Vector((rg.random()-.5,rg.random()-.5,rg.random()-.5))).normalized(); q=9 if rg.random()<flower else k; L_=l*rg.uniform(.7,1.3); s=v.cross(t); PA.face([p-t*L_*.5,p+s*L_*.36+v*.06,p+t*L_*.5+v*.03,p-s*L_*.36+v*.06][::-1],[pc(q,.5,0),pc(q,1,.5),pc(q,.5,1),pc(q,0,.5)][::-1])
def turned(c,prof,k,n=8,cap=None):      # something round, from (radius, height) pairs
    for (r0,h0),(r1,h1) in zip(prof,prof[1:]):
        for j in range(n): a,b=2*pi*j/n,2*pi*(j+1)/n; e=lambda r,h,t:(c[0]+r*math.cos(t),c[1]+h,c[2]+r*math.sin(t)); PA.face([e(r0,h0,b),e(r0,h0,a),e(r1,h1,a),e(r1,h1,b)],[pc(k,j/n,max(0,min(1,h0/2))),pc(k,(j+1)/n,max(0,min(1,h0/2))),pc(k,(j+1)/n,max(0,min(1,h1/2))),pc(k,j/n,max(0,min(1,h1/2)))])
    if cap: r,h,kk=cap; PA.face([(c[0]+r*math.cos(-2*pi*j/n),c[1]+h,c[2]+r*math.sin(-2*pi*j/n)) for j in range(n)],[pc(kk,.5+.45*math.cos(2*pi*j/n),.5+.45*math.sin(2*pi*j/n)) for j in range(n)])
def pot(x,z,s,plant,glazed=False,y=PY):
    turned((x,y,z),[(.42*s,0),(.62*s,.55*s),(.60*s,1.0*s),(.72*s,1.02*s),(.72*s,1.2*s),(.58*s,1.2*s),(.56*s,1.08*s)],11 if glazed else 0,8,(.57*s,1.08*s,8)); c=(x,y+1.08*s,z)
    if plant=='agave':
        for q in range(11): t=q*2.4; e=.35+.075*q; leaf(c,(math.cos(t),e*1.3,math.sin(t)),(0,1,0),s*rg.uniform(.95,1.25),.32*s,3 if q%3 else 10)
    elif plant=='cactus': turned(c,[(.20*s,0),(.27*s,.4*s),(.27*s,1.3*s),(.16*s,1.55*s),(.02,1.62*s)],10,6); turned((x+.38*s,c[1]+.55*s,z),[(.13*s,0),(.15*s,.5*s),(.02,.62*s)],10,5); turned((x-.34*s,c[1]+.75*s,z+.06),[(.12*s,0),(.13*s,.4*s),(.02,.5*s)],10,5)
    else: bush((x,y+1.75*s,z),(.62*s,.62*s,.62*s),46,4,.5*s,.28 if plant=='flower' else 0,(0,1,0))
def glaze(F,x0,x1,y0,y1,k,nx,ny):       # hand-sized tiles: each piece of the sheet is three by three of them
    for a_ in range(nx):
        for b_ in range(ny): X0,X1=x0+(x1-x0)*a_/nx,x0+(x1-x0)*(a_+1)/nx; Y0_,Y1_=y0+(y1-y0)*b_/ny,y0+(y1-y0)*(b_+1)/ny; pq([F.p(X0,Y0_,.05),F.p(X1,Y0_,.05),F.p(X1,Y1_,.05),F.p(X0,Y1_,.05)],k)
# floor: a glazed border, a star in the middle, a rug by the fountain
solidpt=lambda x,z:any(inpoly(w.poly,x,z,.1) for w in walls if w.y1>PY and w.y0<PY) or any(inpoly(solid(r).poly,x,z,.1) for r in rows if r['name']=='HalfCover')
for q in range(24):
    t=-398.5+1.5*q
    for x in(76.2,112.3):
        if t<-362.5 and not solidpt(x+.75,t+.75) and not solidpt(x+.1,t+.1): flat(x,x+1.5,t,t+1.5,PY+.025,2) if rg.random()<.95 else None
for q in range(24):
    x=77.7+1.5*q-.03*q
    if x>111: break
    for z in(-362.7,-399.0):
        if not solidpt(x+.75,z+.75): rg.random()<.95 and flat(x,x+1.47,z,z+1.5,PY+.025,2)
mx_,mz_=95.0,-374.5
for r0,r1,k in((4.4,5.2,2),):
    for j in range(16): a,b=2*pi*j/16,2*pi*(j+1)/16; e=lambda r,t:(mx_+r*math.cos(t),PY+.03,mz_+r*math.sin(t)); PA.face([e(r1,b),e(r1,a),e(r0,a),e(r0,b)],[pc(k,1,0),pc(k,0,0),pc(k,0,.33),pc(k,1,.33)])
for j in range(16):
    a,b=2*pi*j/16,2*pi*(j+1)/16; e=lambda r,t:(mx_+r*math.cos(t),PY+.03,mz_+r*math.sin(t)); ra,rb=(4.1,2.4) if j%2==0 else (2.4,4.1); PA.face([e(rb,b),e(ra,a),(mx_,PY+.03,mz_)],[pc(11 if j%4<2 else 14,.9,.1),pc(11 if j%4<2 else 14,.1,.1),pc(11 if j%4<2 else 14,.5,.9)])
flat(77.6,84.6,-379.4,-374.2,PY+.045,7)
# the house wall: glazed dado, wall fountain, lamps, climbing flowers
WF=Fr(Vector((75,-349)),Vector((0,-1)),Vector((1,0))); xa,xb=11.1,35.9; n_=8; w=(xb-xa)/n_
for q in range(n_): glaze(WF,xa+w*q,xa+w*(q+1),PY,PY+3.0,1,2,2); pb(WF,xa+w*q+.02,xa+w*(q+1)-.02,PY+3.0,PY+3.25,-.02,.18,14,'z- x- x+')
fx_=23.5; pts=[(fx_-2.1,PY+3.2),(fx_+2.1,PY+3.2)]+[(fx_+2.1*math.cos(pi*t/8),PY+5.2+2.1*math.sin(pi*t/8)) for t in range(9)]
PA.face([WF.p(x,y,.08) for x,y in pts],[pc(2,.5+(x-fx_)/4.4,(y-PY-3.2)/4.3) for x,y in pts]); archring(BR[zone2(Vector((75,-372)))],WF,fx_,PY+5.2,2.1,.55,.2,8,rg); [bb(BR[zone2(Vector((75,-372)))],WF,x,x+.55,PY,PY+5.2,0,.2,'z- y- y+') for x in(fx_-2.65,fx_+2.1)]
c=[(-2.1,0),(-2.1,.45),(-1.5,.8),(1.5,.8),(2.1,.45),(2.1,0)]
for (p0,q0),(p1,q1) in zip(c,c[1:]): pq([WF.p(fx_+p0,PY,q0),WF.p(fx_+p1,PY,q1),WF.p(fx_+p1,PY+1.7,q1),WF.p(fx_+p0,PY+1.7,q0)],1,0,min(1,math.dist((p0,q0),(p1,q1))/3),0,.6)
PA.face([WF.p(fx_+p*1.04,PY+1.72,q_*1.05) for p,q_ in c],[pc(14,.5+p*.2,.2+q_*.5) for p,q_ in c]); PA.face([WF.p(fx_+p*.84,PY+1.74,.08+q_*.74) for p,q_ in c],[pc(11,.5+p*.2,.2+q_*.5) for p,q_ in c]); pb(WF,fx_-.12,fx_+.12,PY+3.9,PY+4.1,.05,.6,12)
lamp(WF,16.6,PY+6.9); lamp(WF,30.4,PY+6.9)
for x,y0,y1,n in((12.6,7.5,14.6,80),(35.0,6.2,14.6,100)):
    for q in range(5): t=q/4; bush(WF.p(x+rg.uniform(-.5,.5)*(1-t),y0+(y1-y0)*t,.12),(.55,(y1-y0)/7.5,.9+.9*t),n//5,3,.62,.42,(1,0,0))
    tube(PA,[WF.p(x,PY,.15),WF.p(x+.25,PY+4,.15),WF.p(x-.1,10.5,.15),WF.p(x,14,.2)],.09,6,4)
WF_=WF; WF=Fr(WF_.o,WF_.U,WF_.N); WF.M=Matrix.Translation((0,-7.4,0))@WF_.M; WF.p=lambda x,y,z=0:WF_.p(x,y-7.4,z)      # three metres over the tiles, as you would build it
# timber pergola off the same wall, above everyone's sight; vines and faded cloth over it
PX0,PX1,OUT_=11.5,35.5,11.0
pb(WF,PX0,PX1,21.3,21.9,0,.45,6); pb(WF,PX0-.6,PX1+.6,21.35,21.95,OUT_-.9,OUT_-.4,6,'')
for q in range(9): x=PX0+.6+(PX1-PX0-1.2)*q/8; pb(WF,x-.17,x+.17,21.95,22.5,.05,OUT_+rg.uniform(.2,.6),6,'z-')
for q in range(5): z=1.4+q*2.05; pb(WF,PX0-.3,PX1+.3,22.5,22.68,z-.1,z+.1,6,'x- x+')
for x in(PX0+.6,(PX0+PX1)/2,PX1-.6): T=Matrix.Translation((x,19.7,0)).to_4x4()@Matrix.Rotation(math.atan2(OUT_-.7,1.75)-0,4,'X'); pb(WF,-.17,.17,0,math.hypot(OUT_-.7,1.75),-.17,.17,6,'y- y+',T)
for x0,x1 in((14.4,20.3),(26.2,32.0)):
    zz=[0.4+q*1.7 for q in range(7)]; yy_=[22.72-(.42 if q%2 else 0) for q in range(7)]
    for q in range(6):
        p=[WF.p(x0,yy_[q],zz[q]),WF.p(x1,yy_[q],zz[q]),WF.p(x1,yy_[q+1],zz[q+1]),WF.p(x0,yy_[q+1],zz[q+1])]; uv_=(0,1,0,.5); pq(p[::-1],5,1,0,.5,0); pq(p,5,0,1,0,.5)
for x in(12.6,23.4,35.0):
    for q in range(4): bush(WF.p(x+rg.uniform(-1,1),22.7,1.5+q*2.7),(1.3,.35,1.5),26,3,.7,.38,(0,1,0))
for q in range(8): x=PX0+rg.uniform(.5,PX1-PX0-.5); l=rg.uniform(.8,2.1); bush(WF.p(x,21.9-l/2,OUT_-.55),(.28,l/2,.28),12,3,.5,.35)
# strings of bulbs from the pergola to the houses across, rising from the pergola
for (x0,z0),(x1,z1) in(((85.6,-361.5),(142,-352)),((85.6,-372.5),(142,-372)),((85.6,-383.5),(142,-396))):
    if not any(inpoly(w.poly,x1+.6,z1) and w.y1>24 for w in walls): print('string has nothing to hang from',x1,z1); continue
    P_=[(x0+(x1-x0)*t/10,14.8+9.0*t/10-5.0*(t/10)*(1-t/10),z0+(z1-z0)*t/10) for t in range(11)]; tube(PA,P_,.035,12,3)
    for a_,b_ in zip(P_,P_[1:]):
        c=[(a_[i]+b_[i])/2 for i in range(3)]; turned((c[0],c[1]-.40,c[2]),[(.02,0),(.10,.07),(.105,.14),(.045,.24)],13,5); turned((c[0],c[1]-.17,c[2]),[(.05,0),(.05,.15)],12,4)
# pots, only in corners
for x,z,s,pl,g in((76.1,-383.9,1.25,'agave',0),(77.9,-384.15,.8,'cactus',1),(96.0,-399.0,1.2,'flower',1),(97.6,-399.25,.75,'agave',0),(114.0,-398.9,1.3,'bush',0),(112.4,-399.2,.8,'flower',1),(114.25,-397.2,.8,'cactus',0),(76.0,-361.1,1.15,'flower',0),(76.0,-362.9,.75,'agave',1)): pot(x,z,s,pl,g)
# the low block beside it: glazed panels, stone lip, tiled top
for (ax_,az_),(bx_,bz_) in(((75.0,-385.0),(95.0,-385.0)),((95.0,-385.0),(95.0,-400.0))):
    A_,B_=Vector((ax_,az_)),Vector((bx_,bz_)); U_=(B_-A_).normalized(); N_=Vector((0,1)) if az_==bz_ else Vector((1,0)); a_=A_ if U_.dot(Vector((N_.y,-N_.x)))>0 else B_; F=Fr(a_,Vector((N_.y,-N_.x)),N_); L=(B_-A_).length; n_=round(L/3); w=L/n_
    for q in range(n_): glaze(F,w*q,w*(q+1),PY,PY+2.95,1 if (q%2) else 2,2,2); e_=lambda x:F.p(x,0)[0]>94.9 and F.p(x,0)[2]>-385.1; x0,x1=w*q,w*(q+1); g_=.16 if az_==bz_ else -.72; pb(F,x0-(g_ if e_(x0) else 0),x1+(g_ if e_(x1) else 0),6.35,7.04,-.72,.16,14,'z-' if e_(x0) or e_(x1) else 'z- x- x+')
PATIO_TOP=MB(); PATIO_TOP.face([(75,7.02,-385.7),(94.3,7.02,-385.7),(94.3,7.02,-403),(75,7.02,-403)],[(x/12,-z/12) for x,z in((75,-385.7),(94.3,-385.7),(94.3,-403),(75,-403))])
# ---- the ground: patched, dusty, with drains and covers, so it never reads as one tile
PATCH=[MB(),MB()]; free=[(gx[i],gz[j]) for i in range(2,nx-2) for j in range(2,nz-2) if ground[i-2:i+3,j-2:j+3].all()]; rp=random.Random(91); done=[]; sites=[solid(r) for r in rows if r['name'] in('ASite','BSite') or r['folder']=='Spawns']
def okp(x,z,R): return not any(inpoly(d.poly,x+a,z+b) for d in decks+sites+[w for w in walls if w.low] for a in(-R,0,R) for b in(-R,0,R)) and all(math.hypot(x-p,z-q)>R+t+2 for p,q,t in done)
for _ in range(900):
    x,z=rp.choice(free); R=rp.choice([2.2,3.2,4.5,6.0])
    if len(done)>=46: break
    if not okp(x,z,R): continue
    done.append((x,z,R)); k=rp.random()<.45; n=11 if not k else 4; ph=rp.uniform(0,6.28) if not k else pi/4+rp.choice([0,.1]); el=rp.uniform(.6,1.2); pts=[(x+R*math.cos(ph-2*pi*q/n)*(1 if k else rp.uniform(.7,1.1)),z+R*el*math.sin(ph-2*pi*q/n)*(1 if k else rp.uniform(.7,1.1))) for q in range(n)]
    o_=(rp.random(),rp.random()); ca,sa=math.cos(ph),math.sin(ph); PATCH[0 if k else 1].face([(p,1.03,q) for p,q in pts][::1],[((p*ca-q*sa)/24+o_[0],(p*sa+q*ca)/24+o_[1]) for p,q in pts])
for _ in range(16):
    x,z=rp.choice(free)
    if okp(x,z,1.5): done.append((x,z,1.3)); n=8; c_=rp.random()<.5; r_=1.1; q_=[(x+r_*math.cos(-2*pi*q/n),1.045,z+r_*math.sin(-2*pi*q/n)) for q in range(n)] if c_ else [(x-1.2,1.045,z+.8),(x+1.2,1.045,z+.8),(x+1.2,1.045,z-.8),(x-1.2,1.045,z-.8)]; DET[zone(Vector((x,z)))].face(q_,[cell(8,.5+.3*math.cos(2*pi*q/n),.5+.3*math.sin(2*pi*q/n)) for q in range(n)] if c_ else [cell(3,0,0),cell(3,1,0),cell(3,1,1),cell(3,0,1)])
# ---------------------------------------------------------------- the few props that repeat, all out of reach
PM={}; INST=[]; R=random.Random(5)
def prop(name,fn,material=None,smooth=False): m=MB(); fn(m); PM[name]=m.mesh(name,material or KIT,smooth)
def boxt(m,lo,hi,M=None,k=0,skip=''):       # box with the wall texture at true scale
    x0,y0,z0=lo; x1,y1,z1=hi
    F={'z+':([(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)],0,1),'z-':([(x1,y0,z0),(x0,y0,z0),(x0,y1,z0),(x1,y1,z0)],0,1),'x+':([(x1,y0,z1),(x1,y0,z0),(x1,y1,z0),(x1,y1,z1)],2,1),'x-':([(x0,y0,z0),(x0,y0,z1),(x0,y1,z1),(x0,y1,z0)],2,1),'y+':([(x0,y1,z1),(x1,y1,z1),(x1,y1,z0),(x0,y1,z0)],0,2),'y-':([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)],0,2)}
    for n,(p,a,b) in F.items():
        if n in skip.split(): continue
        m.face([tuple(M@Vector(q)) for q in p] if M else p,[((q[a]+k)/24,(q[b]+7+k)/24) for q in p])
def slab(m,poly,y,t=.9):                    # floor plate with a broken outline (x,z)
    c=[(x,y,z) for x,z in poly]; m.face(c,[(x/24,z/24) for x,z in poly]); m.face([(x,y-t,z) for x,z in poly[::-1]],[(x/24,z/24) for x,z in poly[::-1]])
    for a,b in zip(poly,poly[1:]+poly[:1]): m.face([(a[0],y-t,a[1]),(b[0],y-t,b[1]),(b[0],y,b[1]),(a[0],y,a[1])],[(a[0]/24,.3),((a[0]+math.dist(a,b))/24,.3),((a[0]+math.dist(a,b))/24,.3+t/24),(a[0]/24,.3+t/24)])
FL=[(8.6,[(-8,7),(-3.2,7),(-2.4,5.8),(.6,6.4),(1.4,4.6),(3.9,5.1),(4.6,2.2),(7.4,1.4),(8,-1),(8,-7),(-8,-7)]),(17.2,[(-8,7),(-5.6,6.1),(-4.9,3.4),(-1.9,3.9),(-1.0,.8),(1.7,.2),(2.6,-2.4),(5.2,-3.1),(6.1,-7),(-8,-7)]),(25.8,[(-8,1.4),(-6.1,.7),(-5.2,-2.1),(-2.2,-2.6),(-1.4,-7),(-8,-7)])]
def collapsed(m):
    for y,p in FL: slab(m,p,y)
    for x,z,h in((-7.3,6.3,16.3),(-7.3,-6.3,28.5),(0,6.3,6.2),(0,-6.3,20.4),(7.3,-6.3,15.0),(7.3,6.3,4.1),(0,0,16.3),(-7.3,0,24.9)): boxt(m,(x-.6,0,z-.6),(x+.6,h,z+.6),None,x+z,'y-')
    for y in(7.0,15.6): boxt(m,(-7,y-.4,-6.8),(7 if y<9 else 5,y+.75,-5.8)); boxt(m,(-7.8,y-.4,-6),(-6.8,y+.75,6)); boxt(m,(-6.7,y-.4,-.5),(4 if y<9 else 0,y+.75,.5))
    for y,x0,x1,h in((0,-6.7,-2.6,6.6),(8.6,-6.7,-3.6,6.6),(17.2,-6.7,-4.3,7.7),(0,2.4,6.7,4.4),(8.6,1.6,4.0,3.2)): boxt(m,(x0,y,-6.7),(x1,y+h,-6.2),None,y)
    for z0,z1,y,h in((-5.7,-2.2,0,6.6),(2.4,5.7,0,5.0),(-5.7,-1.4,8.6,6.6),(1.6,4.4,8.6,2.8),(-5.7,-3.0,17.2,4.6)): boxt(m,(-7.6,y,z0),(-7.1,y+h,z1),None,y)
    T=lambda x,y,z,a,b,c:Matrix.Translation((x,y,z)).to_4x4()@Matrix.Rotation(a,4,'X')@Matrix.Rotation(b,4,'Y')@Matrix.Rotation(c,4,'Z')
    boxt(m,(-2.4,-.4,-3),(2.4,.4,3),T(4.4,5.2,4.6,.75,.1,-.15)); boxt(m,(-2.6,-.4,-2.4),(2.6,.4,2.4),T(3.2,12.7,-1.4,.62,-.2,-.75)); boxt(m,(-2.4,-.4,-2),(2.4,.4,2),T(-3.4,20.9,-.4,.95,.2,.1)); boxt(m,(-3,-.4,-2),(3,.4,2),T(5.6,1.7,6.2,.2,.5,-.42)); boxt(m,(-.5,-4,-.5),(.5,4,.5),T(2.6,3.2,5.4,.5,0,1.0))

def collapsedbits(m):
    r=random.Random(12)
    for y,p in FL:
        for a,b in zip(p,p[1:]):
            if a[1]<-6.5 and b[1]<-6.5 or a[0]<-7.5 and b[0]<-7.5: continue
            L=math.dist(a,b); d=Vector((b[1]-a[1],0,-(b[0]-a[0]))).normalized(); d=-d if d.z<0 else d
            for q in range(max(1,int(L/3.6))):
                f=(q+.5)/max(1,int(L/3.6)); s=Vector((a[0]+(b[0]-a[0])*f,y-.45,a[1]+(b[1]-a[1])*f)); l=r.uniform(1.2,2.8); tube(m,[s-d*.1,s+d*l*.6,s+d*l*.8+Vector((r.uniform(-.7,.7),-l*r.uniform(.3,.9),0))],.08,8,3)
    for x,z,h in((-7.3,-6.3,28.4),(0,-6.3,20.3),(7.3,-6.3,14.9),(0,6.3,6.1)):
        for dx,dz in((-.4,-.4),(.4,.4)): tube(m,[(x+dx,h,z+dz),(x+dx+r.uniform(-1,1),h+r.uniform(1.5,2.6),z+dz+r.uniform(-1,1))],.08,8,3)
    for _ in range(12): x,z=r.gauss(3,3.2),r.gauss(5,2.6); chunk(m,(x,max(.2,1.9-.35*math.hypot(x-3.5,z-4.5))*r.uniform(.3,1),z),r.choice([.6,.9,1.3]),r.choice([6,6,14,11]),r,.75)
def heap(m):
    r=random.Random(21)
    for _ in range(17):
        a=r.uniform(0,6.28); d=abs(r.gauss(0,3.0)); chunk(m,(d*math.cos(a),max(.1,2.6-d*.55)*r.uniform(.6,1),d*math.sin(a)),r.choice([.6,.9,1.3]),r.choice([6,6,14,11]),r,.75)
    for q in range(4): a=q*1.6; d=r.uniform(1,3.2); box(m,(-1.6,-.18,-1.3),(1.6,.18,1.3),6,'',M=Matrix.Translation((d*math.cos(a),2.3-d*.35,d*math.sin(a))).to_4x4()@Matrix.Rotation(a,4,'Y')@Matrix.Rotation(r.uniform(.3,.9),4,'X'))
def tank(m):
    n=8
    for y0,y1,r0,r1 in((2.6,7.6,2.1,2.1),(7.6,8.5,2.15,.3)):
        for j in range(n): a,b=2*pi*j/n,2*pi*(j+1)/n; m.face([(r0*math.cos(b),y0,r0*math.sin(b)),(r0*math.cos(a),y0,r0*math.sin(a)),(r1*math.cos(a),y1,r1*math.sin(a)),(r1*math.cos(b),y1,r1*math.sin(b))],[cell(1,j/n,0),cell(1,(j+1)/n,0),cell(1,(j+1)/n,1),cell(1,j/n,1)])
    for a in range(4): t=a*pi/2+.78; box(m,(1.8*math.cos(t)-.14,0,1.8*math.sin(t)-.14),(1.8*math.cos(t)+.14,2.7,1.8*math.sin(t)+.14),8,'y- y+')
def antenna(m):
    tube(m,[(0,0,0),(.1,9,0)],.08,8,3)
    for y,l in((8.6,1.5),(7.9,1.9),(7.2,2.3)): tube(m,[(-l/2,y,0),(l/2,y,0)],.05,9,3)
def wire(m):
    for o_,s,z in((0,1.0,0),(.35,1.35,.25)): tube(m,[(t/6-.5,o_*.6-s*4*(t/6)*(1-t/6),z) for t in range(7)],.045,5,3)
prop('CollapsedC',collapsed,mat('WallConcrete')); prop('CollapsedR',collapsedbits); prop('Heap',heap); prop('Tank',tank); prop('Antenna',antenna); prop('Wire',wire,None,True)
# distant buildings, facade texture: 24 studs a tile, 12 a floor, 8 a bay
FM=mat('Facade')
def block(w,h,d,seed,bite=.0):
    def f(m):
        r=random.Random(seed); per=[(-w/2,d/2),(w/2,d/2),(w/2,-d/2),(-w/2,-d/2)]; u=0; tops=[]
        for q in range(4):
            a,b=per[q],per[(q+1)%4]; L=math.dist(a,b); n=int(round(L/4)); hs=[h-(12*bite*max(0,math.sin((t/n)*3.1+q+seed))*r.uniform(.5,1.2)+(r.uniform(0,1.6) if bite else 0)) for t in range(n+1)]
            if tops: hs[0]=tops[-1][2]
            if q==3: hs[-1]=tops[0][2]
            for t in range(n+1): x=a[0]+(b[0]-a[0])*t/n; z=a[1]+(b[1]-a[1])*t/n; tops.append((x,z,hs[t]))
            for t in range(n):
                x0,z0,h0=tops[-n-1+t]; x1,z1,h1=tops[-n+t]; m.face([(x0,0,z0),(x1,0,z1),(x1,h1,z1),(x0,h0,z0)],[((u+L*t/n)/24,0),((u+L*(t+1)/n)/24,0),((u+L*(t+1)/n)/24,h1/24),((u+L*t/n)/24,h0/24)])
            u+=L
        y=h-(12*bite+1.5 if bite else .8); q=[(-w/2,y,d/2),(w/2,y,d/2),(w/2,y,-d/2),(-w/2,y,-d/2)]; m.face(q,[(.02,.03),(.08,.03),(.08,.08),(.02,.08)])
    return f
prop('BlockA',block(24,12,14,1),FM); prop('BlockB',block(24,24,14,2,.5),FM); prop('BlockC',block(32,24,14,3),FM); prop('BlockD',block(16,36,14,4,.6),FM)
prop('TowerA',block(32,96,24,5,.9),FM); prop('TowerB',block(24,120,24,6),FM); prop('TowerC',block(40,72,24,7,1.0),FM)
def minaret(m):
    def ring(r0,y0,r1,y1,n=10,v=1):
        for j in range(n):
            a,b=2*math.pi*j/n,2*math.pi*(j+1)/n; m.face([(r0*math.sin(a),y0,r0*math.cos(a)),(r0*math.sin(b),y0,r0*math.cos(b)),(r1*math.sin(b),y1,r1*math.cos(b)),(r1*math.sin(a),y1,r1*math.cos(a))],[(j*.25,y0/24),((j+1)*.25,y0/24),((j+1)*.25,y1/24),(j*.25,y1/24)])
    for a in((6,0,6,24),(4.6,24,4.2,72),(4.2,72,6.6,75),(6.6,75,6.6,78),(6.6,78,3.2,78),(3.2,78,3.2,90),(3.2,90,4.1,91),(4.1,91,3.6,95),(3.6,95,2.0,99),(2.0,99,.15,103),(.15,103,.1,108)): ring(*a)
    ring(6,24,4.6,24)
prop('Minaret',minaret,mat('WallPlaster'))
# ---------------------------------------------------------------- upper city
def at(kind,x,y,z,ry=0,sc=(1,1,1)): INST.append((kind,x,y,z,ry,sc,0))
rr=random.Random(77); pi=math.pi
def row(p0,p1,ry,depth):   # storeys on top of the outer walls, front set back 1 stud from the wall face
    v=Vector(p1)-Vector(p0); L=v.length; t=0; v.normalize()
    while t<L-14:
        k,w=rr.choice([('BlockA',24),('BlockB',24),('BlockC',32),('BlockD',16),('BlockB',24),('BlockA',24)])
        if t+w>L: k,w=(('BlockD',16) if L-t<24 else ('BlockA',24))
        q=Vector(p0)+v*(t+w/2); at(k,q.x,25-.01,q.y,ry); t+=w+rr.choice([0,0,0,6])
row((-149,-122),(-149,-418),pi/2,7); row((149,-122),(149,-418),-pi/2,7); row((-120,-508),(156,-508),0,7); row((-128,-122),(108,-121.6),pi,7)
for k,x,z,ry in (('TowerA',-205,-190,.2),('TowerB',-222,-300,.1),('TowerC',-200,-400,-.1),('TowerA',-190,-520,.7),('TowerC',-70,-575,.05),('TowerB',30,-590,0),('TowerA',110,-570,-.1),('TowerC',205,-500,.6),('TowerB',218,-390,-.1),('TowerA',205,-270,.12),('TowerC',215,-160,0),('TowerB',150,-60,.3),('TowerA',50,-48,0),('TowerC',-50,-55,.1),('TowerB',-150,-50,-.2),('Minaret',-172,-345,0),('Minaret',178,-215,0),('Minaret',-20,-545,0)): at(k,x,-1 if k!='Minaret' else 0,z,ry)

def onroof(x,z): return any(inpoly(w.poly,x,z) for w in walls if not w.low and 24<w.y1<34 and w.y0<2)
for x,z,ry in ((-48,-243,0),(-90,-241,pi/2),(50,-256,-pi/2),(-66,-302,pi/2),(47,-189,0),(-21,-410,pi),(62,-476,0),(-68,-476,0),(-125,-440,.0),(128,-440,0)):
    c=[(x+a*math.cos(ry)+b_*math.sin(ry),z-a*math.sin(ry)+b_*math.cos(ry)) for a in(-8,0,8) for b_ in(-7,0,7)]; bad=sum(not onroof(*q) for q in c)
    if bad: print('collapsed building off its roof',x,z,bad); continue
    for k in('CollapsedC','CollapsedR'): at(k,x,24.98,z,ry,(1,1.3,1))
for x,z,ry,s in ((-176,-240,1.2,1.5),(178,-330,-1.2,1.5),(10,-548,.1,1.5),(-100,-92,2.9,1.4),(172,-455,-1.4,1.4)): at('CollapsedC',x,24,z,ry,(s,s*1.3,s))
for kind,x,z,ry in (('Heap',-45,-205,0),('Heap',-50,-330,1),('Tank',12,-190,0),('Antenna',18,-200,.4),('Heap',46,-240,2),('Antenna',-38,-300,0),('Heap',-40,-411,.6),('Tank',-88,-227,0),('Antenna',-120,-310,0),('Tank',-125,-318,0),('Antenna',30,-420,1),('Heap',85,-255,.9),('Antenna',92,-262,0),('Tank',80,-315,0),('Antenna',88,-308,1)):
    ws=[w for w in walls if not w.low and w.y0<2 and inpoly(w.poly,x,z)]
    if ws: at(kind,x,max(w.y1 for w in ws)-.05,z,ry)
def ray(o,d,y,mx):
    best=None
    for w in walls:
        if w.y0<=y<=w.y1:
            c=clip(w.poly,o,d,mx)
            if c and (best is None or c[0]<best): best=c[0]
    return best
rr.shuffle(winpos); used=[]
for pt,N in winpos:
    t=ray(pt+N*.3,N,23.6,60)
    if t and 9<t<48 and all((pt-u).length>34 for u in used) and len(used)<13: used.append(pt); c=pt+N*(t/2+.15); INST.append(('Wire',c.x,24.6,c.y,math.atan2(-N.y,N.x),(t+.5,1,1),0))
# ---------------------------------------------------------------- into the scene
def coll(n): c=bpy.data.collections.new(n); S.collection.children.link(c); return c
cw,ck,cp,cl,cs=coll('WallShells'),coll('WallRecesses'),coll('Props'),coll('LayoutParts'),coll('Signs')
def add(m,c,M=None):
    o=bpy.data.objects.new(m.name,m); c.objects.link(o)
    if M: o.matrix_world=M
    return o
TN={}
for k,m in shells.items(): t=k[1]; TN.setdefault(t,len(TN)); add(m.mesh('Shell_%s_%d_%d_%d'%(k[0],TN[t],k[2],k[3]),mat(k[0],None if t==(1,1,1) else t)),cw)
for k,m in DET.items():
    if m.f: add(m.mesh('Details_%d_%d'%k,KIT),ck)
for m,n_,t in zip(PATCH,('PatchDark','PatchDust'),((.70,.70,.72),(1,.93,.82))): add(m.mesh(n_,mat('Ground',t)),ck)
for k,m in BR.items(): add(m.mesh('Brick_%d_%d'%k,mat('BrickPave')),ck)
add(PA.mesh('Patio',mat('Patio')),ck); add(PATIO_TOP.mesh('PatioTop',mat('PatioTile')),ck)
for k,m in roof.items(): add(m.mesh('Roof_%d_%d'%k,mat('WallConcrete')),cw)
for kind,x,y,z,ry,sc,roll in INST: 
    add(PM[kind],cp,Matrix.Translation(B((x,y,z)))@Matrix.Rotation(ry,4,'Z')@Matrix.Rotation(-roll,4,'Y')@Matrix.Diagonal((sc[0],sc[2],sc[1],1)))
def boxmesh(P,name,m,tile,yo=0,ax=None,ctr=False,top=False):    # layout parts keep their exact shape: only a material
    mb=MB(); V=P.V if hasattr(P,'V') else [Vector((p.x,y,p.y)) for y in(P.y0,P.y1) for p in P.poly]
    import bmesh; bm=bmesh.new(); vs=[bm.verts.new(v) for v in V]; r=bmesh.ops.convex_hull(bm,input=vs); bmesh.ops.dissolve_limit(bm,angle_limit=.01,verts=bm.verts,edges=bm.edges); bm.normal_update()
    c=sum(V,Vector())/len(V); lo=Vector((min(v.x for v in V),min(v.y for v in V),min(v.z for v in V)))
    for f in bm.faces:
        n=f.normal
        if (f.calc_center_median()-c).dot(n)<0: n=-n; vs=[v.co.copy() for v in f.verts][::-1]
        else: vs=[v.co.copy() for v in f.verts]
        if top and n.y<.4: continue
        if ctr: t=Vector((1,0,0)) if abs(n.y)>.4 or abs(n.z)>.5 else Vector((0,0,1)); t=t if abs(n.y)>.4 else Vector((n.z,0,-n.x)).normalized(); k_=Vector((0,0,-1)) if abs(n.y)>.4 else Vector((0,1,0)); uv=[((v-c).dot(t)/tile,(v-c).dot(k_)/tile) for v in vs]
        elif abs(n.y)>.4 and ax: uv=[((v.x*ax.x+v.z*ax.y)/tile,(-v.x*ax.y+v.z*ax.x)/tile) for v in vs]
        elif abs(n.y)>.4: uv=[((v.x-lo.x)/tile,-(v.z-lo.z)/tile) for v in vs]
        else: t=Vector((n.z,0,-n.x)).normalized(); s0=min(v.dot(t) for v in vs); uv=[((v.dot(t)-s0)/tile,(v.y-lo.y)/tile) for v in vs]
        mb.face(vs,uv)
    bm.free(); add(mb.mesh(name,m),cl)
for r in rows:
    f=r['folder']
    if f=='Floor': boxmesh(solid(r),r['name'],mat('Ground') if r['name']=='Floor' else mat('WallConcrete',(1.05,.93,.82)) if r['name']=='ASite' else mat('PatioTile'),24 if r['name']!='BSite' else 12)
    elif f=='Spawns': boxmesh(solid(r),r['name'],mat('WallConcrete'),24)
    elif f=='Cover': c=r['name']=='HalfCover'; boxmesh(solid(r),r['name'],mat('BreakWall') if c else mat('BreakCrate') if r['pos'][0]==105 or (round(r['pos'][0]*7+r['pos'][1]*3+r['pos'][2]*5)%5)<3 else mat('BreakCrateB'),24 if c else 6,ctr=True)
for d in decks:
    boxmesh(d,'Ramp',mat('BrickPave') if d is deck or d.r['mat']=='Diam' else mat('PatioTile'),BT if d is deck or d.r['mat']=='Diam' else 12,0,max(((d.poly[i]-d.poly[i-1]) for i in range(len(d.poly))),key=lambda e:e.length).normalized(),top=not(getattr(d,'r',None) and d.r['kind'] in('W','PW')))
pm=bpy.data.materials.new('SignBoard'); pm.use_nodes=True; pm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.08,.085,.09,1); tm=bpy.data.materials.new('SignText'); tm.use_nodes=True; tm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.75,.72,.64,1)
for r in signs:
    q=solid(r); mb=MB(); V=q.V; lo=[min(v[i] for v in V) for i in range(3)]; hi=[max(v[i] for v in V) for i in range(3)]; box(mb,lo,hi,9); add(mb.mesh(r['name'],pm),cs)
    t=bpy.data.curves.new(r['name'],'FONT'); t.body=r['name'].split(' ')[1]; t.size=5.2 if len(t.body)==1 else 3.6; t.align_x='CENTER'; t.align_y='CENTER'; t.materials.append(tm); o=bpy.data.objects.new('Text',t); cs.objects.link(o)
    side=abs(r['rot'][0])<.5; best=None
    for s in(1,-1):
        N=Vector((s,0)) if side else Vector((0,s)); p=Vector((r['pos'][0],r['pos'][2]))+N*2
        if not any(w.y0<15<w.y1 and inpoly(w.poly,p.x,p.y) for w in walls): best=N
    N=best or Vector((0,1)); o.matrix_world=Matrix.Translation(B((r['pos'][0]+N.x*.13,r['pos'][1],r['pos'][2]+N.y*.13)))@Matrix.Rotation(math.atan2(N.x,N.y),4,'Z')@Matrix.Rotation(pi/2,4,'X')
# ---------------------------------------------------------------- checks and numbers
def tri(m): m.calc_loop_triangles(); return len(m.loop_triangles)
st=dict(shells={o.name:tri(o.data) for o in list(cw.objects)+list(ck.objects)},props={k:[tri(m),sum(1 for i in INST if i[0]==k)] for k,m in PM.items()})
st['tris_walls']=sum(st['shells'].values()); st['tris_props']=sum(a*b for a,b in st['props'].values()); st['instances']=len(INST); st['unique']=len(st['shells'])+sum(1 for a,b in st['props'].values() if b)
# how far anything sticks out into the playable air below HEAD
worst={}
for w in walls: w.c=sum(w.poly,Vector((0,0)))/len(w.poly); w.rad=max((p-w.c).length for p in w.poly)
for o in list(ck.objects):
    Mw=o.matrix_world
    for v in o.data.vertices:
        p=Mw@v.co; x,y,z=p.x,p.z,-p.y
        if y>=HEAD or y<1.32: continue
        if any(inpoly(q.poly,x,z,.6) for q in decks+[bs]): continue
        d=1e9
        for w in walls:
            if not(w.y0-.3<=y<=w.y1+.3): continue
            if inpoly(w.poly,x,z): d=0; break
            if abs(x-w.c.x)>w.rad+4 or abs(z-w.c.y)>w.rad+4: continue
            for q in range(len(w.poly)):
                a,b=w.poly[q-1],w.poly[q]; e=b-a; t=max(0,min(1,(Vector((x,z))-a).dot(e)/e.length_squared)); d=min(d,(Vector((x,z))-a-e*t).length)
        i,j=int((x-X0)/G),int((z-Z0)/G)
        if d>40 or not(0<=i<nx and 0<=j<nz and ground[max(0,i-1):i+2,max(0,j-1):j+2].any()): continue
        if d>worst.get(o.data.name,(0,))[0]: worst[o.data.name]=(round(d,2),round(x,1),round(y,1),round(z,1))
st['sticks_out']=worst
json.dump(OPN,open(D+'opn_v4.json','w')); st['bays']=BAYS; st['solids']=[[list(v) for v in (q.V if hasattr(q,'V') else [(p.x,y,p.y) for y in(q.y0,q.y1) for p in q.poly])] for q in W+[d for d in decks if d not in W]]
json.dump(st,open(D+'stats2.json','w'),indent=1); print(json.dumps({k:v for k,v in st.items() if k!='shells'},indent=None)); print('biggest shells',sorted(st['shells'].items(),key=lambda a:-a[1])[:6])
bpy.ops.wm.save_as_mainfile(filepath=D+'towers2.blend')
