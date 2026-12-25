"""Ghost: the uniformed man's head, hands, trousers and boots, his bare arms (skinbase.py), a tank top (shape.py); painted skin (skin.py); joined into the
meshes the game wants, unwrapped. Writes ghost.blend, the dense one that is painted. Then bake.sh, light.py, export_lite."""
import sys,os,math,random; H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H,H+"/../recruit"]
import bpy,bmesh,numpy as np; from mathutils import Matrix,Vector; from mathutils.bvhtree import BVHTree
import base; from base import LIMB,S
ao,OB,B=base.load(); import skinbase; BODY=skinbase.body(); sys.path.remove(H); sys.path.insert(0,H); import shape,kit
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
MATS={"Skin":(.26,.14,.09),"Arm":(.26,.14,.09),"Tank":(.78,.77,.74),"Trousers":(.24,.22,.13),"Cloth":(.10,.11,.06),"Web":(.09,.095,.055),"Glove":(.03,.03,.03),"Boot":(.10,.07,.045),"Sole":(.02,.018,.016),"Dark":(.03,.03,.03),"Rubber":(.02,.02,.02),"Steel":(.30,.30,.29),"Tag":(.42,.42,.41),"Poly":(.07,.075,.045),"Glass":(.05,.06,.07),"Patch":(.6,.6,.6),"Eye":(.75,.75,.75)}
for n,c in MATS.items(): m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_fake_user=True
sc=bpy.context.scene; name=lambda l:"PlayerBase_"+("Head" if l=="Head" else "Hands" if "Hand" in l else "Boots" if "Foot" in l else "Trousers" if l=="LowerTorso" or "Leg" in l else "Shirt")
bpy.data.objects.remove(OB.pop("Belt"))
bpy.data.objects.remove(OB.pop("Shirt")); shape.clothes(OB); shape.face(OB["Head"]); shape.muscles(BODY,B); ARM,TANK=shape.tank(BODY,OB["Head"]); BODY=None
for q in("Head","Hands"): OB[q].data.uv_layers[0].name="old"
while ARM.data.uv_layers: ARM.data.uv_layers.remove(ARM.data.uv_layers[0])
ARM.data.uv_layers.new(name="old"); bpy.ops.object.select_all(action="DESELECT"); ARM.select_set(True); bpy.context.view_layer.objects.active=ARM; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.006); bpy.ops.object.mode_set(mode="OBJECT")
while TANK.data.uv_layers: TANK.data.uv_layers.remove(TANK.data.uv_layers[0])
import skin; shape.gloves(OB["Hands"],B)
if "nopaint" not in sys.argv: skin.paint([OB["Head"],OB["Hands"]],"Skin",shape.hairline,2048); skin.paint([ARM],"Arm",shape.hairline,2048); skin.eyes()
shape.hair(OB["Head"])
# where head and arms meet they are shaded as one
def seam(L):
    K={}
    for o in L:
        cnt={}
        for p in o.data.polygons:
            for k in p.edge_keys: cnt[k]=cnt.get(k,0)+1
        for i in {v for k,q in cnt.items() if q==1 for v in k}: v=o.data.vertices[i]; K.setdefault(tuple(round(x/.004) for x in v.co),[]).append((o,i,v.normal.copy()))
    return {(o.name,i):sum((n for _,_,n in q),Vector()).normalized() for q in K.values() if len({o.name for o,_,_ in q})>1 for o,i,_ in q}
SEAM=seam([OB["Head"],OB["Hands"],ARM]); print("REC seam points",len(SEAM)); SEAMC=[(bpy.data.objects[a].data.vertices[i].co.copy(),n) for (a,i),n in SEAM.items()]
def under(o,z0,by,dn):      # a strip of skin that goes on under the arms' edge, so that nothing shows through the seam
    bm=bmesh.new(); bm.from_mesh(o.data); L=bm.verts.layers.float.new("under"); bm.normal_update(); E=[e for e in bm.edges if e.is_boundary and all(v.co.z<z0 for v in e.verts)]; N={v:v.normal.copy() for e in E for v in e.verts}
    r=[v for v in bmesh.ops.extrude_edge_only(bm,edges=E)["geom"] if isinstance(v,bmesh.types.BMVert)]
    for v in r: b=min(N,key=lambda q:(q.co-v.co).length); v.co=b.co-N[b]*by+Vector((b.co.x*.10,b.co.y*.10,-dn))
    [v.__setitem__(L,1.) for v in r]; bm.normal_update(); bm.to_mesh(o.data); bm.free(); return len(r)
