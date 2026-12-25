"""Ghost_Sheet.fbx: the sheet with bones for it to ripple by. Then pictures of it against black.  -- [look]"""
import bpy, sys, os, math, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shape import *
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
p = load(); R, S, _ = p.shape
pick = sorted(set([0, 2, 4, 6, 8, 10, 12, 14] + list(range(16, 58, 2)) + [59, 60])); G = p[pick]; rows = len(pick)
V = [tuple(G[0].mean(0) + [0, 0, .015])] + [tuple(x) for x in G.reshape(-1, 3)]
F, UV = [], []
vt = [k / (R - 1) for k in pick]; vt_ = [.004 + x * .985 for x in vt]  # (clear of the picture's edge, or the hem shows as a line)
at = lambda j, i: 1 + j * S + i % S
for i in range(S):
    F.append((0, at(0, i), at(0, i + 1))); UV.append(((i + .5) / S, 0, i / S, vt_[0], (i + 1) / S, vt_[0]))
for j in range(rows - 1):
    for i in range(S):
        F.append((at(j, i), at(j + 1, i), at(j + 1, i + 1), at(j, i + 1))); UV.append((i / S, vt_[j], i / S, vt_[j + 1], (i + 1) / S, vt_[j + 1], (i + 1) / S, vt_[j]))
me = bpy.data.meshes.new("Sheet"); me.from_pydata(V, [], F)
uv = me.uv_layers.new(name="UVMap"); k = 0
for u in UV:
    for q in range(0, len(u), 2): uv.data[k].uv = (u[q], 1 - u[q + 1]); k += 1
me.validate(); me.shade_smooth()
ob = bpy.data.objects.new("Sheet", me); sc.collection.objects.link(ob)
import bmesh
bm = bmesh.new(); bm.from_mesh(me); up_ = sum(f.normal.dot(f.calc_center_median() - __import__("mathutils").Vector((0, .3, 3.5))) for f in bm.faces)
if up_ < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
bm.to_mesh(me); bm.free()
# bones: one in the head, and eight chains of three down the sheet, all turned the same way
AR = bpy.data.armatures.new("Rig"); ao = bpy.data.objects.new("Armature", AR); sc.collection.objects.link(ao); bpy.context.view_layer.objects.active = ao
bpy.ops.object.mode_set(mode="EDIT")
def bone(n, h, parent=None):
    b = AR.edit_bones.new(n); b.head = h; b.tail = (h[0], h[1], h[2] + .3); b.parent = parent; return b
root = bone("root", (0, 0, 4.2)); C = 8; J = (.36, .62, .88)
for c in range(C):
    up = root
    for q, v in enumerate(J): i = c * S // C; r = int(v * (R - 1)); up = bone(f"c{c}_{q + 1}", tuple(p[r - 2:r + 3, i].mean(0)), up)
bpy.ops.object.mode_set(mode="OBJECT")
g = {b.name: ob.vertex_groups.new(name=b.name) for b in AR.bones}
g["root"].add([0], 1, "REPLACE"); knots = [.12] + list(J)
for j in range(rows):
    v = vt[j]
    lay = [max(0, 1 - abs(np.interp(v, knots, range(4)) - q)) for q in range(4)]
    for i in range(S):
        t = i / S * C; a = int(t) % C; m = t - int(t); w = {}
        w["root"] = lay[0]
        for q in range(1, 4): w[f"c{a}_{q}"] = lay[q] * (1 - m); w[f"c{(a + 1) % C}_{q}"] = lay[q] * m
        for n, x in w.items():
            if x > .004: g[n].add([at(j, i)], x, "REPLACE")
ob.parent = ao; m = ob.modifiers.new("Armature", "ARMATURE"); m.object = ao
print("BUILD tris", sum(len(f.vertices) - 2 for f in me.polygons), "bones", len(AR.bones), "size", p.min((0, 1)).round(2), p.max((0, 1)).round(2))
mat = bpy.data.materials.new("Sheet"); me.materials.append(mat)
bpy.ops.object.select_all(action="SELECT"); bpy.context.view_layer.objects.active = ao
bpy.ops.export_scene.fbx(filepath=HERE + "/out/Ghost_Sheet.fbx", object_types={"ARMATURE", "MESH"}, add_leaf_bones=False, primary_bone_axis="Y", secondary_bone_axis="X", use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF", use_mesh_modifiers=False, bake_anim=False, path_mode="STRIP")
if "look" in sys.argv:
    mat.use_nodes = True; t = mat.node_tree; t.nodes.clear(); im = t.nodes.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(HERE + "/out/Sheet_Color.png")
    e = t.nodes.new("ShaderNodeEmission"); tr = t.nodes.new("ShaderNodeBsdfTransparent"); mx = t.nodes.new("ShaderNodeMixShader"); o = t.nodes.new("ShaderNodeOutputMaterial")
    L = t.links; L.new(im.outputs[0], e.inputs[0]); L.new(im.outputs[1], mx.inputs[0]); L.new(tr.outputs[0], mx.inputs[1]); L.new(e.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], o.inputs[0])
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.004, .005, .007, 1)
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.transparent_max_bounces = 8; sc.view_settings.view_transform = "Standard"
    for n, a in enumerate((0, 32, 90, 180)):
        q = ob.copy(); sc.collection.objects.link(q); q.modifiers.clear(); q.parent = None; q.rotation_euler.z = math.radians(-a); q.location = ((0, 6.2, 12.0, 20.5)[n], 0, 0)
    ob.hide_render = True
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 26; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); co.location = (9.6, -50, 3.2); co.rotation_euler = (math.radians(90), 0, 0); sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = 1800, 500; sc.render.filepath = HERE + "/out/look.png"; bpy.ops.render.render(write_still=True)
