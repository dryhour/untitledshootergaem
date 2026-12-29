"""One more loc at the front of his right side (the viewer's left), where there was a gap: the front one of the other side, mirrored, with its
picture and its weights. Works on the finished .fbx, so run it again after making that anew (lids.py for the head, export.py for the pieces):
  blender -b --factory-startup --python dread.py -- ../agents/out/Reaper_Head.fbx out.fbx"""
import bpy,sys; import numpy as np; from mathutils import Vector as V
a,b=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=a)
HD=next(o for o in bpy.data.objects if o.type=="MESH" and o.name in("PlayerBase_Head","Head")); me=HD.data; n=len(me.vertices); par=list(range(n))
def f(i):
    while par[i]!=i: par[i]=par[par[i]]; i=par[i]
    return i
for e in me.edges: par[f(e.vertices[0])]=f(e.vertices[1])
L={}; [L.setdefault(f(i),[]).append(i) for i in range(n)]; M=HD.matrix_world; at=np.array([(M@v.co)[:] for v in me.vertices]); L=[c for c in L.values() if len(c)==30]; assert len(L)==30,len(L)
src=min((c for c in L if at[c][:,0].mean()>0),key=lambda c:(at[c][:,1].mean()>-.07,at[c][np.argsort(at[c][:,2])[-5:],0].mean()))      # of the front ones, the one that grows nearest the parting
print("REC loc from",at[src].mean(0).round(3),"top",at[src[int(at[src][:,2].argmax())]].round(3))
nor=[tuple(l.normal) for l in me.loops] if not me.has_custom_normals else [tuple(c.vector) for c in me.corner_normals]; print("REC custom normals",me.has_custom_normals)
G={g.index:g.name for g in HD.vertex_groups}
def group(m): return HD.vertex_groups.get(m) or HD.vertex_groups.new(name=m)
def other(m):
    m=m.replace("swing_loc_l","swing_loc_r"); m=m[:-2]+"_r" if m.endswith("_l") else m; return m
V0=[v.co[:] for v in me.vertices]; F=[(list(p.vertices),list(p.loop_indices),p.use_smooth,p.material_index) for p in me.polygons]; uv=[u.uv[:] for u in me.uv_layers[0].data]; W=[[(G[g.group],g.weight) for g in v.groups] for v in me.vertices]; I=M.inverted()
new={i:n+k for k,i in enumerate(src)}
for i in src: p=at[i]; V0.append((I@V((-p[0],p[1],p[2])))[:]); W.append([(other(g),w) for g,w in W[i]])
N3=M.to_3x3()
def flip(q): w=(N3@V(q)).normalized(); return (N3.inverted()@V((-w.x,w.y,w.z))).normalized()[:]
for vs,ls,s,m in [x for x in F if x[0][0] in new]: k=len(uv); F.append(([new[i] for i in vs[::-1]],list(range(k,k+len(vs))),s,m)); uv+=[uv[l] for l in ls[::-1]]; nor+=[flip(nor[l]) for l in ls[::-1]]
ne=bpy.data.meshes.new(me.name+"_"); ne.from_pydata(V0,[],[x[0] for x in F]); [ne.materials.append(m) for m in me.materials]; u=ne.uv_layers.new(name=me.uv_layers[0].name)
flat=[l for x in F for l in x[1]]; u.data.foreach_set("uv",np.array([uv[l] for l in flat],np.float32).ravel()); ne.polygons.foreach_set("use_smooth",[x[2] for x in F]); ne.polygons.foreach_set("material_index",[x[3] for x in F]); ne.normals_split_custom_set([nor[l] for l in flat]); ne.update()
nm=me.name; HD.data=ne; bpy.data.meshes.remove(me); ne.name=nm
for i in sorted(G): group(G[i])      # (the names went with the old mesh)
for i,w in enumerate(W):
    for g,q in w: group(g).add([i],q,"REPLACE")
print("REC triangles",sum(len(p.vertices)-2 for p in ne.polygons),"new weights",sorted({g for w in W[n:] for g,_ in w}))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=b,object_types={"ARMATURE","MESH"},add_leaf_bones=False,primary_bone_axis="Y",secondary_bone_axis="X",use_armature_deform_only=False,use_selection=True,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",mesh_smooth_type="OFF",use_mesh_modifiers=False,bake_anim=False,path_mode="STRIP")
