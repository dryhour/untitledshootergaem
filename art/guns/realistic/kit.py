"""Modelling kit for the guns. Everything is in the gun's own studs: x from the muzzle (-) to the stock (+), y up, and w to the gun's left from its middle plane (z = Z0 + w).
A Part is made of closed solids; each has its edges bevelled, faces that lie inside another solid are dropped, then it becomes one mesh with weighted normals and box-mapped UVs."""
import bpy,bmesh,math,os,sys,json
from mathutils import Vector as V,Matrix
from mathutils.bvhtree import BVHTree
SMOOTH=math.radians(52)
def new(bm,name="s"):
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); return o
def loft(rings,cap=True):   # rings of the same number of points (x,y,w)
    bm=bmesh.new(); R=[[bm.verts.new(p) for p in r] for r in rings]; n=len(rings[0])
    for a,b in zip(R,R[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    if cap: bm.faces.new(R[0]); bm.faces.new(R[-1][::-1])
    return new(bm)
def quads(*F):      # loose faces, each counter-clockwise from outside; for what closes against another solid
    bm=bmesh.new(); [bm.faces.new([bm.verts.new(p) for p in f]) for f in F]; me=bpy.data.meshes.new('q'); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new('q',me); bpy.context.scene.collection.objects.link(o); return o
def plate(pts,w0,w1,c=.007):   # side(), with only the outer rim chamfered (w1 is the outer face)
    s=1 if w1>w0 else -1; n=len(pts); cx=sum(p[0] for p in pts)/n; A=sum(pts[i][0]*pts[(i+1)%n][1]-pts[(i+1)%n][0]*pts[i][1] for i in range(n)); I=[]
    for i in range(n):
        a,b,d=V(pts[i-1]),V(pts[i]),V(pts[(i+1)%n]); u=(b-a).normalized(); v=(d-b).normalized(); g=1 if A>0 else -1; m=V((-u.y-v.y,u.x+v.x))*g; m=m/max(.35,m.length_squared/2); I.append(tuple(b+m*c))
    return loft([[(x,y,w0) for x,y in pts],[(x,y,w1-s*c) for x,y in pts],[(x,y,w1) for x,y in I]])
def side(pts,w0,w1): return loft([[(x,y,w0) for x,y in pts],[(x,y,w1) for x,y in pts]])            # an outline seen from the side, w0 to w1 thick
def top(pts,y0,y1): return loft([[(x,y0,w) for x,w in pts],[(x,y1,w) for x,w in pts]])              # seen from above
def end(pts,x0,x1): return loft([[(x0,y,w) for w,y in pts],[(x1,y,w) for w,y in pts]])              # seen from the end, (w,y)
def box(x0,x1,y0,y1,w0,w1): return side([(x0,y0),(x1,y0),(x1,y1),(x0,y1)],w0,w1)
def lathe(prof,y,w=0,n=16,turn=.5,axis='x',at=0,sq=1):   # prof: (along, radius)
    P=[]
    for a,r in prof:
        c=[(r*math.cos((i+turn)*2*math.pi/n)*sq,r*math.sin((i+turn)*2*math.pi/n)) for i in range(n)]
        P.append([(a,y+q,w+p) for p,q in c] if axis=='x' else [(at+p,y+q,a) for p,q in c] if axis=='w' else [(at+p,a,w+q) for p,q in c])
    return loft(P)
def pin(x,y,w0,w1,r,n=8,c=.25):   # a pin or button across the gun, its outer end chamfered
    s=1 if w1>w0 else -1; return lathe([(w0,r),(w1,r*(1-c))],y,n=n,axis='w',at=x)
def move(o,m): o.data.transform(m); return o
def turnx(o,deg,y,w=0): return move(o,Matrix.Translation((0,y,w))@Matrix.Rotation(math.radians(deg),4,'X')@Matrix.Translation((0,-y,-w)))
def turnw(o,deg,x,y): return move(o,Matrix.Translation((x,y,0))@Matrix.Rotation(math.radians(deg),4,'Z')@Matrix.Translation((-x,-y,0)))
def apply(o):
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); old=o.data; o.data=me; bpy.data.meshes.remove(old); return o
def cut(o,*tools,op='DIFFERENCE'):
    for t in tools:
        m=o.modifiers.new('c','BOOLEAN'); m.operation=op; m.object=t; m.solver='EXACT'; bpy.context.view_layer.update(); apply(o); bpy.data.objects.remove(t)
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0004); bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(.6),verts=bm.verts,edges=bm.edges); bm.to_mesh(o.data); bm.free(); return o
def bev(o,width,angle=32,seg=1):
    m=o.modifiers.new('b','BEVEL'); m.width=width; m.segments=seg; m.limit_method='ANGLE'; m.angle_limit=math.radians(angle); m.use_clamp_overlap=True; bpy.context.view_layer.update(); return apply(o)
