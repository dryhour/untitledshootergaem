# The sea for Oilrig: a few big triangles with the swell; everything smaller is painted (tex.py).
#   blender -b --factory-startup -P sea.py -- [step] [out folder]     writes sea.blend, sea.glb and previews, and sea.json (what is in it)
# One sheet, laid four times side by side by the storm, that slides with its waves (StormController). (Two that slid through each other cut hard lines where they met.) So:
#  - swell, grid and picture all repeat every 512 studs, and it can jump back that far without being seen;
#  - the waves run along x -3, z 1 (Roblox), which is its course.
import bpy, math, os, sys, json
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__)); a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
STEP, OUT = float(a[0]) if a else 64, a[1] if len(a) > 1 else HERE
PERIOD, HALF, LEVEL = 512, 1024, -58
SWELL = ((-3, 1, 2.3, .4), (-2, 1, 2.6, 2.1), (-2, 0, 2.2, 4.4), (-3, 0, 1.2, 1.3), (-1, 1, 1.4, 5.2), (-1, -1, .9, 3.0), (-1, 2, .8, .9), (-2, -1, .9, 5.9))   # waves in 512 studs along x and z; studs high; where they start
T = 2 * math.pi / PERIOD
def swell(x, z):        # height, and how it slopes
    h = sx = sz = 0
    for kx, kz, a, p in SWELL: t = T * (kx * x + kz * z) + p; h += a * math.sin(t); sx += a * T * kx * math.cos(t); sz += a * T * kz * math.cos(t)
    return h, sx, sz
bpy.ops.wm.read_factory_settings(use_empty=True)
n = round(2 * HALF / STEP); assert abs(PERIOD / STEP - round(PERIOD / STEP)) < 1e-6
at = [(i * STEP - HALF, j * STEP - HALF) for j in range(n + 1) for i in range(n + 1)]
# Blender (x, y, z) is Roblox (x, z, -y)
verts = [(x, -z, swell(x, z)[0]) for x, z in at]; tris = []
for j in range(n):
    for i in range(n):
        p, q, r, s = j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i
        tris += [(p, s, r), (p, r, q)] if (i + j) % 2 else [(p, s, q), (s, r, q)]        # cut one way, then the other
me = bpy.data.meshes.new('Sea'); me.from_pydata(verts, [], tris); uv = me.uv_layers.new(name='UVMap')
for l in me.loops: x, z = at[l.vertex_index]; uv.data[l.index].uv = ((2 * x + z) / PERIOD, -(-x + 2 * z) / PERIOD)
me.shade_smooth(); me.normals_split_custom_set_from_vertices([Vector((-sx, sz, 1)).normalized() for _, sx, sz in (swell(x, z) for x, z in at)])
ob = bpy.data.objects.new('Sea', me); bpy.context.scene.collection.objects.link(ob); me.validate()
hs = [v[2] for v in verts]; top = max(range(len(at)), key=lambda i: hs[i])
json.dump({'step': STEP, 'triangles': len(me.polygons), 'vertices': len(me.vertices), 'low': min(hs), 'high': max(hs), 'highest at (x, z)': at[top]}, open(OUT + '/sea.json', 'w'), indent=1)
ob.select_set(True); bpy.context.view_layer.objects.active = ob
bpy.ops.export_scene.gltf(filepath=OUT + '/sea.glb', export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_materials='NONE', export_animations=False)

# ---- how it looks, roughly as in the map
m = bpy.data.materials.new('Water'); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); me.materials.append(m)
def pic(name, plain):
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{HERE}/tex/Water_{name}.png')
    if plain: t.image.colorspace_settings.name = 'Non-Color'
    return t.outputs['Color']
nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(pic('Normal', True), nm.inputs['Color']); nt.links.new(nm.outputs[0], b.inputs['Normal']); nt.links.new(pic('Color', False), b.inputs['Base Color']); nt.links.new(pic('Rough', True), b.inputs['Roughness'])
ob.location.z = LEVEL
red = bpy.data.materials.new('Red'); red.use_nodes = True; next(x for x in red.node_tree.nodes if x.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (.4, .05, .02, 1)
for x, y in ((-150, -90), (-150, 90), (0, -90), (0, 90), (150, -90), (150, 90)): bpy.ops.mesh.primitive_cylinder_add(radius=11, depth=90, location=(x, y, -45)); bpy.context.object.data.materials.append(red)
sc = bpy.context.scene; w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; bg = next(x for x in w.node_tree.nodes if x.type == 'BACKGROUND')
g, r, tc, sp = (w.node_tree.nodes.new(k) for k in ('ShaderNodeValToRGB', 'ShaderNodeMath', 'ShaderNodeTexCoord', 'ShaderNodeSeparateXYZ'))
w.node_tree.links.new(tc.outputs['Generated'], sp.inputs[0]); w.node_tree.links.new(sp.outputs['Z'], g.inputs[0]); w.node_tree.links.new(g.outputs[0], bg.inputs[0])
g.color_ramp.elements[0].color, g.color_ramp.elements[1].color = (.46, .50, .53, 1), (.20, .24, .29, 1); bg.inputs[1].default_value = 1
sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 1.6; sun.data.angle = .3; sun.rotation_euler = (.9, 0, 2.2); sc.collection.objects.link(sun)
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_end = 4000; cam.data.lens_unit = 'FOV'; cam.data.angle = 1.4
sc.render.engine = 'BLENDER_EEVEE'; sc.eevee.taa_render_samples = 16; sc.render.resolution_x, sc.render.resolution_y = 960, 540; sc.view_settings.view_transform = 'Standard'
for name, eye, to in (('deck', (260, 60, 14), (0, 420, -60)), ('zipline', (-200, 130, -10), (160, 330, -52)), ('above', (330, -330, 60), (-60, 60, -58))):
    cam.location = eye; cam.rotation_euler = (Vector(to) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = f'{OUT}/previews/{name}.png'; bpy.ops.render.render(write_still=True)
if OUT == HERE: [i.pack() for i in bpy.data.images if i.filepath]; bpy.ops.wm.save_as_mainfile(filepath=OUT + '/sea.blend', compress=True)
open(OUT + '/done.txt', 'w').write('ok')
