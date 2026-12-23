"""Stage 2: mesh + skeleton + weights + UVs + material -> PlayerBase.blend"""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, bmesh, numpy as np, math, cfg
from mathutils import Vector
d=np.load(H+f"/work/mesh{cfg.T}.npz"); SP=np.load(H+"/work/mesh.npz")["P"]   # joints always come from the first character
P,F,W=d["P"],d["F"],d["W"].copy(); bones=[str(b) for b in d["bones"]]; J={b:(Vector(j[:3]),Vector(j[3:])) for b,j in zip(bones,d["J"])}
ix={b:i for i,b in enumerate(bones)}
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
sc.unit_settings.system="METRIC"; sc.unit_settings.scale_length=1; sc.render.fps=30
col=bpy.data.collections.new("PlayerBase"); sc.collection.children.link(col)
# ---------------- skeleton
parent={"pelvis":"root","spine_01":"pelvis","spine_02":"spine_01","spine_03":"spine_02","neck_01":"spine_03","head":"neck_01"}
for s in ("_l","_r"):
    parent.update({"clavicle"+s:"spine_03","upperarm"+s:"clavicle"+s,"lowerarm"+s:"upperarm"+s,"hand"+s:"lowerarm"+s,
      "thigh"+s:"pelvis","calf"+s:"thigh"+s,"foot"+s:"calf"+s,"ball"+s:"foot"+s})
    for f in ("thumb","index","middle","ring","pinky"):
        parent[f+"_01"+s]="hand"+s; parent[f+"_02"+s]=f+"_01"+s; parent[f+"_03"+s]=f+"_02"+s
assert set(parent)==set(bones),set(parent)^set(bones)
tail={b:J[b][1].copy() for b in bones}
for a,b in (("spine_01","spine_02"),("spine_02","spine_03"),("spine_03","neck_01"),("neck_01","head"),("pelvis","spine_01")): tail[a]=J[b][0].copy()
for s in ("_l","_r"):
    for a,b in (("clavicle","upperarm"),("upperarm","lowerarm"),("lowerarm","hand"),("thigh","calf"),("calf","foot"),("foot","ball"),("hand","middle_01")): tail[a+s]=J[b+s][0].copy()
    for f in ("thumb","index","middle","ring","pinky"):
        tail[f+"_01"+s]=J[f+"_02"+s][0].copy(); tail[f+"_02"+s]=J[f+"_03"+s][0].copy()
for s in ("_l","_r"):     # knee hinge in the middle of the leg, not behind the kneecap
    k=J["calf"+s][0]; a=SP[(np.abs(SP[:,2]-k.z)<.015)&(np.abs(SP[:,0]-k.x)<.09)]; f0,f1=a[:,1].min(),a[:,1].max(); y=f0+(f1-f0)*.50
    print("knee",s,"front",round(f0,3),"back",round(f1,3),"hinge",round(k.y,3),"->",round(y,3)); J["calf"+s]=(Vector((k.x,y,k.z)),J["calf"+s][1]); tail["thigh"+s]=J["calf"+s][0].copy()
for b in ("pelvis","spine_01","spine_02","spine_03","neck_01","head"): J[b][0].x=0; tail[b].x=0
tail["head"]=Vector((0,J["head"][0].y,SP[:,2].max()))
FWD,UP=Vector((0,-1,0)),Vector((0,0,1)); flex={}
for b in ("pelvis","spine_01","spine_02","spine_03","neck_01","head"): flex[b]=FWD
for s in ("_l","_r"):
    u=(tail["upperarm"+s]-J["upperarm"+s][0]).normalized(); f=tail["lowerarm"+s]-J["lowerarm"+s][0]; e=(f-u*f.dot(u)).normalized()
    flex["upperarm"+s]=flex["lowerarm"+s]=e; flex["clavicle"+s]=UP; flex["thigh"+s]=FWD; flex["calf"+s]=-FWD; flex["foot"+s]=UP; flex["ball"+s]=UP
    a,b=J["index_01"+s][0],J["pinky_01"+s][0]; n=(b-a).cross(J["hand"+s][0]-a).normalized()
    if n.x*(1 if s=="_l" else -1)>0: n=-n            # palm faces the thigh
    flex["hand"+s]=n
    for g in ("index","middle","ring","pinky"):
        for k in "123": flex[f"{g}_0{k}{s}"]=n
    for k in "123": flex[f"thumb_0{k}{s}"]=(b-tail["thumb_03"+s]).normalized()
arm=bpy.data.armatures.new("PlayerBase_Skeleton"); ao=bpy.data.objects.new("Armature",arm); col.objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT")
def add(n,h,t,p,z,deform=True):
    e=arm.edit_bones.new(n); e.head,e.tail=h,t; e.align_roll(z); e.use_deform=deform; e.use_connect=False
    if p: e.parent=arm.edit_bones[p]
