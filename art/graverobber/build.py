"""Graverobber: dresses the woman (wear.py) twice, fine to paint from and light to play with, unwraps the light one.
Writes work.blend (both, in groups, for bake.py and portrait.py) and graverobber.blend (the light one, joined into the meshes the game wants)."""
import sys,os,math,random,json; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy,bmesh,numpy as np; from mathutils import Matrix,Vector; from mathutils.bvhtree import BVHTree
sys.path.insert(0,os.path.join(os.path.dirname(H),"agents")); import base,mouth,lite; from base import LIMB,S; LIMB.update(jaw="Head",lip_l="Head",lip_r="Head")
ao,OB,B=base.load(); import wear,kit,face; from wear import ss
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
MATS={"Skin":(.62,.40,.28),"Arm":(.62,.40,.28),"Suit":(.80,.22,.03),"Tee":(.40,.39,.36),"Hair":(.012,.011,.012),"Tie":(.05,.05,.05),"Mask":(.38,.38,.39),"Bar":(.30,.30,.31),"Rivet":(.28,.28,.28),"Leather":(.12,.06,.03),"Glove":(.04,.04,.045),"Strap":(.05,.05,.05),"Boot":(.035,.03,.028),"Sole":(.02,.02,.02),"Lace":(.06,.05,.04),"Iron":(.20,.18,.17),"Crow":(.10,.02,.015),"Web":(.10,.095,.075),"Pouch":(.12,.11,.08),"Buckle":(.30,.29,.27),"Dark":(.03,.03,.03),"Zip":(.32,.29,.22),"Mouth":(.12,.02,.02),"Teeth":(.6,.55,.45),"Eye":(.8,.8,.8)}
for n,c in MATS.items(): m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_fake_user=True
sc=bpy.context.scene; name=lambda l:"PlayerBase_"+("Head" if l=="Head" else "Hands" if "Hand" in l else "Boots" if "Foot" in l else "Trousers" if l=="LowerTorso" or "Leg" in l else "Shirt")
bpy.data.objects.remove(OB.pop("Belt")); face.shape(OB["Head"]); HB=wear.tree(OB["Head"])
for o in OB.values():
    for p in o.data.polygons: p.use_smooth=True
    for v in o.data.uv_layers: v.name="old"
HI=wear.clothes(OB)
# the fingers are bare from half way up the first joint
def bare(c):
    d=np.full(len(c),-1.)
    for s in("l","r"):
        for f,k in(("thumb",.75),("index",.62),("middle",.60),("ring",.60),("pinky",.60)):
            a,b=(np.array(p) for p in B[f"{f}_01_{s}"]) if f!="thumb" else (np.array(p) for p in B[f"thumb_02_{s}"]); u=(b-a)/np.linalg.norm(b-a); end=np.array(B[f"{f}_03_{s}"][1]); t=(c-a)@u-np.linalg.norm(b-a)*(k if f!="thumb" else .35)
            q=(c-a)@u; mid=a+u*q[:,None]; tip=(end-b)/np.linalg.norm(end-b); w=(c-b)@tip; mid2=b+tip*w[:,None]; r=np.where(q<np.linalg.norm(b-a),np.linalg.norm(c-mid,axis=1),np.linalg.norm(c-mid2,axis=1)); near=r<(.075 if f!="thumb" else .085); d=np.where(near,np.maximum(d,t),d)
    return d
def dress_hand(o,lift):
    me=o.data; c=np.array([v.co[:] for v in me.vertices]); b=bare(c); me.attributes.new("bare","FLOAT","POINT").data.foreach_set("value",(b+1).astype(np.float32)); n=np.array([v.normal[:] for v in me.vertices]); c+=n*(lift*np.clip(.5-b/.012,0,1))[:,None]; me.vertices.foreach_set("co",c.ravel()); me.update()