FLAT=.93; TILE=2.19; SPOT=(.58,.58); FACE=(.42,.19)      # studs one wrap picture covers; where a wrap's face is in its picture (from the left, from below); where on the gun it goes (x, y)
def unwrap(B):
    """UVs in studs of the whole gun, so that a picture runs on from one part to the next. A face that looks sideways is mapped straight from the side (left: u = x, right: u = -x, so pictures read
    the right way round on both; v = up). Every other face is folded out from its neighbour round the edge they share, nearest side first, which neither stretches nor squeezes it: seams end up along the
    middle of the top and the bottom, where the two sides meet."""
    import heapq
    uv=B.loops.layers.uv.new('UVMap'); B.faces.ensure_lookup_table(); at={}; H=[]; c=[f.calc_center_median() for f in B.faces]
    def flat(f):
        n=f.normal
        if abs(n.y)>FLAT: return {v:V((v.co.x if n.y<0 else 2*FACE[0]-v.co.x,v.co.z)) for v in f.verts}
        a=max(range(3),key=lambda i:abs(n[i]))
        return {v:V((v.co.x,v.co.y if n.z>0 else -v.co.y)) if a==2 else V((v.co.y if n.x>0 else -v.co.y,v.co.z)) if a==0 else V((v.co.x if n.y<0 else 2*FACE[0]-v.co.x,v.co.z)) for v in f.verts}
    def push(f,d):
        for e in f.edges:
            for g in e.link_faces:
                if g is not f and g.index not in at: heapq.heappush(H,(d+(c[f.index]-c[g.index]).length*(1+2*f.normal.angle(g.normal,0)),g.index,f.index,e.index))
    def grow():
        while H:
            d,g,f,e=heapq.heappop(H)
            if g in at: continue
            g,f,e=B.faces[g],B.faces[f],B.edges[e]; L=[l for l in g.loops if l.edge is e][0]; p,q=L.vert,L.link_loop_next.vert; r=L.link_loop_next.link_loop_next.vert
            P,Q=at[f.index][p],at[f.index][q]; E=q.co-p.co; ln=E.length
            if ln<1e-6 or (Q-P).length<1e-6: at[g.index]=flat(g); push(g,d); continue
            E/=ln; t=(r.co-p.co).dot(E); h=((r.co-p.co)-E*t).length; U=(Q-P).normalized(); at[g.index]={p:P,q:Q,r:P+U*t+V((-U.y,U.x))*h}; push(g,d)
    B.edges.ensure_lookup_table(); B.faces.index_update(); B.edges.index_update()
    for f in B.faces:
        if abs(f.normal.y)>FLAT: at[f.index]=flat(f)
    for f in B.faces:
        if f.index in at: push(f,0)
    grow()
    for f in sorted(B.faces,key=lambda f:-f.calc_area()):
        if f.index not in at: at[f.index]=flat(f); push(f,0); grow()
    for f in B.faces:
        for l in f.loops: q=at[f.index][l.vert]; l[uv].uv=((q.x-FACE[0])/TILE+SPOT[0],(q.y-FACE[1])/TILE+SPOT[1])
    # how much it is stretched, and how much of the length of the edges is a seam
    big=0; area=0; seam=0; tot=0
    for f in B.faces:
        A=f.calc_area(); x,y,z=[l[uv].uv for l in f.loops]; Q=abs((y-x).cross(z-x))/2*TILE**2; area+=A; big+=A if A>1e-7 and not .85<Q/A<1.15 else 0
    for e in B.edges:
        if len(e.link_faces)==2:
            f,g=e.link_faces; tot+=e.calc_length(); seam+=e.calc_length() if any((at[f.index][v]-at[g.index][v]).length>.004 for v in e.verts) else 0
    return area,big,seam/tot
