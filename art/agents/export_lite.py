"""What Studio gets of a light agent:  blender -b <x>_lite.blend --python export_lite.py -- Name [triangles for the pieces]
<folder>/out/<Name>_Lite.fbx: skeleton and every skinned mesh, eyes and mouth too. <Name>_LitePieces.fbx: the same body, a little lighter
still, its mouth shut, cut into the 15 limbs by the folder's own export.py."""
import bpy,sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import agents,lite,mouth
a=sys.argv[sys.argv.index("--")+1:]; n=a[0]; target=int(a[1]) if len(a)>1 else 8700; d,f,pre,_,prot=agents.A[n]; D=f"{agents.ART}/{d}"; ao=bpy.data.objects["Armature"]; OB=[o for o in bpy.data.objects if o.type=="MESH"]
KW=dict(use_selection=True,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,bake_anim=False,path_mode="STRIP")
keep={o.name:[m for m in o.data.materials] for o in OB}; idx={o.name:[p.material_index for p in o.data.polygons] for o in OB}
one={k:bpy.data.materials.new(n+k) for k in("Body","Eye","Glow","Mouth")}
for o in OB: k=next((k for k in("Eye","Glow","Mouth") if k in o.name[11:]),"Body"); o.data.materials.clear(); o.data.materials.append(one[k]); [setattr(p,"material_index",0) for p in o.data.polygons]
bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in [ao]+OB]; bpy.context.view_layer.objects.active=ao
bpy.ops.export_scene.fbx(filepath=f"{D}/out/{n}_Lite.fbx",object_types={"ARMATURE","MESH"},add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,**KW); print("EXP body",sum(lite.tris(o) for o in OB),{o.name[11:]:lite.tris(o) for o in OB})
# the pieces: no jaw, no mouth; then the folder's own cutting
for o in OB:
    o.data.materials.clear(); [o.data.materials.append(m) for m in keep[o.name]]; [setattr(p,"material_index",i) for p,i in zip(o.data.polygons,idx[o.name])]
m=bpy.data.objects.get("PlayerBase_Mouth"); OB=[o for o in OB if o!=m]
if m: bpy.data.objects.remove(m)
for o in OB:
    R=mouth.rows(o)
    if any(k in r for r in R for k in("jaw","lip_l","lip_r")):
        for r in R: x=sum(r.pop(k,0) for k in("jaw","lip_l","lip_r")); r["head"]=r.get("head",0)+x
        mouth.write(o,[{k:w for k,w in r.items() if w>0} for r in R])
lite.run(OB,target,weight=agents.weight,floors={"PlayerBase_Eye_L":50,"PlayerBase_Eye_R":50},protect=prot,drop=False,cull=False,slit_pairs=6,image=f"{D}/tex/{pre}_Color.png")
if n!="Robot":      # the sleeves are cut off at a slanting plane: finer triangles there, or the cut takes bites out of them
    import bmesh; from mathutils import Vector as V
    o=bpy.data.objects["PlayerBase_Shirt"]; h=ao.data.bones["upperarm_l"].head_local; bm=bmesh.new(); bm.from_mesh(o.data)
    for k in(1,-1):
        p=V((k*(abs(h.x)+.012),0,h.z)); nn=V((k*.93,0,-.36)).normalized()
        for off in(-.045,-.02,0,.02):
            q=p+nn*off; F=[f for f in bm.faces if f.calc_center_median().x*k>.09 and (f.calc_center_median()-p).length<.16]; bmesh.ops.bisect_plane(bm,geom=list({x for f in F for x in [f,*f.edges,*f.verts]}),dist=1e-5,plane_co=q,plane_no=nn)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3]); bm.to_mesh(o.data); bm.free()
src=open(f"{D}/export.py").read().replace('/../character/','/../character/'); g=f"{pre}_Game.fbx"; q=f"{pre}_Pieces.fbx"; assert g in src and q in src
src=src.replace(f"/out/{g}",f"/out/_{n}_tmp.fbx").replace(f"/out/{q}",f"/out/{n}_LitePieces.fbx")
src=src.replace("        if k_:\n","        if 0:\n")      # (flat lids: a third of the triangles)
new="q=bpy.data.objects.new(n,me);"; assert src.count(new)==1; src=src.replace(new,new+" lite.normals(q);"); exec(compile(src,f"{D}/export.py","exec"),{"__file__":f"{D}/export.py","__name__":"x","lite":lite})
os.remove(f"{D}/out/_{n}_tmp.fbx"); L=[o for o in bpy.context.selected_objects if o.type=="MESH"]; print("EXP pieces",len(L),sum(lite.tris(o) for o in L))
