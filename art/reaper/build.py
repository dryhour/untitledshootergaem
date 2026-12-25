"""The Reaper: paints his skin (skin.py), dresses the man (shape.py), makes him light, joins him into the meshes the game wants, unwraps
him. Writes reaper.blend. Then bake.py, export.py.   blender -b --python build.py -- [nopaint]"""
import sys,os,math,random,json; H=os.path.dirname(os.path.abspath(__file__)); AR=os.path.dirname(H); sys.path[:0]=[H,AR+"/jumper"]
import bpy,bmesh,numpy as np; from mathutils import Matrix,Vector; from mathutils.bvhtree import BVHTree; from mathutils.kdtree import KDTree
import base; from base import LIMB,S
ao,OB,B=base.load(); sys.path.remove(H); sys.path.insert(0,H); import shape,skin; kit=shape.kit
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
MATS={"Skin":(.10,.05,.03),"Shirt":(.28,.25,.20),"Trousers":(.16,.14,.12),"Panel":(.17,.13,.095),"Mantle":(.15,.12,.09),"Hood":(.15,.11,.085),"Lining":(.10,.08,.065),"Loc":(.012,.010,.009),"Wrap":(.36,.31,.24),"Rope":(.33,.25,.15),"Bag":(.22,.16,.10),"Strap":(.10,.07,.045),"Web":(.10,.10,.065),"Pouch":(.09,.09,.055),"Boot":(.07,.045,.03),"Sole":(.02,.018,.016),"Steel":(.3,.27,.2),"Eye":(.75,.75,.75),"Mouth":(.12,.03,.03)}; BUDGET=5800
for n,c in MATS.items(): m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_fake_user=True
sc=bpy.context.scene; bpy.data.objects.remove(OB.pop("Belt")); shape.clothes(OB,B); shape.face(OB["Head"])
bh=bmesh.new(); bh.from_mesh(OB["Head"].data); BVH=BVHTree.FromBMesh(bh); bh.free(); RT=shape.roots(BVH)
if "nopaint" not in sys.argv:
    skin.paint([OB["Head"],OB["Hands"]],2048,shape.hairline,RT,shape.HC); skin.eyes(); p,n,mk=skin.raster([OB["Shirt"],OB["Trousers"],OB["Boots"]],2048); skin.save(H+"/tex/N_wear.exr",skin.spread([n*.5+.5],mk)[0],True); np.savez_compressed(H+"/tex/wear_at.npz",p=p.astype(np.float16),m=mk)
C=shape.cloak(OB,B); skin.save(H+"/tex/N_cloth.exr",shape.SHEET,True) if 0 else None
WL=shape.wraps(OB,B)
OBJ=[]      # (object, mesh it goes in, share of the sheet)
def ob(bm,mats,to,big=1.):
    if isinstance(bm,bmesh.types.BMesh): me=bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new("p",me); sc.collection.objects.link(o)
    else: o=bm
    o.data.materials.clear(); [o.data.materials.append(bpy.data.materials[m]) for m in mats]
    if len(mats)==1: o.data.polygons.foreach_set("material_index",[0]*len(o.data.polygons))
    o.data.polygons.foreach_set("use_smooth",[True]*len(o.data.polygons)); OBJ.append((o,"PlayerBase_"+to,big)); return o
def trim(o,gone):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if gone(f.calc_center_median())],context="FACES"); bm.to_mesh(o.data); bm.free()
def tris(o): return sum(len(p.vertices)-2 for p in o.data.polygons)
def light(o,want,dense=None):
    """down to so many triangles; dense(point): 0..1, how much to spare it"""
    bpy.context.view_layer.objects.active=o; m=o.modifiers.new("d","DECIMATE"); m.ratio=want/tris(o)
    if dense: g=o.vertex_groups.new(name="_d"); [g.add([v.index],1-dense(v.co),"REPLACE") for v in o.data.vertices]; m.vertex_group="_d"; m.vertex_group_factor=1.
    bpy.ops.object.modifier_apply(modifier="d")
    if dense: o.vertex_groups.remove(o.vertex_groups["_d"])
    print("REC light",o.name,want,tris(o))
