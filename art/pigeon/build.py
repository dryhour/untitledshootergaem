"""Pigeon: dresses the woman (wear.py), joins it into the meshes the game wants, unwraps it. Writes pigeon.blend. Then bake.py, export.py."""
import sys,os,math,random; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy,bmesh,numpy as np; from mathutils import Matrix,Vector; from mathutils.bvhtree import BVHTree
import base; from base import LIMB,S
ao,OB,B=base.load(); import wear as shape,kit
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
MATS={"Skin":(.17,.07,.04),"Uniform":(.05,.065,.10),"Under":(.03,.03,.034),"Helmet":(.05,.052,.057),"Vest":(.045,.047,.052),"Molle":(.05,.052,.058),"Cloth":(.075,.078,.085),"Pack":(.06,.063,.07),"Web":(.03,.031,.034),"Poly":(.03,.03,.033),"Glove":(.035,.036,.04),"Pad":(.02,.02,.022),"Boot":(.03,.03,.032),"Sole":(.02,.02,.02),"Shell":(.06,.062,.068),"Dark":(.025,.026,.028),"Steel":(.35,.35,.36),"Rubber":(.02,.02,.02),"Glass":(.02,.04,.05),"Lens":(.10,.12,.14),"Canister":(.16,.17,.18),"Patch":(.04,.045,.055),"Hair":(.012,.010,.009),"Gold":(.60,.38,.10),"Brick":(.42,.34,.20),"Label":(.55,.53,.45),"Red":(.45,.03,.02),"Cable":(.03,.10,.40),"Cord":(.50,.20,.04),"Lume":(.10,.45,.16),"Eye":(.8,.8,.8)}
for n,c in MATS.items(): m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_fake_user=True
sc=bpy.context.scene; name=lambda l:"PlayerBase_"+("Head" if l=="Head" else "Hands" if "Hand" in l else "Boots" if "Foot" in l else "Trousers" if l=="LowerTorso" or "Leg" in l else "Shirt")
bpy.data.objects.remove(OB.pop("Belt"))
shape.clothes(OB,B); shape.face(OB["Head"]); HEAD=shape.pts_of(OB["Head"]); HB=shape.tree(OB["Head"])
OBJ=[]      # (object, mesh it goes in, cut between limbs?, share of the sheet)
def start(o,mat,to,cut,big):
    o.data.materials.clear(); [o.data.materials.append(bpy.data.materials[m]) for m in mat]
    if len(mat)==1: o.data.polygons.foreach_set("material_index",[0]*len(o.data.polygons))
    for p in o.data.polygons: p.use_smooth=True
    o.data.attributes.new("cut","INT","FACE").data.foreach_set("value",[cut]*len(o.data.polygons)); o.data.attributes.new("scale","FLOAT","POINT").data.foreach_set("value",[big]*len(o.data.vertices)); OBJ.append((o,to))
def trim(o,gone):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if gone(f.calc_center_median())],context="FACES"); bm.to_mesh(o.data); bm.free()
gi=lambda o:{g.name:g.index for g in o.vertex_groups}
for v in OB["Head"].data.uv_layers: v.name="old"
trim(OB["Shirt"],lambda c:abs(c.x)<.66 and c.z<3.60); trim(OB["Head"],lambda c:c.z>6.17 and c.y>-.40 or c.z<5.41 or c.z<5.47 and abs(c.x)>.180 or abs(c.x)>.262 and math.hypot(c.y+.055,c.z-5.835)<.083)
def decimate(o,r):
    bpy.context.view_layer.objects.active=o; m=o.modifiers.new("d","DECIMATE"); m.ratio=r; m.use_symmetry=False; bpy.ops.object.modifier_apply(modifier="d")
decimate(OB["Hands"],.46); decimate(OB["Boots"],.74); decimate(OB["Shirt"],.66); decimate(OB["Trousers"],.86)
c=np.array([v.co[:] for v in OB["Boots"].data.vertices]); start(OB["Boots"],["Boot","Sole"],"PlayerBase_Boots",2,.95); par=list(range(len(c)))
def root(i):
    while par[i]!=i: par[i]=par[par[i]]; i=par[i]
    return i
