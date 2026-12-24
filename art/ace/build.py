"""Ace: builds the robot (shape.py), joins it into the meshes the game wants, unwraps it, rigs it to the players' own skeleton.
Writes ace.blend. Then bake.py, export.py."""
import sys,os,json,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); CH=os.path.dirname(H)+"/character"
import bpy,bmesh,numpy as np
from mathutils import Matrix,Vector
F=json.load(open(CH+"/game_fit.json")); S=F["studs_per_metre"]; C=Matrix(((-1,0,0),(0,0,1),(0,1,0))); Ci=C.transposed()
def bl(v): M=(Ci@Matrix((v[3:6],v[6:9],v[9:12]))@C).to_4x4(); M.translation=Ci@Vector(v[:3])/S; return M
# the skeleton, with every limb where it is on the game's body at rest
bpy.ops.wm.open_mainfile(filepath=CH+"/PlayerBase_Game.blend"); ao=bpy.data.objects["Armature"]
for o in [o for o in bpy.data.objects if o!=ao]: bpy.data.objects.remove(o)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
for i in list(bpy.data.images): bpy.data.images.remove(i)
bpy.data.orphans_purge(do_recursive=True)
new={}
for b in ao.data.bones:
    l=F["limb_of"].get(b.name); M=bl(F["place"][l]) if l else Matrix(); new[b.name]=(M@b.head_local,M@b.tail_local,(M.to_3x3()@b.matrix_local.to_3x3().col[2]))
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT")
for e in ao.data.edit_bones: e.use_connect=False
for e in ao.data.edit_bones: h,t,z=new[e.name]; e.head,e.tail=h,t; e.align_roll(z)
bpy.ops.object.mode_set(mode="OBJECT")
json.dump({n:[[q*S for q in h],[q*S for q in t]] for n,(h,t,z) in new.items()},open(H+"/bones.json","w"))
import kit,shape
LIMB={**F["limb_of"],"root":"LowerTorso","lowerarm_l>hand_l":"LeftHand","lowerarm_r>hand_r":"RightHand"}
def mesh_of(b,mat):
    l=LIMB[b]
    if mat=="Glow": return "PlayerBase_Glow"
    return "PlayerBase_"+("Head" if l=="Head" else "Hands" if "Hand" in l else "Boots" if "Foot" in l else "Trousers" if l=="LowerTorso" or "Leg" in l else "Shirt")
MATS={"Armor":(.21,.22,.14),"Helmet":(.19,.20,.13),"Cloth":(.33,.26,.16),"Molle":(.29,.23,.14),"Web":(.22,.18,.11),"Scarf":(.36,.31,.21),"Poly":(.05,.05,.052),"Cup":(.12,.13,.09),"Canister":(.16,.18,.12),"Patch":(.34,.28,.18),"Frame":(.13,.135,.14),"Dark":(.075,.078,.082),"Steel":(.45,.45,.45),"Rubber":(.03,.03,.03),"Red":(.6,.05,.03),"Blue":(.05,.2,.7),"Glass":(.02,.04,.05),"Glow":(.1,1,.75),"Grip":(.05,.05,.055),"Emblem":(.03,.03,.03)}
for n,c in MATS.items(): m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_fake_user=True
BIG={"PlayerBase_Head":1.45,"PlayerBase_Hands":1.5,"PlayerBase_Shirt":1.18,"PlayerBase_Boots":.8}      # how much more of the sheet a part gets
G={}; 
def put(bm,bone,mat,flip):
    me=bpy.data.meshes.new("p"); b2=bm.copy()
    if flip: 
        for v in b2.verts: v.co.x=-v.co.x
        bmesh.ops.reverse_faces(b2,faces=b2.faces[:])
        # sharp marks stay with their edges
    b2.to_mesh(me); b2.free(); me.materials.append(bpy.data.materials[mat]); o=bpy.data.objects.new("p",me); bpy.context.scene.collection.objects.link(o)
    
    if ">" in bone:       # top to bottom, from one bone to the other
        zs=[v.co.z for v in me.vertices]; hi,lo=max(zs),min(zs); A,B=[o.vertex_groups.new(name=q) for q in bone.split(">")]
        for v in me.vertices: t=min(max((3.155-v.co.z)/(3.155-3.035),.002),.998); A.add([v.index],1-t,"REPLACE"); B.add([v.index],t,"REPLACE")
    else: o.vertex_groups.new(name=bone).add(range(len(me.vertices)),1,"REPLACE")
    n=mesh_of(bone,mat); k=BIG.get(n,1); a=me.attributes.new("scale","FLOAT","POINT"); a.data.foreach_set("value",[k]*len(me.vertices)); G.setdefault(n,[]).append(o)