def table(names,keep=lambda c:True):
    T=[(v.co.copy(),{OB[n].vertex_groups[g.group].name:g.weight for g in v.groups if g.weight>.02}) for n in names for v in OB[n].data.vertices if keep(v.co)]; K=KDTree(len(T)); [K.insert(c,i) for i,(c,_) in enumerate(T)]; K.balance(); return T,K
ARM=("upperarm","lowerarm","hand","clavicle"); TT=table(["Shirt"]); BODY=table(["Shirt","Trousers"],lambda c:c.z>3.3 and abs(c.x)<.52+.10*(c.z<4.9))
AL=table(["Shirt","Trousers","Boots"])
# ---------------------------------------------------------------- lighter. What lies under the cloak or the wraps goes first
hood=BVHTree.FromBMesh(C.hood); mant=BVHTree.FromBMesh(C.mantle)
trim(OB["Shirt"],lambda c:abs(c.x)>.78 and c.z<3.70); trim(OB["Trousers"],lambda c:c.z<1.43)
trim(OB["Hands"],lambda c:c.z>3.30); trim(OB["Boots"],lambda c:c.z>1.2)
sys.path.append(AR+"/agents"); import mouth,light as lite      # the mouth that opens, and fewer triangles; both think in the .blend's own size
DENSE=[OB[q] for q in("Head","Hands","Shirt","Trousers","Boots","Eye_L","Eye_R")]
for o in DENSE: o.data.transform(Matrix.Scale(1/S,4)); o.data.uv_layers[0].name="UVMap"
OB["Head"].data.materials.clear(); OB["Head"].data.materials.append(bpy.data.materials["Skin"]); mouth.add(OB["Head"],ao); MOUTH=bpy.data.objects["PlayerBase_Mouth"]; [lite.eyes(OB["Eye_"+q],ao) for q in "LR"]; [c.materials.clear() for c in(o.data for o in DENSE[1:])]
def matter(m,o,c,b):
    x,y,z=abs(c[0]),c[1],c[2]
    if "Eye_" in o: return 60
    if "Mouth" in o: return 40
    if "Hands" in o: return 5
    if "Head" in o: return (420 if x<.2 else 200) if y<-.24 and 5.53<z<5.99 else 90 if y<-.24 and z<6.1 else 40 if z<5.9 and x<.27 else 14
    if "Shirt" in o: return 2.2 if x>.62 and z<4.7 else 1.8 if y<-.2 and x<.34 else .12
    if "Trousers" in o: return .7 if z<2.6 else .3 if y<-.2 and x<.4 else .06
    return 1.6
lite.run(DENSE+[MOUTH],BUDGET,weight=matter,floors={OB["Hands"].name:1540,OB["Eye_L"].name:84,OB["Eye_R"].name:84,"PlayerBase_Mouth":9999},drop=False)
for o in DENSE+[MOUTH]:
    o.data.transform(Matrix.Scale(S,4)); bpy.context.view_layer.objects.active=o; bpy.ops.mesh.customdata_custom_splitnormals_clear(); o.data.attributes.remove(o.data.attributes["nrm"])      # (the pictures hold the fine mesh's normals)
    if o not in DENSE[-2:]+[MOUTH]: o.data.uv_layers[0].name="old"

ob(OB["Head"],["Skin"],"Head",2.6); ob(OB["Hands"],["Skin"],"Hands",1.45); ob(OB["Shirt"],["Shirt"],"Shirt",1.); ob(OB["Trousers"],["Trousers"],"Trousers",.95); o=ob(OB["Boots"],["Boot","Sole"],"Boots",.9)
par=list(range(len(o.data.vertices)))
def root(i):
    while par[i]!=i: par[i]=par[par[i]]; i=par[i]
    return i