class Part:
    def __init__(s,name,z0): s.name,s.z0,s.solids=name,z0,[]
    def add(s,*objs,bevel=0,angle=32,keep=False):
        for o in objs: s.solids.append((bev(o,bevel,angle) if bevel else o,keep))
        return s
    def sheet(s,*F):      # inside walls seen through holes: loose faces, not part of any solid
        s.sheets=getattr(s,'sheets',[])+list(F); return s
    def finish(s):
        T=[]
        for o,_ in s.solids:
            bm=bmesh.new(); bm.from_mesh(o.data); T.append((BVHTree.FromBMesh(bm),bm))
        def inside(t,p):
            hits=0
            for d in (V((.31,.87,.38)).normalized(),V((-.52,.21,.83)).normalized(),V((.13,-.79,-.6)).normalized()):
                q,n=p.copy(),0
                while n<60:
                    h=t.ray_cast(q,d)
                    if h[0] is None: break
                    n+=1; q=h[0]+d*1e-5
                hits+=n%2
            return hits>=2
        B=bmesh.new(); dropped=0
        for i,(o,keep) in enumerate(s.solids):
            bm=T[i][1].copy(); dead=[]
            if not keep:
                for f in bm.faces:
                    c=f.calc_center_median(); P=[c+f.normal*2e-4]+[c.lerp(v.co,.97)+f.normal*2e-4 for v in f.verts]
                    if any(j!=i and all(inside(t,p) for p in P) for j,(t,_) in enumerate(T)): dead.append(f)
            s.each=getattr(s,'each',[])+[(sum(len(f.verts)-2 for f in bm.faces)-sum(len(f.verts)-2 for f in dead),tuple(round(q,2) for q in (min(v.co.x for v in bm.verts),max(v.co.x for v in bm.verts),min(v.co.y for v in bm.verts),max(v.co.y for v in bm.verts))))]; dropped+=len(dead); bmesh.ops.delete(bm,geom=dead,context='FACES'); me=bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); B.from_mesh(me); bpy.data.meshes.remove(me)
        for _,b in T: b.free()
        bmesh.ops.delete(B,geom=[f for f in B.faces if f.material_index==1],context='FACES')      # faces marked 1 are holes
        for F in getattr(s,'sheets',[]): B.faces.new([B.verts.new(p) for p in F])
        for o,_ in s.solids: bpy.data.objects.remove(o)
        bmesh.ops.triangulate(B,faces=[f for f in B.faces if len(f.verts)>4],quad_method='BEAUTY',ngon_method='BEAUTY')
        bmesh.ops.dissolve_degenerate(B,edges=B.edges,dist=.0003); bmesh.ops.triangulate(B,faces=B.faces)
        # studs of the game to Blender: x, -z, y
        for v in B.verts: v.co=V((v.co.x,-(v.co.z+s.z0),v.co.y))
        B.normal_update(); s.uvs=unwrap(B)
        for f in B.faces: f.smooth=True
        for e in B.edges: e.smooth=not(len(e.link_faces)==2 and e.link_faces[0].normal.angle(e.link_faces[1].normal,0)>SMOOTH)
        me=bpy.data.meshes.new(s.name); B.to_mesh(me); B.free(); o=bpy.data.objects.new(s.name,me); bpy.context.scene.collection.objects.link(o)
        m=o.modifiers.new('w','WEIGHTED_NORMAL'); m.keep_sharp=True; m.weight=60; bpy.context.view_layer.update(); apply(o); s.obj=o; s.tris=len(o.data.polygons); s.dropped=dropped; return o
def view(cx,cy,d,z0,mirror=False):
    """A photo of the old gun, taken in Studio at 1642 x 924 with a 10 degree lens from `d` studs, looking at (cx,cy). Returns at(w,*pixels): those pixels as points of the gun, for a surface w from its middle."""
    def at(w,*P):
        k=2*math.tan(math.radians(5))*(d-(z0+w)*(-1 if mirror else 1))/924; s=-1 if mirror else 1
        return [(cx+s*(x-821)*k,cy+(462-y)*k) for x,y in P]
    return at
def lowtooth(y,wide,h,x0,x1,slope=.0035,in_=.012):   # a rail tooth as five faces: sloped all round
    return loft([[(x0,y,-wide),(x1,y,-wide),(x1,y,wide),(x0,y,wide)],[(x0+slope,y+h,-wide+in_),(x1-slope,y+h,-wide+in_),(x1-slope,y+h,wide-in_),(x0+slope,y+h,wide-in_)]])
def tooth(y,wide,neck,h,x0,x1,flip=1):   # one rail tooth: its cross-section is the picatinny one, on `y`, pointing up (or down)
    P=[(-neck,0),(-wide,h*.52),(-neck*1.05,h),(neck*1.05,h),(wide,h*.52),(neck,0)]; return end([(w,y+flip*v) for w,v in P],x0,x1)
def rail(part,x0,x1,y,wide,neck,h,pitch=.1155,gap=.42,base=.018,place=lambda o:o,rec=None):
    """a picatinny rail lying on y: a strip and its teeth. place() puts it somewhere else."""
    n=max(1,round((x1-x0+pitch*gap)/pitch)); p=(x1-x0+pitch*gap)/n
    part.add(place(box(x0+.004,x1-.004,y-.01,y+base,-neck,neck)))
    for i in range(n): part.add(place(tooth(y+base-.012,wide,neck,h-base+.012,x0+i*p,x0+i*p+p*(1-gap))))