print("REC under the seam",under(OB["Head"],5.42,.022,.045))
HEAD=shape.pts_of(OB["Head"])
OBJ=[]      # (object, mesh it goes in, cut between limbs?, share of the sheet)
def start(o,mat,to,cut,big):
    o.data.materials.clear(); [o.data.materials.append(bpy.data.materials[m]) for m in mat]
    if len(mat)==1: o.data.polygons.foreach_set("material_index",[0]*len(o.data.polygons))
    for p in o.data.polygons: p.use_smooth=True
    o.data.attributes.new("cut","INT","FACE").data.foreach_set("value",[cut]*len(o.data.polygons)); o.data.attributes.new("scale","FLOAT","POINT").data.foreach_set("value",[big]*len(o.data.vertices)); OBJ.append((o,to))
def trim(o,gone):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if gone(f.calc_center_median())],context="FACES"); bm.to_mesh(o.data); bm.free()
gi=lambda o:{g.name:g.index for g in o.vertex_groups}
trim(OB["Trousers"],lambda c:c.z<1.06); wt=lambda o:[(v.co.copy(),{o.vertex_groups[g.group].name:g.weight for g in v.groups if g.weight>.02}) for v in o.data.vertices]; WT={"top":wt(TANK)+wt(ARM),"legs":wt(OB["Trousers"])}
def decimate(o,r):
    bpy.context.view_layer.objects.active=o; m=o.modifiers.new("d","DECIMATE"); m.ratio=r; m.use_symmetry=False; bpy.ops.object.modifier_apply(modifier="d")
[decimate(OB["Eye_"+q],.60) for q in "LR"]; decimate(OB["Trousers"],.78); decimate(OB["Boots"],.80)
c=np.array([v.co[:] for v in OB["Boots"].data.vertices]); start(OB["Boots"],["Boot","Sole"],"PlayerBase_Boots",2,.95)
par=list(range(len(c)))
def root(i):
    while par[i]!=i: par[i]=par[par[i]]; i=par[i]
    return i
for e in OB["Boots"].data.edges: par[root(e.vertices[0])]=root(e.vertices[1])
hi={}; [hi.__setitem__(root(i),max(hi.get(root(i),0),p[2])) for i,p in enumerate(c)]      # the sole is a slab of its own
for p in OB["Boots"].data.polygons: p.material_index=int(hi[root(p.vertices[0])]<.14)
start(ARM,["Arm"],"PlayerBase_Shirt",1,1.45); start(TANK,["Tank"],"PlayerBase_Shirt",1,1.0); start(OB["Trousers"],["Trousers"],"PlayerBase_Trousers",1,1.); start(OB["Hands"],["Skin"],"PlayerBase_Hands",0,1.35); start(OB["Head"],["Skin"],"PlayerBase_Head",0,2.7)
for s in("L","R"): start(OB["Eye_"+s],["Eye"],"PlayerBase_Eye_"+s,0,1)
from mathutils.kdtree import KDTree
KD={}
for k,T in WT.items(): KD[k]=KDTree(len(T)); [KD[k].insert(c,i) for i,(c,_) in enumerate(T)]; KD[k].balance()
shape.gear(OB,B,ARM,TANK)
swap=lambda b:b[:-2]+"_r" if b.endswith("_l") else b
BIG={"head":1.45}
def put(bm,bone,mat,flip):
    b2=bm.copy()
    if flip:
        for v in b2.verts: v.co.x=-v.co.x
        bmesh.ops.reverse_faces(b2,faces=b2.faces[:])
    sh={tuple(sorted(v.index for v in e.verts)) for e in b2.edges if not e.smooth} if b2.verts.index_update() is None else 0
    me=bpy.data.meshes.new("p"); b2.to_mesh(me); b2.free(); o=bpy.data.objects.new("p",me); sc.collection.objects.link(o); n=len(me.vertices)
    if bone in WT:      # what lies on cloth or skin goes where that goes
        for v in me.vertices:
            w={}
            for _,i,d in KD[bone].find_n(v.co,4):
                for k,q in WT[bone][i][1].items():
                    if bone=="legs" and k.endswith("_r" if v.co.x>0 else "_l"): continue      # (the other leg is close by)
                    w[k]=w.get(k,0)+q/(d+.01)
            t=sum(w.values())
            for k,q in w.items(): (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([v.index],q/t,"REPLACE")
    else: o.vertex_groups.new(name=bone).add(range(n),1,"REPLACE")
    start(o,[mat],name("LeftUpperLeg" if bone=="legs" else "UpperTorso" if bone=="top" else LIMB[bone]),0,BIG.get(bone,1.)*(1.9 if mat in("Patch","Tag") else 1))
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
        if o.data.materials[0].name in("Skin","Arm","Eye"): continue      # (seen from so close that a gap between them shows)
        for f in F:
            if o.data.materials[0].name=="Tank" and o.data.polygons[f].center.z>3.85: continue
            p=o.data.polygons[f]; q=[o.data.vertices[i].co for i in p.vertices]; c=p.center; P=[c]+[c.lerp(v,k) for v in q for k in(.45,.92)]+[c.lerp(q[i].lerp(q[i-1],.5),.92) for i in range(len(q))]; tot+=1
            if not any(d.dot(p.normal)>.04 and T.ray_cast(x+p.normal*.0015,d,1.3)[0] is None for x in P for d in D): dead.setdefault(o.name,set()).add(f); gone+=1
for o,_ in OBJ:
    bm=bmesh.new(); bm.from_mesh(o.data); L=bm.verts.layers.int.new("hole")
    for e in bm.edges:
        if e.is_boundary: e.verts[0][L]=e.verts[1][L]=1
    bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.faces[i] for i in dead.get(o.name,())],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