for e in o.data.edges: par[root(e.vertices[0])]=root(e.vertices[1])
hi={}; [hi.__setitem__(root(i),max(hi.get(root(i),0),v.co.z)) for i,v in enumerate(o.data.vertices)]
for p in o.data.polygons: p.material_index=int(hi[root(p.vertices[0])]<.14)
for s in "LR": ob(OB["Eye_"+s],["Eye"],"Eye_"+s)
MOUTH.modifiers.clear(); MOUTH.parent=None; ob(MOUTH,["Mouth"],"Mouth")
# ---------------------------------------------------------------- how what is hung on him moves
def give(o,fn):
    for v in o.data.vertices:
        w={k:q for k,q in fn(v.co).items() if q>.004}; t=sum(w.values())
        for k,q in w.items(): (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([v.index],q/t,"REPLACE")
def near(T,c,n=5,no=()):
    w={}
    for _,i,d in T[1].find_n(c,n):
        for k,q in T[0][i][1].items():
            if not k.startswith(no) or not no: w[k]=w.get(k,0)+q/(d+.02)
    return w or {"spine_03":1}
def blend(a,b,t): ta,tb=sum(a.values()),sum(b.values()); return {k:a.get(k,0)/ta*(1-t)+b.get(k,0)/tb*t for k in {*a,*b}}
ss=shape.ss
def legs(c,most=1.):      # cloth below the waist goes with the legs, more the lower it hangs; a little less behind him
    k=ss(3.62-c.z,0,.85)*lerp(.93,.90,ss(c.y,-.05,.30))*most; l=ss(c.x,-.14,.14); return {"pelvis":1-k,"thigh_l":k*l,"thigh_r":k*(1-l)}
lerp=kit.lerp
def torso(c): return near(BODY,c,6,ARM)
def panel(c): return torso(c) if c.z>3.74 else blend(torso(c),legs(c),ss(3.74-c.z,0,.10))
def mantle(c): return near(TT,c,9)
def hood_(c): return blend(near(TT,c,8,("upperarm","lowerarm")),{"neck_01":1},.22*ss(c.z,5.30,5.46))
def loc(c): t=ss(5.62-c.z,0,.60); h=ss(5.50-c.z,0,.45); return {"head":1-.62*t,"neck_01":.30*t,"spine_03":.32*t*h+.0001}
ob(C.panel,["Panel","Lining"],"Cloak",.95); give(OBJ[-1][0],panel); ob(C.mantle,["Mantle","Lining"],"Cloak",1.1); give(OBJ[-1][0],mantle); ob(C.hood,["Hood"],"Cloak",1.25); give(OBJ[-1][0],hood_)
for o,_,_ in OBJ[-3:-1]:
    a=o.data.attributes["lining"].data
    for p in o.data.polygons: p.material_index=int(a[p.index].value==1)
swap=lambda b:b[:-2]+"_r" if b.endswith("_l") else b[:-2]+"_l" if b.endswith("_r") else b
for bm,bone,to in WL:
    b2=bm.copy(); [setattr(v.co,"x",-v.co.x) for v in b2.verts]; bmesh.ops.reverse_faces(b2,faces=b2.faces[:])
    for q,nm in((bm,bone),(b2,swap(bone))): o=ob(q,["Wrap"],to,1.25 if to=="Shirt" else 1.); give(o,lambda c:near(AL,c,6))
bv=[]; al=bmesh.new()
for o,_,_ in OBJ:
    if o.data.materials[0].name in("Skin","Mantle","Hood","Shirt"): al.from_mesh(o.data)
LO=shape.locs(BVH,BVHTree.FromBMesh(al)); al.free()
LOCN=6
for k,(bm,L,r,rings) in enumerate(LO): o=ob(bm,["Loc"],"Head",1.05); o["loc"]=k%LOCN; o.data.attributes.new("loc","INT","FACE").data.foreach_set("value",[k+1]*len(o.data.polygons)); give(o,loc)
for bm,how,mat,to in shape.gear(OB,B,C):
    o=ob(bm,[mat],to,1.15); give(o,panel if how=="waist" else (lambda c:legs(c,.55)) if how=="tail" else lambda c:{how:1})
for bm,how,mat,_ in kit.PARTS:
    o=ob(bm,[mat],"Shirt" if how=="shirt" else "Cloak",1.2); c0=sum((v.co for v in o.data.vertices),Vector())/len(o.data.vertices); w0=panel(c0); give(o,(lambda c:near(BODY,c,5,ARM)) if how=="shirt" else (lambda c:w0) if how=="hip" else lambda c:{how:1})
# the trousers are shut at the waist: from above, one looks into them
ring=[C.BF.P(360*i/12,3.66,-.004) for i in range(12)]; bm=bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ring]); bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.normal_update(); [bmesh.ops.reverse_faces(bm,faces=bm.faces[:]) for _ in range(int(bm.faces[:][0].normal.z<0))]; LID=ob(bm,["Shirt"],"Trousers",.4); give(LID,lambda c:{"pelvis":1})
# ---------------------------------------------------------------- faces nobody ever sees, however he moves, go
POSES=[[],[("thigh_l","X",-55),("calf_l","X",60),("thigh_r","X",35),("calf_r","X",50),("upperarm_l","X",35),("lowerarm_l","X",-80),("upperarm_r","X",-40),("lowerarm_r","X",-80)],[("thigh_l","X",-95),("calf_l","X",100),("thigh_r","X",-40),("calf_r","X",110),("upperarm_l","X",-70),("upperarm_r","X",-70),("lowerarm_l","X",-40),("lowerarm_r","X",-40)],[("head","X",-30),("upperarm_l","Y",-80),("upperarm_r","Y",80)],[("head","X",25),("head","Z",40),("thigh_l","X",35),("thigh_r","X",-55)]]
PB=ao.pose.bones
def turn(b,ax,deg): p=PB[b]; bpy.context.view_layer.update(); h=p.matrix.translation.copy(); p.matrix=Matrix.Translation(h)@Matrix.Rotation(math.radians(deg),4,ax)@Matrix.Translation(-h)@p.matrix; bpy.context.view_layer.update()
BN=[b.name for b in ao.data.bones]; BI={n:i for i,n in enumerate(BN)}; DATA=[]
for o,_,_ in OBJ:
    co=np.array([v.co[:] for v in o.data.vertices]); W=np.zeros((len(co),len(BN))); gn=[g.name for g in o.vertex_groups]
    for v in o.data.vertices:
        for g in v.groups:
            if gn[g.group] in BI: W[v.index,BI[gn[g.group]]]=g.weight
    DATA.append((co,W/np.maximum(W.sum(1,keepdims=True),1e-9)))