for e in OB["Boots"].data.edges: par[root(e.vertices[0])]=root(e.vertices[1])
hi={}; [hi.__setitem__(root(i),max(hi.get(root(i),0),p[2])) for i,p in enumerate(c)]      # the sole is a slab of its own
for p in OB["Boots"].data.polygons: p.material_index=int(hi[root(p.vertices[0])]<.14)
start(OB["Shirt"],["Uniform"],"PlayerBase_Shirt",1,1.); start(OB["Trousers"],["Uniform"],"PlayerBase_Trousers",1,1.); start(OB["Hands"],["Glove"],"PlayerBase_Hands",0,1.45); start(OB["Head"],["Skin"],"PlayerBase_Head",0,2.9)
for q in("L","R"): o=OB["Eye_"+q]; o.name="PlayerBase_Eye_"+q; o.data.materials.clear(); o.data.materials.append(bpy.data.materials["Eye"])      # (the game has them already: PlayerBodies.Female's)
shape.gear(OB,B,HEAD,HB)
swap=lambda b:b[:-2]+"_r" if b.endswith("_l") else b
BIG={"head":1.6}
def put(bm,bone,mat,flip):
    b2=bm.copy()
    if flip:
        for v in b2.verts: v.co.x=-v.co.x
        bmesh.ops.reverse_faces(b2,faces=b2.faces[:])
    sh={tuple(sorted(v.index for v in e.verts)) for e in b2.edges if not e.smooth} if b2.verts.index_update() is None else 0
    me=bpy.data.meshes.new("p"); b2.to_mesh(me); b2.free(); o=bpy.data.objects.new("p",me); sc.collection.objects.link(o); n=len(me.vertices)
    if False:
        g=[o.vertex_groups.new(name=q) for q in("pelvis","thigh_l","thigh_r")]
        for v in me.vertices:
            k=.46*shape.ss(3.56-v.co.z,0,.28); l=shape.ss(v.co.x,-.16,.16)
            for q,w in zip(g,(1-k,k*l,k*(1-l))):
                if w>.004: q.add([v.index],w,"REPLACE")
    else: o.vertex_groups.new(name=bone).add(range(n),1,"REPLACE")
    start(o,[mat],name("LowerTorso" if bone=="skirt" else LIMB[bone]),0,BIG.get(bone,1.)*{"Patch":1.9,"Label":1.6,"Hair":.8}.get(mat,1))
    sm=[p.use_smooth for p in me.polygons]
for bm,b,m,mir in kit.PARTS:
    put(bm,b,m,False)
    if mir: put(bm,swap(b),m,True)
# ------------------------------------------------------------------ faces nobody can ever see, under something else of the same limb, go
def rows(o):
    nm=[g.name for g in o.vertex_groups]; out=[]
    for v in o.data.vertices:
        d={}
        for g in v.groups:
            if g.weight>0: l=LIMB[nm[g.group]]; d[l]=d.get(l,0)+g.weight
        t=sum(d.values()); out.append(max(d,key=d.get) if max(d.values())>.965*t else None)
    return out
random.seed(4); D=[]
while len(D)<110:
    d=Vector([random.gauss(0,1) for _ in range(3)])
    if d.length>.1: D.append(d.normalized())
by={}; tot=gone=0
for o,_ in OBJ:
    R=rows(o); fl=[]
    for p in o.data.polygons: s={R[i] for i in p.vertices}; fl.append(s.pop() if len(s)==1 else None)
    for l in set(fl)-{None}: by.setdefault(l,[]).append((o,[p.index for p,q in zip(o.data.polygons,fl) if q==l]))
dead={}
for l,L in by.items():
    vs,ps=[],[]
    for o,F in L: k=len(vs); vs+=[v.co.copy() for v in o.data.vertices]; ps+=[[k+i for i in o.data.polygons[f].vertices] for f in F]
    T=BVHTree.FromPolygons(vs,ps)
    for o,F in L:
        if o.data.materials[0].name in("Skin",): continue      # (seen from so close that a gap between them shows)
        for f in F:
            p=o.data.polygons[f]; q=[o.data.vertices[i].co for i in p.vertices]; c=p.center; P=[c]+[c.lerp(v,k) for v in q for k in(.45,.92)]+[c.lerp(q[i].lerp(q[i-1],.5),.92) for i in range(len(q))]; tot+=1
            if not any(d.dot(p.normal)>.04 and T.ray_cast(x+p.normal*.0015,d,1.3)[0] is None for x in P for d in D): dead.setdefault(o.name,set()).add(f); gone+=1