# faces nobody can ever see, shut in by the rest of the same rigid limb, go
from mathutils.bvhtree import BVHTree
import random
def cull():
    by={}; [by.setdefault((b if ">" in b or b.startswith(("spine","neck","head","thumb","index","middle","ring","pinky")) else LIMB[b]),[]).append(bm) for bm,b,m,_ in kit.PARTS]
    random.seed(4); D=[]
    while len(D)<90:
        d=Vector([random.gauss(0,1) for _ in range(3)])
        if d.length>.1: D.append(d.normalized())
    gone=tot=0
    for L in by.values():
        vs,ps=[],[]
        for bm in L: bm.verts.index_update(); k=len(vs); vs+=[v.co.copy() for v in bm.verts]; ps+=[[k+v.index for v in f.verts] for f in bm.faces]
        T=BVHTree.FromPolygons(vs,ps)
        for bm in L:
            bm.normal_update(); dead=[]
            for f in bm.faces:
                c=f.calc_center_median(); P=[c]+[c.lerp(v.co,k) for v in f.verts for k in(.4,.7,.93)]+[c.lerp(e.verts[0].co.lerp(e.verts[1].co,t),k) for e in f.edges for t in(.25,.5,.75) for k in(.5,.93)]
                if not any(d.dot(f.normal)>.05 and T.ray_cast(p+f.normal*.0015,d,1.2)[0] is None for p in P for d in D): dead.append(f)
            tot+=len(bm.faces); gone+=len(dead); bmesh.ops.delete(bm,geom=dead,context="FACES")
    print("ACE hidden faces dropped",gone,"of",tot)
cull()
swap=lambda b:b.replace("_l>","_r>")[:-2]+"_r" if b.endswith("_l") else b
for bm,b,m,mir in kit.PARTS:
    put(bm,b,m,False)
    if mir: put(bm,swap(b),m,True)
OUT=[]
for n,L in G.items():
    soft=lambda f:mats[f.material_index] in("Helmet","Scarf")      # evenly round: flattening it folds it over
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name=n; OUT.append(o); mats=[m.name for m in o.data.materials]
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.dissolve_degenerate(bm,dist=1e-5,edges=bm.edges[:]);
    bmesh.ops.dissolve_limit(bm,angle_limit=math.radians(5.5),use_dissolve_boundaries=False,verts=[v for v in bm.verts if not any(soft(f) for f in v.link_faces)],edges=[e for e in bm.edges if not any(soft(f) for f in e.link_faces)],delimit={"MATERIAL","SHARP"}); bmesh.ops.triangulate(bm,faces=bm.faces[:],quad_method="BEAUTY",ngon_method="BEAUTY"); bm.to_mesh(o.data); bm.free()
if "nouv" not in sys.argv:
    # one sheet for all of it: unwrap with the parts that matter blown up
    keep={}
    for o in OUT: a=np.array([v.co[:] for v in o.data.vertices]); keep[o.name]=a; k=np.empty(len(a)); o.data.attributes["scale"].data.foreach_get("value",k); o.data.vertices.foreach_set("co",(a*k[:,None]).ravel().astype(np.float32)); o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT"); U=[o for o in OUT if o.name!="PlayerBase_Glow"]; [o.select_set(True) for o in U]; bpy.context.view_layer.objects.active=U[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(58),island_margin=.0,correct_aspect=False); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0011,margin_method="FRACTION",rotate=True,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    for o in OUT: o.data.vertices.foreach_set("co",keep[o.name].ravel().astype(np.float32)); o.data.update()
tot=0
for o in OUT:
    o.data.attributes.remove(o.data.attributes["scale"]); o.data.transform(Matrix.Scale(1/S,4)); o.parent=ao; m=o.modifiers.new("Armature","ARMATURE"); m.object=ao
    c=np.array([v.co[:] for v in o.data.vertices])*S; t=len(o.data.polygons); tot+=t; ar=sum(p.area for p in o.data.polygons)*S*S
    uv=0
    if o.data.uv_layers: q=np.empty(len(o.data.loops)*2); o.data.uv_layers[0].data.foreach_get("uv",q); q=q.reshape(-1,3,2); d1,d2=q[:,1]-q[:,0],q[:,2]-q[:,0]; uv=abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]).sum()/2
    print(f"ACE {o.name:20s} tris {t:5d} area {ar:.2f} uv {uv:.3f} px/stud@2048 {2048*math.sqrt(uv/ar):.0f} x {c[:,0].min():.2f}..{c[:,0].max():.2f} y {c[:,1].min():.2f}..{c[:,1].max():.2f} z {c[:,2].min():.2f}..{c[:,2].max():.2f}")
by={}
for bm,bn,mt,mi in kit.PARTS: k=(bn,mt); by[k]=by.get(k,0)+sum(len(f.verts)-2 for f in bm.faces)*(2 if mi else 1)
print("ACE heavy",sorted(((v,k) for k,v in by.items()),reverse=True)[:22]); print("ACE total",tot,"parts",len(kit.PARTS))
R=json.load(open(CH+"/r15.json"))["parts"]; ext={}       # how far each limb goes past its hit part
for o in OUT:
    g={q.index:q.name for q in o.vertex_groups}
    for v in o.data.vertices: l=LIMB[g[v.groups[-1].group]]; ext.setdefault(l,[]).append((-v.co.x*S,v.co.z*S,v.co.y*S))
for l,p in sorted(ext.items()):
    if l.startswith("Right"): continue
    p=np.array(p); c=np.array(R[l][:3]); h=np.array(R[l][3:])/2; print(f"FIT {l:14s} past the hit part (x,y,z): -{np.round((c-h)-p.min(0),2)} +{np.round(p.max(0)-(c+h),2)}")
bpy.ops.wm.save_as_mainfile(filepath=H+"/ace.blend",compress=True)