random.seed(4); D=[]
while len(D)<70:
    d=Vector([random.gauss(0,1) for _ in range(3)])
    if d.length>.1: D.append(d.normalized())
seen=[np.zeros(len(o.data.polygons),bool) for o,_,_ in OBJ]
for PO in POSES:
    for b in PB: b.matrix_basis=Matrix()
    [turn(*q) for q in PO]; bpy.context.view_layer.update(); M=[]
    for n in BN: m=np.array(PB[n].matrix@ao.data.bones[n].matrix_local.inverted()); m[:3,3]*=S; M.append(m)
    M=np.array(M); vs,ps=[],[]; off=[]
    for (co,W),(o,_,_) in zip(DATA,OBJ): m=np.einsum("vb,bij->vij",W,M); p=np.einsum("vij,vj->vi",m[:,:3,:3],co)+m[:,:3,3]; k=len(vs); off.append(k); vs+=[Vector(q) for q in p]; ps+=[[k+i for i in f.vertices] for f in o.data.polygons]
    T=BVHTree.FromPolygons(vs,ps)
    for k,(o,_,_) in enumerate(OBJ):
        for f in o.data.polygons:
            if seen[k][f.index]: continue
            q=[vs[off[k]+i] for i in f.vertices]; n=(q[1]-q[0]).cross(q[2]-q[0])
            if n.length<1e-9: continue
            n.normalize(); c=sum(q,Vector())/len(q)
            for x in [c]+[c.lerp(v,.85) for v in q]:
                if any(d.dot(n)>.05 and T.ray_cast(x+n*.002,d,3)[0] is None for d in D): seen[k][f.index]=True; break