print("REC hidden faces dropped",gone,"of",tot)
G={}; [G.setdefault(t,[]).append(o) for o,t in OBJ if len(o.data.polygons)]; OUT=[]; by={}
for o,t in OBJ:
    for p in o.data.polygons: m=o.data.materials[p.material_index].name; by[m]=by.get(m,0)+len(p.vertices)-2
print("REC by material",sorted(((v,k) for k,v in by.items()),reverse=True))
for n,L in G.items():
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name=n; OUT.append(o); mats=[m.name for m in o.data.materials]
    hard=lambda f:mats[f.material_index] not in("Skin","Arm","Tank","Trousers","Boot","Sole","Eye")
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:])
    bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(5.5),use_dissolve_boundaries=False,verts=[v for v in bm.verts if v.link_faces and all(hard(f) for f in v.link_faces)],edges=[e for e in bm.edges if e.link_faces and all(hard(f) for f in e.link_faces)],delimit={"MATERIAL","SHARP"}); bmesh.ops.triangulate(bm,faces=bm.faces[:],quad_method="BEAUTY",ngon_method="BEAUTY"); bm.to_mesh(o.data); bm.free()
if "nouv" not in sys.argv:
    keep={}
    for o in [o for o in OUT if "Eye" not in o.name]:
        a=np.array([v.co[:] for v in o.data.vertices]); keep[o.name]=a; k=np.empty(len(a)); o.data.attributes["scale"].data.foreach_get("value",k); o.data.vertices.foreach_set("co",(a*k[:,None]).ravel().astype(np.float32)); u=o.data.uv_layers.get("UVMap") or o.data.uv_layers.new(name="UVMap"); u.active=True; u.active_render=True
    U=[o for o in OUT if "Eye" not in o.name]; bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in U]; bpy.context.view_layer.objects.active=U[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=.0,correct_aspect=False); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0011,margin_method="FRACTION",rotate=True,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    for o in U: o.data.vertices.foreach_set("co",keep[o.name].ravel().astype(np.float32)); o.data.update()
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
    print(f"REC {o.name:20s} tris {t:5d} area {ar:.2f} px/stud@2048 {2048*math.sqrt(uv/ar):.0f} {np.round(c.min(0),2)} {np.round(c.max(0),2)}")
    o.data.attributes.remove(o.data.attributes["scale"]); o.data.transform(Matrix.Scale(1/S,4)); o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
for o in OUT:
    if o.name[11:] not in("Head","Shirt","Hands"): continue
    me=o.data; K={tuple(round(x/.004) for x in c):n for c,n in SEAMC}; nr=[tuple(q.vector) for q in me.corner_normals]; mt=[m.name for m in me.materials]; k_=0
    for p in me.polygons:
        if mt[p.material_index] not in("Skin","Arm"): continue
        for l in p.loop_indices:
            n=K.get(tuple(round(x*S/.004) for x in me.vertices[me.loops[l].vertex_index].co))
            if n and n.dot(p.normal)>.3: nr[l]=tuple(n); k_+=1
    me.normals_split_custom_set(nr); print("REC seam corners",o.name,k_)
for l,p in sorted(ext.items()):
    if not l.startswith("Right"): p=np.array(p); c=np.array(R[l][:3]); h=np.array(R[l][3:])/2; print(f"FIT {l:14s} past the hit part (x,y,z): -{np.round((c-h)-p.min(0),2)} +{np.round(p.max(0)-(c+h),2)}")
print("REC total",tot,"parts",len(kit.PARTS)); bpy.ops.wm.save_as_mainfile(filepath=H+"/ghost.blend",compress=True)