HI["Hands"]=wear.fine_of(OB["Hands"],2); dress_hand(HI["Hands"],.011); dress_hand(OB["Hands"],.008)
HI["Head"]=wear.fine_of(OB["Head"],1); OB["HiShirt"]=HI["Shirt"]
def mats(o,L,pick=lambda c:0):
    o.data.materials.clear(); [o.data.materials.append(bpy.data.materials[m]) for m in L]
    for p in o.data.polygons: p.material_index=pick(p.center); p.use_smooth=True
sole=lambda c:int(c.z<.13)
LO=[]; GH={}      # (object, group, mesh); group -> fine objects
def tag(o,g,big=1.): o.data.attributes.new("scale","FLOAT","POINT").data.foreach_set("value",[big]*len(o.data.vertices)); LO.append((o,g))
for n,g,L,pk in(("Shirt","shirt",["Suit"],None),("Trousers","trousers",["Suit"],None),("Boots","boots",["Boot","Sole"],sole),("Hands","hands",["Glove"],None),("Head","skin",["Skin"],None)): mats(HI[n],L,pk or(lambda c:0)); HI[n].vertex_groups.clear(); GH.setdefault(g,[]).append(HI[n])
def make(q):
    kit.PARTS.clear(); wear.GROUP.clear(); wear.gear(OB,B,HB,q); assert len(kit.PARTS)==len(wear.GROUP),(len(kit.PARTS),len(wear.GROUP)); return list(zip(kit.PARTS,wear.GROUP))
swap=lambda b:b[:-2]+"_r" if b.endswith("_l") else b
BIG={"mask":1.5,"hair":1.0,"tail":.9,"locks":1.0,"straps":1.0,"collar":1.1,"arms":1.1,"cuffs":1.1,"irons":1.1,"tee":.9}
def put(bm,bone,mat,flip,g,q):
    b2=bm.copy()
    if flip:
        for v in b2.verts: v.co.x=-v.co.x
        bmesh.ops.reverse_faces(b2,faces=b2.faces[:])
    bmesh.ops.triangulate(b2,faces=[f for f in b2.faces if len(f.verts)>4]); me=bpy.data.meshes.new("p"); b2.to_mesh(me); b2.free(); o=bpy.data.objects.new(f"{'hi' if q else 'lo'}_{g}",me); sc.collection.objects.link(o); me.materials.append(bpy.data.materials[mat])
    if q: GH.setdefault(g,[]).append(o)
    else: o.vertex_groups.new(name=bone).add(range(len(me.vertices)),1,"REPLACE"); tag(o,g,BIG.get(g,1.))
for q in(1,0):
    for (bm,b,m,mir),g in make(q):
        put(bm,b,m,False,g,q)
        if mir: put(bm,swap(b),m,True,g,q)
# ------------------------------------------------------------------ the light meshes: what is under something goes, the rest is thinned
T_=dict(kv.split("=") for kv in sys.argv[sys.argv.index("--")+1:] if "=" in kv) if "--" in sys.argv else {}
WANT={"Head":1380,"Shirt":1470,"Trousers":1190,"Boots":720,"Hands":1560,**{k:int(v) for k,v in T_.items()}}
wear.trim(OB["Head"],lambda c:c.z>6.06 or c.z<5.17 or c.y>-.16 and c.z>5.70 or math.hypot(c.y+.02,c.z-5.80)<.17 and abs(c.x)>.262)
tris=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
def thin(o,n,weight=None,pairs=9):
    lite.run([o],n,s=1.,weight=weight,drop=False,cull=False,slit_pairs=pairs,quiet=True); a=o.data.attributes.get("nrm"); o.data.attributes.remove(a) if a else 0      # (the painted normals do the shading: plain smooth ones under them)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.mesh.customdata_custom_splitnormals_clear(); [setattr(p,"use_smooth",True) for p in o.data.polygons]; [setattr(e,"use_edge_sharp",False) for e in o.data.edges]; print("GRV thin",o.name,tris(o))