for b in PB: b.matrix_basis=Matrix()
gone=0
for (o,_,_),s in zip(OBJ,seen):
    if o is LID or "Eye" in o.name or "Mouth" in o.name: continue
    dead=set(np.where(~s)[0]); 
    if o.data.materials[0].name=="Skin": dead={i for i in dead if not(o.data.polygons[i].center.y<-.2 and o.data.polygons[i].center.z>5.4 or o.data.polygons[i].center.z<5.42 and o.data.polygons[i].center.y<-.12) and o.data.polygons[i].center.z>4}      # not in the face
    if o.data.materials[0].name=="Loc": dead=set()
    gone+=sum(len(o.data.polygons[i].vertices)-2 for i in dead); bm=bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.faces[i] for i in dead],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
print("REC hidden triangles dropped",gone)
# ---------------------------------------------------------------- the sheet: what came with a layout keeps it, at its true size; the rest is unfolded
bpy.ops.object.select_all(action="DESELECT")
for o,to,big in OBJ:
    if "Eye" in o.name or "Mouth" in o.name: continue
    me=o.data
    if not me.polygons: continue
    if "old" in me.uv_layers:
        u=me.uv_layers.new(name="UVMap"); q=np.empty(len(me.loops)*2); me.uv_layers["old"].data.foreach_get("uv",q); q=q.reshape(-1,2); mat=me.materials[0].name
        if mat=="Loc": q=q*(2*math.pi*.040*.97,1.05)*big+(o["loc"]*3,0)      # six of them share a picture
        else:
            me.calc_loop_triangles(); tr=[t.loops[:] for t in me.loop_triangles]; co=np.array([v.co[:] for v in me.vertices]); vi=np.array([l.vertex_index for l in me.loops])
            if mat=="Rope": q=q*(2*math.pi*.022,1.)*big
            elif mat in("Panel","Mantle","Hood","Wrap"):      # a rectangle, stretched to the size of the cloth
                e1=e2=n1=n2=1e-9
                for t in tr:
                    for i,j in((0,1),(1,2),(2,0)):
                        d=abs(q[t[i]]-q[t[j]]); L=np.linalg.norm(co[vi[t[i]]]-co[vi[t[j]]])
                        if d[1]<1e-5: e1+=L; n1+=d[0]
                        elif d[0]<1e-5: e2+=L; n2+=d[1]
                q=q*(e1/n1,e2/n2)*big
            else:      # the man's own sheet: every island at its size
                par={}
                bm=bmesh.new(); bm.from_mesh(me); L_=bm.loops.layers.uv["old"]; bm.faces.ensure_lookup_table(); isl={}; k=0
                for f0 in bm.faces:
                    if f0.index in isl: continue
                    st=[f0]; isl[f0.index]=k
                    while st:
                        f=st.pop()
                        for l in f.loops:
                            for l2 in l.edge.link_loops:
                                g=l2.face
                                if g.index in isl: continue
                                a=l[L_].uv; b=l.link_loop_next[L_].uv; c=l2[L_].uv; d=l2.link_loop_next[L_].uv
                                if (a-d).length<1e-4 and (b-c).length<1e-4 or (a-c).length<1e-4 and (b-d).length<1e-4: isl[g.index]=k; st.append(g)
                    k+=1
                bm.free(); A3=np.zeros(k); A2=np.zeros(k)
                for p in me.polygons:
                    A3[isl[p.index]]+=p.area; w=q[p.loop_indices]; A2[isl[p.index]]+=abs(sum(w[i][0]*w[i-1][1]-w[i-1][0]*w[i][1] for i in range(len(w))))/2
                for p in me.polygons: q[p.loop_indices]*=math.sqrt(A3[isl[p.index]]/max(A2[isl[p.index]],1e-9))*big
                x=0
                for i in range(k): I=[l for p in me.polygons if isl[p.index]==i for l in p.loop_indices]; lo,hi=q[I].min(0),q[I].max(0); q[I]+=np.array((x,0))-lo; x+=hi[0]-lo[0]+.1
        lin=me.attributes.get("lining")
        if lin:
            for p in me.polygons:
                if lin.data[p.index].value==1: q[p.loop_indices]=q[p.loop_indices]*(-.38,.38)+(-6,6)
                elif lin.data[p.index].value==2: w=q[p.loop_indices]; q[p.loop_indices]=w
        u.data.foreach_set("uv",q.astype(np.float32).ravel())
    else:
        me.uv_layers.new(name="UVMap"); bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=0,correct_aspect=False,scale_to_bounds=False); bpy.ops.object.mode_set(mode="OBJECT"); o.select_set(False)
        q=np.empty(len(me.loops)*2); me.uv_layers["UVMap"].data.foreach_get("uv",q); q=q.reshape(-1,2); A3=sum(p.area for p in me.polygons); A2=sum(abs(sum(q[a][0]*q[b][1]-q[b][0]*q[a][1] for a,b in zip(p.loop_indices,p.loop_indices[1:]+p.loop_indices[:1] if isinstance(p.loop_indices,list) else list(p.loop_indices)[1:]+[list(p.loop_indices)[0]])))/2 for p in me.polygons); me.uv_layers["UVMap"].data.foreach_set("uv",(q*math.sqrt(A3/max(A2,1e-9))*big).astype(np.float32).ravel())
        me.uv_layers.new(name="old")