for o,_ in OBJ:
    bm=bmesh.new(); bm.from_mesh(o.data); L=bm.verts.layers.int.new("hole")
    for e in bm.edges:
        if e.is_boundary: e.verts[0][L]=e.verts[1][L]=1
    bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.faces[i] for i in dead.get(o.name,())],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
print("JUM hidden faces dropped",gone,"of",tot)
G={}; [G.setdefault(t,[]).append(o) for o,t in OBJ if len(o.data.polygons)]; OUT=[]; by={}
for o,t in OBJ:
    for p in o.data.polygons: m=o.data.materials[p.material_index].name; by[m]=by.get(m,0)+len(p.vertices)-2
print("JUM by material",sorted(((v,k) for k,v in by.items()),reverse=True))
for n,L in G.items():
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name=n; OUT.append(o); mats=[m.name for m in o.data.materials]
    hard=lambda f:mats[f.material_index] not in("Skin","Uniform","Under","Helmet","Hair","Glove","Boot","Sole")
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:])
    bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(5.5),use_dissolve_boundaries=False,verts=[v for v in bm.verts if v.link_faces and all(hard(f) for f in v.link_faces)],edges=[e for e in bm.edges if e.link_faces and all(hard(f) for f in e.link_faces)],delimit={"MATERIAL","SHARP"}); bmesh.ops.triangulate(bm,faces=bm.faces[:],quad_method="BEAUTY",ngon_method="BEAUTY"); bm.to_mesh(o.data); bm.free()
if "nouv" not in sys.argv:
    keep={}
    for o in OUT:
        a=np.array([v.co[:] for v in o.data.vertices]); keep[o.name]=a; k=np.empty(len(a)); o.data.attributes["scale"].data.foreach_get("value",k); o.data.vertices.foreach_set("co",(a*k[:,None]).ravel().astype(np.float32)); u=o.data.uv_layers.get("UVMap") or o.data.uv_layers.new(name="UVMap"); u.active=True; u.active_render=True
    U=OUT; bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in U]; bpy.context.view_layer.objects.active=U[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=.0,correct_aspect=False); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0011,margin_method="FRACTION",rotate=True,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    for o in OUT: o.data.vertices.foreach_set("co",keep[o.name].ravel().astype(np.float32)); o.data.update()
tot=0; import json; R=json.load(open(base.CH+"/r15.json"))["parts"]; ext={}
for o in OUT:
    gn=[g.name for g in o.vertex_groups]
    for v in o.data.vertices:      # four bones at most
        g=sorted(((q.weight,q.group) for q in v.groups),reverse=True); t=sum(w for w,_ in g[:4])
        for w,i in g[4:]: o.vertex_groups[i].remove([v.index])
        for w,i in g[:4]: o.vertex_groups[i].add([v.index],w/t,"REPLACE")
        ext.setdefault(LIMB[gn[g[0][1]]],[]).append((-v.co.x,v.co.z,v.co.y))
    c=np.array([v.co[:] for v in o.data.vertices]); t=len(o.data.polygons); tot+=t; ar=sum(p.area for p in o.data.polygons); uv=0
    if "UVMap" in o.data.uv_layers: q=np.empty(len(o.data.loops)*2); o.data.uv_layers["UVMap"].data.foreach_get("uv",q); q=q.reshape(-1,3,2); d1,d2=q[:,1]-q[:,0],q[:,2]-q[:,0]; uv=abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]).sum()/2
    print(f"JUM {o.name:20s} tris {t:5d} area {ar:.2f} px/stud@2048 {2048*math.sqrt(uv/ar):.0f} {np.round(c.min(0),2)} {np.round(c.max(0),2)}")
    o.data.attributes.remove(o.data.attributes["scale"]); o.data.transform(Matrix.Scale(1/S,4)); o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
for l,p in sorted(ext.items()):
    if not l.startswith("Right"): p=np.array(p); c=np.array(R[l][:3]); h=np.array(R[l][3:])/2; print(f"FIT {l:14s} past the hit part (x,y,z): -{np.round((c-h)-p.min(0),2)} +{np.round(p.max(0)-(c+h),2)}")
for q in("L","R"): o=OB["Eye_"+q]; o.data.transform(Matrix.Scale(1/S,4)); o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
print("JUM total",tot,"parts",len(kit.PARTS)); bpy.ops.wm.save_as_mainfile(filepath=H+"/pigeon.blend",compress=True)