def kface(m,o,c,w):
    x,y,z=c; ax=abs(x)
    if y>-.24: return 6
    if 5.835<z<5.925 and .035<ax<.185: return 700
    if 5.78<z<5.98 and ax<.26 and y<-.3: return 330
    if abs(z-5.60)<.05 and ax<.11: return 500
    return 120 if 5.52<z<5.99 and ax<.21 else 12
def kcloth(m,o,c,w): return 1.6 if any(k.startswith(("lowerarm","calf","clavicle")) for k in w) else 1.
mats(OB["Head"],["Skin"]); OB["Head"].name="PlayerBase_Head"; OB["Head"].data.transform(Matrix.Scale(1/S,4)); mouth.add(OB["Head"],ao); MO=bpy.data.objects["PlayerBase_Mouth"]; OB["Head"].data.transform(Matrix.Scale(S,4)); OB["Head"].data.update()
thin(OB["Head"],WANT["Head"],kface); thin(OB["Shirt"],WANT["Shirt"],kcloth); thin(OB["Trousers"],WANT["Trousers"],kcloth); thin(OB["Boots"],WANT["Boots"]); thin(OB["Hands"],WANT["Hands"])
for n,g,L,pk,big in(("Shirt","shirt",["Suit"],None,1.),("Trousers","trousers",["Suit"],None,.95),("Boots","boots",["Boot","Sole"],sole,.95),("Hands","hands",["Glove"],None,1.35),("Head","skin",["Skin"],None,2.4)): mats(OB[n],L,pk or(lambda c:0)); tag(OB[n],g,big)
for q in("L","R"):      # the eyes: only their front half is ever seen
    o=OB["Eye_"+q]; o.name="PlayerBase_Eye_"+q; c=B["eye_"+q.lower()][0]; wear.trim(o,lambda p,c=c:p.y>c.y+.012); thin(o,WANT.get("Eye",120)); o.data.materials.clear(); o.data.materials.append(bpy.data.materials["Eye"]); [setattr(p,"use_smooth",True) for p in o.data.polygons]; [setattr(v,"name","UVMap") for v in o.data.uv_layers]
# ------------------------------------------------------------------ faces nobody can ever see, under something else of the same limb, go
def rows(o):
    nm=[g.name for g in o.vertex_groups]; out=[]
    for v in o.data.vertices:
        d={}
        for g in v.groups:
            if g.weight>0: l=LIMB[nm[g.group]]; d[l]=d.get(l,0)+g.weight
        t=sum(d.values()); out.append(max(d,key=d.get) if max(d.values())>.9*t else None)
    return out
random.seed(4); D=[]
while len(D)<140:
    d=Vector([random.gauss(0,1) for _ in range(3)])
    if d.length>.1: D.append(d.normalized())
by={}; tot=gone=0; NOCULL=("hands","arms","irons","link0","link1","link2")
for o,g in LO:
    R=rows(o); fl=[]
    for p in o.data.polygons: s={R[i] for i in p.vertices}; fl.append(s.pop() if len(s)==1 else None)
    for l in set(fl)-{None}: by.setdefault(l,[]).append((o,g,[p.index for p,q in zip(o.data.polygons,fl) if q==l]))
dead={}
for l,L in by.items():
    vs,ps=[],[]
    for o,g,F in L: k=len(vs); vs+=[v.co.copy() for v in o.data.vertices]; ps+=[[k+i for i in o.data.polygons[f].vertices] for f in F]
    T=BVHTree.FromPolygons(vs,ps)
    for o,g,F in L:
        if g in NOCULL: continue
        for f in F:
            p=o.data.polygons[f]
            if g=="skin" and p.center.y<-.36 and 5.80<p.center.z<5.97 and abs(p.center.x)<.24: continue      # (beside the eyes a gap would show sky)
            q=[o.data.vertices[i].co for i in p.vertices]; c=p.center; P=[c]+[c.lerp(v,k) for v in q for k in(.45,.92)]+[c.lerp(q[i].lerp(q[i-1],.5),.92) for i in range(len(q))]; tot+=1
            if not any(d.dot(p.normal)>.04 and T.ray_cast(x+p.normal*.0015,d,1.3)[0] is None for x in P for d in D): dead.setdefault(o.name,set()).add(f); gone+=1
