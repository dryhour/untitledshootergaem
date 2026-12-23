"""Import the finished FBX into an empty scene and compare it with the .blend."""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, bmesh, numpy as np, poses, cfg
def grab():
    D={}; dg=bpy.context.evaluated_depsgraph_get()
    for o in bpy.data.objects:
        if o.type=="MESH":
            e=o.evaluated_get(dg); D[o.name]=np.array([(e.matrix_world@v.co)[:] for v in e.data.vertices])
    return D
def posed():
    out={}
    for n in("rest","rifle","crouch","allfist"):
        poses.clear()
        if n!="rest": getattr(poses,n)()
        bpy.context.view_layer.update(); out[n]=grab()
    return out
def info():
    a=poses.ao(); return {b.name:(b.parent.name if b.parent else None) for b in a.data.bones}
bpy.ops.wm.open_mainfile(filepath=H+f"/{cfg.OUT}.blend"); 
for b in poses.ao().pose.bones:
    for c in b.constraints: c.mute=True          # the wrist-twist helper lives in the .blend only; compare the bare rigs
A=posed(); IA=info(); mats={m.name for o in bpy.data.objects if o.type=="MESH" for m in o.data.materials}
print("objects in .blend:",sorted(o.name for o in bpy.data.objects),"meshes stored:",sorted(m.name for m in bpy.data.meshes))
for o in bpy.data.objects:
    if o.type!="MESH": continue
    bm=bmesh.new(); bm.from_mesh(o.data); infl=max(len(v.groups) for v in o.data.vertices); un=sum(abs(sum(g.weight for g in v.groups)-1)>1e-3 for v in o.data.vertices)
    print(f"{o.name:22s} loose verts {sum(not v.link_faces for v in bm.verts)}  edges with 3+ faces {sum(len(e.link_faces)>2 for e in bm.edges)}  zero-area faces {sum(f.calc_area()<1e-10 for f in bm.faces)}  max influences {infl}  badly weighted {un}  uv {len(o.data.uv_layers)}"); bm.free()
P=np.vstack(list(A["rest"].values())); print("size m",np.ptp(P,axis=0).round(3),"floor",P[:,2].min().round(4),"centre x",((P[:,0].max()+P[:,0].min())/2).round(4))
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=H+f"/{cfg.OUT}.fbx",automatic_bone_orientation=False)
a=[o for o in bpy.data.objects if o.type=="ARMATURE"]; print("FBX armatures",len(a),"scale",[round(x,4) for x in a[0].scale],"bones",len(a[0].data.bones)); a[0].name="Armature"
for b in a[0].pose.bones: b.rotation_mode="QUATERNION"
print("importer glued pelvis to root:",a[0].data.bones["pelvis"].use_connect); bpy.context.view_layer.objects.active=a[0]; bpy.ops.object.mode_set(mode="EDIT")
for b in a[0].data.edit_bones: b.use_connect=False
bpy.ops.object.mode_set(mode="OBJECT"); IB=info(); print("same bones and parents:",IA==IB); B=posed(); np.save(H+f"/work/rest{cfg.T}.npy",np.array([[*(a[0].matrix_world@b.matrix_local).to_translation(),*b.matrix_local.to_quaternion()] for b in a[0].data.bones]))
for n in A: print(f"{n:8s}","worst difference mm",{k.replace('PlayerBase_',''):(round(float(np.abs(A[n][k]-B[n][k]).max()*1000),3) if A[n][k].shape==B[n][k].shape else "count differs") for k in A[n] if k in B[n]})