for i,(o,_,_) in enumerate(OBJ):      # each thing on a patch of its own, so that only the locs that are to share a picture lie on each other when packed
    if o.data.materials[0].name in("Eye","Mouth") or not o.data.polygons: continue
    q=np.empty(len(o.data.loops)*2,np.float32); d=o.data.uv_layers["UVMap"].data; d.foreach_get("uv",q); q[1::2]+=0 if o.data.materials[0].name=="Loc" else 60+16*i; d.foreach_set("uv",q)
G={}; [G.setdefault(t,[]).append(o) for o,t,_ in OBJ if len(o.data.polygons)]; OUT=[]; by={}
for o,t,_ in OBJ:
    for p in o.data.polygons: m=o.data.materials[p.material_index].name; by[m]=by.get(m,0)+len(p.vertices)-2
print("REC by material",sorted(((v,k) for k,v in by.items()),reverse=True))
for n,L in G.items():
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name=n; OUT.append(o)
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
U=[o for o in OUT if "Eye" not in o.name and "Mouth" not in o.name]
for o in U:
    for k in("UVMap","old"): o.data.uv_layers[k]
    o.data.uv_layers.active=o.data.uv_layers["UVMap"]; o.data.uv_layers["UVMap"].active_render=True
HD=next(o for o in U if "Head" in o.name); li=np.zeros(len(HD.data.polygons),int); HD.data.attributes["loc"].data.foreach_get("value",li)
for o in U: k=li>LOCN if o is HD else np.zeros(len(o.data.polygons),bool); o.data.polygons.foreach_set("select",~k); o.data.vertices.foreach_set("select",[False]*len(o.data.vertices)); o.data.edges.foreach_set("select",[False]*len(o.data.edges))
bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in U]; bpy.context.view_layer.objects.active=U[0]; bpy.ops.object.mode_set(mode="EDIT"); bpy.context.tool_settings.mesh_select_mode=(False,False,True); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.0022,margin_method="FRACTION",rotate=True,scale=True,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
n=len(HD.data.loops); q=np.empty(n*2); r=np.empty(n*2); HD.data.uv_layers["UVMap"].data.foreach_get("uv",q); HD.data.uv_layers["old"].data.foreach_get("uv",r); q,r=q.reshape(-1,2),r.reshape(-1,2); lp=np.array([li[p.index] for p in HD.data.polygons for _ in p.loop_indices])
side=np.concatenate([[np.ptp(r[list(p.loop_indices)],0)[1]>1e-5]*p.loop_total for p in HD.data.polygons]); off=0.      # (the flat tips are islands of their own)
for k in range(LOCN+1,li.max()+1):      # the other locs share the first six's pictures
    m=(lp==(k-1)%LOCN+1)&side; X=np.c_[r[m],np.ones(m.sum())]; A=np.linalg.lstsq(X,q[m],rcond=None)[0]; off=max(off,abs(X@A-q[m]).max()); m=lp==k; q[m]=np.c_[np.clip(r[m],0,1),np.ones(m.sum())]@A