for o,g in LO:
    bm=bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.faces[i] for i in dead.get(o.name,())],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
    if g in("mask","straps","buckles","belt","pouch","loop","crowbar","irons"): bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(3 if g!="mask" else 1.5),use_dissolve_boundaries=False,verts=bm.verts[:],edges=bm.edges[:],delimit={"SHARP"})
    bmesh.ops.triangulate(bm,faces=bm.faces[:],quad_method="BEAUTY",ngon_method="BEAUTY"); bm.to_mesh(o.data); bm.free()
print("GRV hidden faces dropped",gone,"of",tot); LO=[(o,g) for o,g in LO if len(o.data.polygons)]; by={}
for o,g in LO: by[g]=by.get(g,0)+tris(o)
print("GRV by group",sorted(((v,k) for k,v in by.items()),reverse=True))
# ------------------------------------------------------------------ one object for each group and mesh, then the sheet
G={}
for o,g in LO: b=max(o.vertex_groups,key=lambda q:sum(w.weight for v in o.data.vertices for w in v.groups if w.group==q.index)).name if len(o.vertex_groups)==1 else None; n="PlayerBase_"+{"shirt":"Shirt","trousers":"Trousers","boots":"Boots","hands":"Hands","skin":"Head"}[g] if g in("shirt","trousers","boots","hands","skin") else name(LIMB[b]); G.setdefault((g,n),[]).append(o)
LOW=[]
def joined(L,n): bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.join() if len(L)>1 else 0; o=bpy.context.view_layer.objects.active; o.name=o.data.name=n; return o
for (g,n),L in G.items():
    for o in L:
        if "UVMap" not in o.data.uv_layers: u=o.data.uv_layers.new(name="UVMap"); old=o.data.uv_layers.get("old"); [setattr(u.data[i],"uv",old.data[i].uv) for i in range(len(u.data))] if old else 0
        if "old" in o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers["old"])
    o=joined(L,f"lo|{g}|{n}"); LOW.append((o,g,n))
for g,L in GH.items(): GH[g]=joined(L,f"hi|{g}")
keep={}
for o,g,n in LOW: a=np.array([v.co[:] for v in o.data.vertices]); keep[o.name]=a; k=np.empty(len(a)); o.data.attributes["scale"].data.foreach_get("value",k); o.data.vertices.foreach_set("co",(a*k[:,None]).ravel().astype(np.float32)); u=o.data.uv_layers["UVMap"]; u.active=True; u.active_render=True
def edit(L): bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
edit([o for o,g,n in LOW if g not in("shirt","trousers","boots","hands","skin")]); bpy.ops.uv.smart_project(angle_limit=math.radians(64),island_margin=.0,correct_aspect=False); bpy.ops.object.mode_set(mode="OBJECT")
for o,g,n in LOW:      # the suit's own cut: fronts and backs, sleeves and legs apart
    if g not in("shirt","trousers","hands"): continue
    A=keep[o.name]; me=o.data
    def lab(p):
        if g=="hands": return (1 if A[p.vertices[0]][0]>0 else -1)*(1 if p.normal.x*A[p.vertices[0]][0]>0 else 2)      # (back and palm)
        c=A[list(p.vertices)].mean(0); a=wear.isarm(c)>.5 if g=="shirt" else c[2]<3.12; return (1 if c[0]>0 else -1)*(2 if a else 0)+10*(p.normal.y>(.0 if g=="shirt" else .0)) if g=="shirt" or a else 10*(p.normal.y>0)
    L=[lab(p) for p in me.polygons]
    EF={}; [EF.setdefault(k,[]).append(p.index) for p in me.polygons for k in p.edge_keys]
    for _ in range(4):      # ragged bits go with what is round them
        for p in me.polygons:
            N=[L[j] for k in p.edge_keys for j in EF[k] if j!=p.index]
            if N: m=max(set(N),key=N.count); L[p.index]=m if N.count(m)>=2 else L[p.index]
    for e in me.edges: f=EF.get(tuple(sorted(e.vertices)),[]); e.use_seam=len(f)==2 and L[f[0]]!=L[f[1]]
