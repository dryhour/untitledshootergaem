# The ghost's sheet: a square of cloth let fall over a head and shoulders with the wind on its face, saved as grids of points.
# blender -b --factory-startup -t 3 --python drape.py -- <n> <frames>
import bpy, sys, math, numpy as np, os
a = sys.argv[sys.argv.index("--") + 1:]
WIND, END = float(a[0]), int(a[1])
HERE = os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.frame_start, sc.frame_end = 1, END
sc.gravity = (0, 0, -9.8)
# what it falls over: -Y is forward, 1 unit a stud, the floor at 0
def ball(at, r):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, location=at)
    o = bpy.context.object; o.scale = r
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    m = o.modifiers.new("c", "COLLISION")
    o.collision.thickness_outer = 0.03; o.collision.cloth_friction = 12
    return o
ball((0, 0, 5.35), (0.56, 0.62, 0.68))
ball((0, 0.12, 4.15), (0.98, 0.5, 0.42))
ball((0, 0.1, 3.4), (0.7, 0.45, 0.9))
for s in (-1, 1):  # arms held a little out and forward, under the cloth
    ball((s * 1.12, -0.12, 3.55), (0.3, 0.34, 0.6))
    ball((s * 1.5, -0.42, 3.0), (0.26, 0.42, 0.32))
SEG, RING = 128, 60
verts, faces = [], []
def reach(t):  # how long the sheet is that way: t = 0 at the front, longest behind
    back = (1 - math.cos(t)) / 2
    return 5.7 + 2.9 * back ** 1.6 + 0.35 * math.sin(3 * t + 1) + 0.22 * math.sin(7 * t)
for j in range(RING + 1):
    for i in range(SEG):
        t = i / SEG * 2 * math.pi
        r = reach(t) * (0.012 + 0.988 * j / RING)
        verts.append((math.sin(t) * r, -math.cos(t) * r + 0.03, 6.1 + 0.03 * math.sin(i * 1.7) * math.cos(j * 1.3)))
for j in range(RING):
    for i in range(SEG):
        k = (i + 1) % SEG
        faces.append((j * SEG + i, (j + 1) * SEG + i, (j + 1) * SEG + k, j * SEG + k))
me = bpy.data.meshes.new("Sheet"); me.from_pydata(verts, [], faces)
ob = bpy.data.objects.new("Sheet", me); sc.collection.objects.link(ob)
g = ob.vertex_groups.new(name="pin")
for k, v in enumerate(verts):
    if math.hypot(v[0], v[1]) < 0.22: g.add([k], 1.0, "REPLACE")
# a slow gust from in front, and unevenness in it
bpy.ops.object.effector_add(type="WIND", location=(0, -9, 3.6), rotation=(math.radians(-84), 0, 0))
w = bpy.context.object; w.field.strength = WIND; w.field.flow = 0.4; w.field.noise = 1.2
bpy.ops.object.effector_add(type="TURBULENCE", location=(0, 2, 2))
t = bpy.context.object; t.field.strength = 90; t.field.size = 1.6; t.field.noise = 1
c = ob.modifiers.new("Cloth", "CLOTH")
s = c.settings
s.quality = 7; s.mass = 0.25; s.air_damping = 1.2
s.tension_stiffness = s.compression_stiffness = 14; s.shear_stiffness = 6; s.bending_stiffness = 0.6
s.vertex_group_mass = "pin"; s.pin_stiffness = 1
c.collision_settings.collision_quality = 3; c.collision_settings.distance_min = 0.03
c.collision_settings.use_self_collision = True; c.collision_settings.self_distance_min = 0.03; c.collision_settings.self_friction = 5
c.point_cache.frame_end = END
keep = [int(END * f) for f in (0.6, 0.8, 1.0)]
for f in range(1, END + 1):
    sc.frame_set(f)
    if f in keep:
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        p = np.array([v.co[:] for v in ev.data.vertices]).reshape(RING + 1, SEG, 3)
        np.save(f"{HERE}/out/drape_{int(WIND)}_{keep.index(f)}.npy", p)
        print("frame", f, p.min((0, 1)), p.max((0, 1)))