print("REC locs share pictures, off by at most %.5f"%off,"old v",r[side&(lp>0)].min(0),r[side&(lp>0)].max(0))
HD.data.uv_layers["UVMap"].data.foreach_set("uv",q.astype(np.float32).ravel()); HD.data.attributes.remove(HD.data.attributes["loc"])
cov=np.zeros((1024,1024),int)
for o in U:      # nothing may lie on anything else
    c=np.zeros((1024,1024),int); u=o.data.uv_layers["UVMap"].data
    for p in o.data.polygons:
        if o is HD and li[p.index]>LOCN: continue
        t=np.array([u[l].uv[:] for l in p.loop_indices])*1024-.5; a,b,c_=t; d=(b[0]-a[0])*(c_[1]-a[1])-(c_[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-9: continue
        x0,y0=np.ceil(t.min(0)).astype(int); x1,y1=np.floor(t.max(0)).astype(int); X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); w=((X-a[0])*(c_[1]-a[1])-(c_[0]-a[0])*(Y-a[1]))/d; v=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d; m=(w>.02)&(v>.02)&(w+v<.98); cov[np.clip(Y[m],0,1023),np.clip(X[m],0,1023)]+=1
print("REC sheet used %.1f%%, lying on each other %.2f%%"%((cov>0).mean()*100,(cov>1).mean()*100))
skin.save(H+"/tex/N_cloth.exr",shape.SHEET,True); np.savez_compressed(H+"/tex/cloth_at.npz",p=shape.SPOS.astype(np.float16))
tot=0; R=json.load(open(base.CH+"/r15.json"))["parts"]; ext={}
for o in OUT:
    gn=[g.name for g in o.vertex_groups]
    for v in o.data.vertices:      # four bones at most
        g=sorted(((q.weight,q.group) for q in v.groups),reverse=True); t=sum(w for w,_ in g[:4])
        for w,i in g[4:]: o.vertex_groups[i].remove([v.index])
        for w,i in g[:4]: o.vertex_groups[i].add([v.index],w/t,"REPLACE")
        ext.setdefault(LIMB.get(gn[g[0][1]],"Head"),[]).append((-v.co.x,v.co.z,v.co.y))
    c=np.array([v.co[:] for v in o.data.vertices]); t=len(o.data.polygons); tot+=t; ar=sum(p.area for p in o.data.polygons); uv=0; q=np.empty(len(o.data.loops)*2); k=o.data.uv_layers.get("UVMap") or o.data.uv_layers[0]; k.data.foreach_get("uv",q); q=q.reshape(-1,3,2); d1,d2=q[:,1]-q[:,0],q[:,2]-q[:,0]; uv=abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]).sum()/2
    print(f"REC {o.name:20s} tris {t:5d} area {ar:.2f} px/stud@2048 {2048*math.sqrt(uv/ar):.0f} {np.round(c.min(0),2)} {np.round(c.max(0),2)}")
    if "lining" in o.data.attributes: o.data.attributes.remove(o.data.attributes["lining"])
    o.data.transform(Matrix.Scale(1/S,4)); o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
for l,p in sorted(ext.items()):
    if not l.startswith("Right"): p=np.array(p); c=np.array(R[l][:3]); h=np.array(R[l][3:])/2; print(f"FIT {l:14s} past the hit part (x,y,z): -{np.round((c-h)-p.min(0),2)} +{np.round(p.max(0)-(c+h),2)}")
import tuck; tuck.tuck(bpy.data.objects["PlayerBase_Trousers"],S)
print("REC total",tot); bpy.ops.wm.save_as_mainfile(filepath=H+"/reaper.blend",compress=True)