def whole(o,want):      # one piece as far as its sharp edges, not cut wherever it curves
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o; me=o.data; bm=bmesh.new(); bm.from_mesh(me)
    for e in bm.edges: e.seam=e.seam or len(e.link_faces)==2 and e.calc_face_angle(0)>math.radians(48) and want is not None
    bm.to_mesh(me); bm.free(); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT"); [setattr(p,"select",want is None or me.materials[p.material_index].name==want) for p in me.polygons]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.unwrap(method="ANGLE_BASED",margin=.0); bpy.ops.object.mode_set(mode="OBJECT")
for o,g,n in LOW:
    if g in("shirt","trousers","hands"): whole(o,None)
    if g=="mask": whole(o,"Mask")
edit([o for o,g,n in LOW]); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0018,margin_method="FRACTION",rotate=True,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
tot=0; R=json.load(open(base.CH+"/r15.json"))["parts"]; ext={}
for o,g,n in LOW:
    o.data.vertices.foreach_set("co",keep[o.name].ravel().astype(np.float32)); o.data.update(); gn=[q.name for q in o.vertex_groups]
    for v in o.data.vertices:      # four bones at most
        w_=sorted(((q.weight,q.group) for q in v.groups),reverse=True); t=sum(w for w,_ in w_[:4])
        for w,i in w_[4:]: o.vertex_groups[i].remove([v.index])
        for w,i in w_[:4]: o.vertex_groups[i].add([v.index],w/t,"REPLACE")
        ext.setdefault(LIMB[gn[w_[0][1]]],[]).append((-v.co.x,v.co.z,v.co.y))
    t=len(o.data.polygons); tot+=t; ar=sum(p.area for p in o.data.polygons); q=np.empty(len(o.data.loops)*2); o.data.uv_layers["UVMap"].data.foreach_get("uv",q); q=q.reshape(-1,3,2); d1,d2=q[:,1]-q[:,0],q[:,2]-q[:,0]; uv=abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]).sum()/2
    print(f"GRV {o.name:32s} tris {t:5d} area {ar:.2f} px/stud@2048 {2048*math.sqrt(uv/ar):.0f}"); o.data.attributes.remove(o.data.attributes["scale"])
eyes=[OB["Eye_L"],OB["Eye_R"]]; te=sum(tris(o) for o in eyes)+tris(MO)
for o in [o for o,*_ in LOW]+list(GH.values())+eyes: o.data.transform(Matrix.Scale(1/S,4)); o.data.update()
for o in [o for o,*_ in LOW]+eyes: o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
for l,p in sorted(ext.items()):
    if not l.startswith("Right"): p=np.array(p); c=np.array(R[l][:3]); h=np.array(R[l][3:])/2; print(f"FIT {l:14s} past the hit part (x,y,z): -{np.round((c-h)-p.min(0),2)} +{np.round(p.max(0)-(c+h),2)}")
print("GRV total",tot,"+ eyes, mouth",te,"=",tot+te,"| fine",sum(tris(o) for o in GH.values()))
bpy.ops.wm.save_as_mainfile(filepath=H+"/work.blend",compress=True)
for o in GH.values(): bpy.data.objects.remove(o)
M={}; [M.setdefault(n,[]).append(o) for o,g,n in LOW]
for n,L in M.items(): o=joined(L,n); print("GRV",n,len(o.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=H+"/graverobber.blend",compress=True)
