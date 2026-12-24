"""Ace_Game.fbx: the whole robot on the skeleton. Ace_Pieces.fbx: the same cut into the 15 limbs, for explosions."""
import bpy,bmesh,os,json; H=os.path.dirname(os.path.abspath(__file__)); F=json.load(open(H+"/../character/game_fit.json"))["limb_of"]
ao=bpy.data.objects["Armature"]; ME=[o for o in bpy.data.objects if o.type=="MESH"]; mat=bpy.data.materials.new("Ace"); glow=bpy.data.materials["Glow"]
for o in ME: o.data.materials.clear(); o.data.materials.append(glow if "Glow" in o.name else mat); [setattr(p,"material_index",0) for p in o.data.polygons]
KW=dict(use_selection=True,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,bake_anim=False,path_mode="STRIP")
def sel(L): bpy.ops.object.select_all(action="DESELECT"); [x.select_set(True) for x in L]; bpy.context.view_layer.objects.active=L[0]
sel([ao]+ME); bpy.ops.export_scene.fbx(filepath=H+"/out/Ace_Game.fbx",object_types={"ARMATURE","MESH"},add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,**KW)
P={}
for o in ME:
    g={v.index:F[v.name] for v in o.vertex_groups}; L=[g[v.groups[0].group] if len(v.groups)==1 else next(g[q.group] for q in v.groups if "Hand" in g[q.group]) for v in o.data.vertices]
    for l in set(L):
        me=o.data.copy(); bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[v for v in bm.verts if L[v.index]!=l],context="VERTS"); bm.to_mesh(me); bm.free()
        n="Glow" if "Glow" in o.name else l; assert n not in P or n=="Glow",n; q=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(q); q.name=n; P[n]=q
sel(list(P.values())); bpy.ops.export_scene.fbx(filepath=H+"/out/Ace_Pieces.fbx",object_types={"MESH"},**KW)
print("EXP",{n:len(q.data.polygons) for n,q in P.items()},len(P))