add("root",(0,0,0),(0,0,.12),None,FWD,False)
for b in parent: add(b,J[b][0],tail[b],parent[b],flex[b])
for s in ("_l","_r"):
    h,t=J["lowerarm"+s][0],tail["lowerarm"+s]; add("lowerarm_twist_01"+s,h.lerp(t,.55),h.lerp(t,.9),"lowerarm"+s,flex["lowerarm"+s])
EY=np.load(H+"/work/mesh.npz")["eye"]          # eyes: +X looks up, +Z looks to the character's left
for s,k in (("_l",1),("_r",-1)): c=Vector((EY[0]*k,EY[1],EY[2])); add("eye"+s,c,c+Vector((0,-.03,0)),"head",UP)
bpy.ops.object.mode_set(mode="OBJECT"); arm.display_type="OCTAHEDRAL"; ao.show_in_front=True
for n,m in (("Core",lambda b:b in("root","pelvis","neck_01","head","eye_l","eye_r") or b.startswith("spine")),("Arms",lambda b:b.startswith(("clav","upperarm","lowerarm","hand"))),
            ("Fingers",lambda b:b.startswith(("thumb","index","middle","ring","pinky"))),("Legs",lambda b:b.startswith(("thigh","calf","foot","ball")))):
    c=arm.collections.new(n); [c.assign(b) for b in arm.bones if m(b.name)]
for b in ao.pose.bones: b.rotation_mode="QUATERNION"
# ---------------- weights
EF={}; VE=[set() for _ in P]
for f in F:
    for k in range(4): a,b=int(f[k]),int(f[(k+1)%4]); VE[a].add(b); VE[b].add(a)
nb=[np.array(sorted(v)) for v in VE]
def relax(W,mask,it,f=.5):
    idx=np.where(mask>0)[0]
    for _ in range(it):
        A=np.array([W[nb[i]].mean(0) for i in idx]); W[idx]+=(A-W[idx])*(f*mask[idx])[:,None]
    return W
exec(open(H+"/weights_tune.py").read()) if os.path.exists(H+"/weights_tune.py") else None
names=bones+["lowerarm_twist_01_l","lowerarm_twist_01_r","eye_l","eye_r"]; W=np.hstack([W,np.zeros((len(P),4))])
for k,s in enumerate(("_l","_r")):
    h,t=np.array(J["lowerarm"+s][0]),np.array(tail["lowerarm"+s]); u=((P-h)@(t-h))/((t-h)@(t-h)); g=np.clip((u-.25)/.5,0,1); g=g*g*(3-2*g)
    i=ix["lowerarm"+s]; W[:,len(bones)+k]=W[:,i]*g; W[:,i]*=1-g
W[W<.004]=0; o=np.argsort(-W,axis=1); 
for r in range(len(P)): W[r,o[r,4:]]=0
W/=W.sum(1,keepdims=True)
# ---------------- mesh object
me=bpy.data.meshes.new("PlayerBase_Body"); me.from_pydata(P.tolist(),[],F.tolist()); me.shade_smooth(); ob=bpy.data.objects.new("PlayerBase_Body",me); col.objects.link(ob)
for j,n in enumerate(names):
    g=ob.vertex_groups.new(name=n)
    for i in np.where(W[:,j]>0)[0]: g.add([int(i)],float(W[i,j]),"REPLACE")
seam={frozenset(map(int,e)) for e in d["seam"]}
for e in me.edges: e.use_seam=frozenset(e.vertices) in seam
bpy.context.view_layer.objects.active=ob; ob.select_set(True); me.uv_layers.new(name="UVMap")
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.uv.unwrap(method="ANGLE_BASED",margin=.004); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.004,rotate=True); bpy.ops.object.mode_set(mode="OBJECT")
m=bpy.data.materials.new("M_PlayerBase_Neutral"); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value=(.36,.35,.34,1); b.inputs["Roughness"].default_value=.62; b.inputs["Metallic"].default_value=0; m.diffuse_color=(.62,.6,.58,1); me.materials.append(m)
ob.parent=ao; mo=ob.modifiers.new("Armature","ARMATURE"); mo.object=ao; mo.use_deform_preserve_volume=False
for s in ("_l","_r"):
    c=ao.pose.bones["lowerarm_twist_01"+s].constraints.new("COPY_ROTATION"); c.target=ao; c.subtarget="hand"+s
    c.use_x=c.use_z=False; c.target_space=c.owner_space="LOCAL"; c.influence=.6; c.euler_order="YXZ"
bpy.ops.wm.save_as_mainfile(filepath=H+f"/work/rigged{cfg.T}.blend")
print("bones",len(arm.bones),"verts",len(me.vertices),"quads",sum(len(p.vertices)==4 for p in me.polygons),"/",len(me.polygons),"islands uv ok","max infl",int((W>0).sum(1).max()),"unweighted",int((W.sum(1)<.99).sum()))
for b in ("upperarm_l","lowerarm_l","calf_l","index_02_l","thumb_02_l"): 
    x=arm.bones[b].matrix_local.to_3x3(); print(b,"X",[round(v,2) for v in x.col[0]],"Y",[round(v,2) for v in x.col[1]],"Z",[round(v,2) for v in x.col[2]])
