"""Hard-surface kit for Ace. Everything is in studs: +X = the robot's left, -Y = its front, Z up.
A Form is a stack of rounded sections (one body region); drape() lays an armour plate over it from an outline of (degrees round, height)."""
import bpy, bmesh, math
from mathutils import Vector as V, Matrix
PARTS=[]   # (bmesh, bone, material, mirrored)
SHARP=math.radians(37)
def add(bm,bone,mat,mir=False): PARTS.append((bm,bone,mat,mir)); return bm
def lerp(a,b,t): return a+(b-a)*t
class Form:
    """rows: (z, cx, cy, half width, front, back) from the top down or bottom up"""
    def __init__(s,rows,n=2.6): s.r=sorted(rows); s.n=n
    def row(s,z):
        r=s.r
        if z<=r[0][0]: return r[0]
        for a,b in zip(r,r[1:]):
            if z<=b[0]: t=(z-a[0])/(b[0]-a[0]); return tuple(lerp(p,q,t) for p,q in zip(a,b))
        return r[-1]
    def base(s,a,z):
        _,cx,cy,hw,f,b=s.row(z); a=math.radians(a); sx,c=math.sin(a),math.cos(a); d=f if c>0 else b
        k=(abs(sx/hw)**s.n+abs(c/d)**s.n)**(-1/s.n); return V((cx+sx*k,cy-c*k,z))
    def normal(s,a,z):
        e=2.; dz=.03; u=s.base(a+e,z)-s.base(a-e,z); w=s.base(a,z+dz)-s.base(a,z-dz); w.z=max(w.z,.02); return u.cross(w).normalized()
    def P(s,a,z,off=0): return s.base(a,z)+s.normal(a,z)*off
    def core(s,bone,mat,off=-.03,n=12,zs=None,mir=False):
        zs=zs or [r[0] for r in s.r]; return loft([[s.P(360*i/n,z,off) for i in range(n)] for z in zs],bone,mat,mir)
    def radius(s,z): _,_,_,h,f,b=s.row(z); return (h+f+b)/3
def finish(bm):
    bm.normal_update()
    for f in bm.faces: f.smooth=True
    for e in bm.edges: e.smooth=not(len(e.link_faces)==2 and e.calc_face_angle(0)>SHARP)
    return bm
def loft(secs,bone,mat,mir=False,caps=(1,1)):
    bm=bmesh.new(); R=[[bm.verts.new(p) for p in s] for s in secs]; n=len(R[0])
    for a,b in zip(R,R[1:]):
        for i in range(n): j=(i+1)%n; bm.faces.new((a[i],a[j],b[j],b[i]))
    if caps[0]: bm.faces.new(R[0][::-1])
    if caps[1]: bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); return add(finish(bm),bone,mat,mir)
def frame(d):
    d=d.normalized(); u=d.cross(V((0,0,1)) if abs(d.z)<.9 else V((0,1,0))).normalized(); return u,u.cross(d),d
def cyl(a,b,r,bone,mat,mir=False,n=12,ch=.0,prof=None):
    """prof: [(share of the length, radius)...] for turned shapes"""
    a,b=V(a),V(b); u,w,d=frame(b-a); L=(b-a).length
    if n<14 and (r<.05 or prof and max(q for _,q in prof)<.05): n=min(n,8)
    if ch and ch<.009: ch=0; prof=[(0,r),(1,r*.9)]
    if not prof: prof=[(0,r-ch),(ch/L,r),(1-ch/L,r),(1,r-ch)] if ch else [(0,r),(1,r)]
    return loft([[a+d*L*t+(u*math.cos(2*math.pi*i/n)+w*math.sin(2*math.pi*i/n))*q for i in range(n)] for t,q in prof],bone,mat,mir)
def ball(c,r,bone,mat,mir=False,n=12,m=5,sq=(1,1,1)):
    c=V(c); S=[]
    for k in range(m+1):
        t=math.pi*lerp(.12,.88,k/m); S.append([c+V((math.sin(t)*math.cos(2*math.pi*i/n)*sq[0],math.sin(t)*math.sin(2*math.pi*i/n)*sq[1],-math.cos(t)*sq[2]))*r for i in range(n)])
    return loft(S,bone,mat,mir)
def tube(pts,r,bone,mat,mir=False,n=7,sub=3):
    P=[V(p) for p in pts]; Q=[]
    for i in range(len(P)-1):
        a,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,len(P)-1)]
        for k in range(sub): t=k/sub; Q.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    Q.append(P[-1]); S=[]; u=None
    for i,q in enumerate(Q):
        d=(Q[min(i+1,len(Q)-1)]-Q[max(i-1,0)]).normalized(); u=frame(d)[0] if u is None else (u-d*u.dot(d)).normalized(); w=d.cross(u); S.append([q+(u*math.cos(2*math.pi*j/n)+w*math.sin(2*math.pi*j/n))*r for j in range(n)])
    return loft(S,bone,mat,mir)
def box(c,size,bone,mat,mir=False,rot=(0,0,0),ch=.012,taper=(1,1),shift=(0,0)):
    """taper: how wide (x, y) the top is next to the bottom; shift: how far the top slides"""
    from mathutils import Euler
    R=Euler([math.radians(q) for q in rot]).to_matrix(); c=V(c); x,y,z=[q/2 for q in size]; bm=bmesh.new(); vs=[]
    for s,k,o in((-1,(1,1),(0,0)),(1,taper,shift)):
        for a,b in((-1,-1),(1,-1),(1,1),(-1,1)): vs.append(bm.verts.new(c+R@V((a*x*k[0]+o[0],b*y*k[1]+o[1],s*z))))
    for f in((3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)): bm.faces.new([vs[i] for i in f])
    if ch: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=ch,segments=1,affect="EDGES",clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); return add(finish(bm),bone,mat,mir)
def prism(prof,x0,x1,bone,mat,mir=False,ch=.012,taper=1.):
    """a (y,z) outline pushed out along x from x0 to x1"""
    c=sum((V(p) for p in prof),V((0,0)))/len(prof); bm=bmesh.new()
    A=[bm.verts.new((x0,*p)) for p in prof]; B=[bm.verts.new((x1,*(c+(V(p)-c)*taper))) for p in prof]; n=len(A)
    bm.faces.new(A[::-1]); bm.faces.new(B); [bm.faces.new((A[i],A[(i+1)%n],B[(i+1)%n],B[i])) for i in range(n)]
    if ch: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=ch,segments=1,affect="EDGES",clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); return add(finish(bm),bone,mat,mir)
def inset(poly,d):
    """shrink a 2D outline by d all round"""
    n=len(poly); A=sum(poly[i][0]*poly[(i+1)%n][1]-poly[(i+1)%n][0]*poly[i][1] for i in range(n)); s=1 if A>0 else -1; out=[]
    for i in range(n):
        p,q,r=(V(poly[k%n]) for k in(i-1,i,i+1)); a=(q-p).normalized(); b=(r-q).normalized(); na,nb=V((-a.y,a.x))*s,V((-b.y,b.x))*s; m=(na+nb); m=m/max(m.dot(m)/2,.35); out.append(tuple(q+m*d))
    return out
def shrink(form,poly,d):
    k=math.radians(1)*form.radius(sum(p[1] for p in poly)/len(poly)); return [(u/k,v) for u,v in inset([(u*k,v) for u,v in poly],d)]
def drape(form,poly,bone,mat,off=0.,t=.045,mir=False,cu=20,cv=None,ch=.012,down=.03,back=False):
    P=form.P; bm=bmesh.new(); f=bm.faces.new([bm.verts.new((u,v,0)) for u,v in poly]); us=[p[0] for p in poly]; vs=[p[1] for p in poly]
    lo=math.ceil(min(us)/cu)
    for q in range(lo,int(max(us)//cu)+1): 
        bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],dist=1e-4,plane_co=(q*cu,0,0),plane_no=(1,0,0))
    for z in (cv if cv is not None else [r[0] for r in form.r]):
        if min(vs)+.02<z<max(vs)-.02: bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],dist=1e-4,plane_co=(0,z,0),plane_no=(0,1,0))
    bm.normal_update(); L=bm.verts.layers.float_vector.new("at")
    for v in bm.verts: v[L]=v.co.copy()
    F=[[tuple(v.co[:2]) for v in f.verts] for f in bm.faces]
    for v in bm.verts: v.co=P(v[L].x,v[L].y,off+t)
    bm.normal_update(); f=max(bm.faces,key=lambda f:f.calc_area()); q=sum((v[L] for v in f.verts),V())/len(f.verts)
    if f.normal.dot(form.normal(q.x,q.y))<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); F=[g[::-1] for g in F]
    if ch: bmesh.ops.inset_region(bm,faces=bm.faces[:],thickness=ch,depth=0,use_boundary=True,use_even_offset=True)
    rim=[e for e in bm.edges if e.is_boundary]; low={}
    for v in {v for e in rim for v in e.verts}:
        if ch: v.co=P(v[L].x,v[L].y,off+t-ch)
        low[v]=bm.verts.new(P(v[L].x,v[L].y,off-down))
    for e in rim:
        lp=e.link_loops[0]; a,b=lp.vert,lp.link_loop_next.vert; bm.faces.new((b,a,low[a],low[b]))
    if back:
        M={}
        def g(p):
            if p not in M: M[p]=bm.verts.new(P(*p,off-down))
            return M[p]
        for fc in F: bm.faces.new([g(p) for p in fc][::-1])
        bmesh.ops.remove_doubles(bm,verts=[*low.values(),*M.values()],dist=1e-4)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); return add(finish(bm),bone,mat,mir)
def plate(form,poly,bone,mat="Armor",off=.0,t=.045,mir=False,rim=.045,up=0,**k):
    """an armour plate with a second, raised step in it"""
    drape(form,poly,bone,mat,off,t,mir,**k); k.pop("back",None); k["down"]=.004; k["ch"]=.007 if mat=="Armor" else 0
    if up: drape(form,shrink(form,poly,rim),bone,mat,off+t,up,mir,**k)
def at(form,a,z,off=0): return form.P(a,z,off),form.normal(a,z)
def bolt(p,n,r,bone,mat="Steel",mir=False,h=.014,sides=6): p,n=V(p),V(n); cyl(p-n*.01,p+n*h,r,bone,mat,mir,n=sides,prof=[(0,r),(1,r*.85)])
