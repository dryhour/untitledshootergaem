# The splash of a foot coming down in the thin water on a wet floor (EffectsController.splash): run in Blender.
#   blender -b -P art/vfx/splash.py -- <folder for the frames> [seed ...] [drop]        (it was: 1 2 drop)
# For each seed, 16 frames of 512 px (Crown_<seed>_00.png...), seen from a little above; and Drop.png, one drop, going up.
# splash_sheet.py puts them together. The water: a sheet thrown out all round the sole, that draws together into fingers
# as it goes, which break up into drops.
import bpy, sys, os, math
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0]); SEEDS = [int(a) for a in args[1:] if a != "drop"]
os.makedirs(OUT, exist_ok=True)
FRAMES, LAST = 16, 0.34 # seconds, all of it
WIDE = 3.2 # studs across the picture
G = 35.0 # studs/second^2, as it really is

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 20
scene.cycles.use_denoising = False
scene.cycles.transparent_max_bounces = 24
scene.cycles.max_bounces = 6
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 512 # (made half as big by splash_sheet.py)
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"

# an overcast sky: bright overhead, dark toward the ground, for the water to show
world = bpy.data.worlds.new("Sky"); scene.world = world; world.use_nodes = True
n, l = world.node_tree.nodes, world.node_tree.links
geo, sep, ramp = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB")
l.new(geo.outputs["Generated"], sep.inputs[0]); l.new(sep.outputs["Z"], ramp.inputs[0])
e = ramp.color_ramp.elements
e[0].position, e[0].color = 0.0, (0.10, 0.12, 0.14, 1)
e[1].position, e[1].color = 0.75, (1.25, 1.3, 1.35, 1)
mid = e.new(0.25); mid.color = (0.42, 0.46, 0.5, 1)
l.new(ramp.outputs[0], n["Background"].inputs[0])
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); scene.collection.objects.link(sun)
sun.data.energy, sun.data.angle, sun.rotation_euler = 2.2, 0.5, (math.radians(35), math.radians(-30), 0)

# water: clear where it is looked straight through, bright at its edges, and a little white with air
mat = bpy.data.materials.new("Water"); mat.use_nodes = True
n, l = mat.node_tree.nodes, mat.node_tree.links; n.clear()
out, mix, clear = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeMixShader"), n.new("ShaderNodeBsdfTransparent")
wet, gloss, foam = n.new("ShaderNodeMixShader"), n.new("ShaderNodeBsdfGlossy"), n.new("ShaderNodeBsdfDiffuse")
gloss.inputs["Roughness"].default_value = 0.08; foam.inputs["Color"].default_value = (0.85, 0.9, 0.94, 1)
wet.inputs[0].default_value = 0.35; l.new(gloss.outputs[0], wet.inputs[1]); l.new(foam.outputs[0], wet.inputs[2])
face, m = n.new("ShaderNodeLayerWeight"), n.new("ShaderNodeMapRange")
face.inputs["Blend"].default_value = 0.45
l.new(face.outputs["Facing"], m.inputs[0]); m.inputs[3].default_value, m.inputs[4].default_value = 0.16, 0.95
l.new(m.outputs[0], mix.inputs[0]); l.new(clear.outputs[0], mix.inputs[1]); l.new(wet.outputs[0], mix.inputs[2])
l.new(mix.outputs[0], out.inputs[0])

cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type, cam.data.ortho_scale = "ORTHO", WIDE
UPWARD = math.radians(20)
def look(z):
    cam.location = (0, -10 * math.cos(UPWARD), z + 10 * math.sin(UPWARD)); cam.rotation_euler = (math.pi / 2 - UPWARD, 0, 0)
look(0.5) # the floor is a third of the way up the picture

def shoot(name, balls, drops, smooth=1):
    made = []
    if len(balls):
        meta = bpy.data.metaballs.new("Sheet"); meta.resolution = meta.render_resolution = 0.016; meta.threshold = 0.35
        o = bpy.data.objects.new("Sheet", meta); scene.collection.objects.link(o); made.append(o)
        for x, y, z, r in balls:
            el = meta.elements.new(); el.co, el.radius = (x, y, z), r
        meta.materials.append(mat)
    if len(drops):
        verts, faces = [], []
        import bmesh
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=smooth, radius=1); bm.verts.ensure_lookup_table()
        V = np.array([v.co[:] for v in bm.verts]); F = np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free()
        for i, (x, y, z, r, vx, vy, vz) in enumerate(drops):
            v = np.array([vx, vy, vz]); s = np.linalg.norm(v); d = v / max(s, 1e-6)
            long = 1 + min(s * 0.12, 1.6) # drawn out along the way it goes, as the eye sees it
            P = V * r; P = P + np.outer(P @ d, d) * (long - 1)
            verts.append(P + (x, y, z)); faces.append(F + i * len(V))
        mesh = bpy.data.meshes.new("Drops"); mesh.from_pydata(np.concatenate(verts).tolist(), [], np.concatenate(faces).tolist())
        mesh.materials.append(mat); mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        o = bpy.data.objects.new("Drops", mesh); scene.collection.objects.link(o); made.append(o)
    scene.render.filepath = os.path.join(OUT, name + ".png"); bpy.ops.render.render(write_still=True)
    for o in made: bpy.data.objects.remove(o, do_unlink=True)
    print(name, len(balls), len(drops), flush=True)

for seed in SEEDS:
    rng = np.random.default_rng(seed)
    J = 31 # fingers
    at = (np.arange(J) + rng.uniform(-0.35, 0.35, J)) * 2 * np.pi / J
    # no two sides of a step are alike: it goes further some ways, and hardly any others
    lean = 1 + 0.32 * np.sin(at + rng.uniform(0, 7)) + 0.22 * np.sin(2 * at + rng.uniform(0, 7)) + 0.12 * np.sin(5 * at + rng.uniform(0, 7))
    strong, steep = np.minimum(lean * rng.uniform(0.5, 1.15, J), 1.05), np.radians(rng.uniform(12, 44, J))
    near = lambda a: np.abs((a[:, None] - at + np.pi) % (2 * np.pi) - np.pi).argmin(1)
    N = 3600
    a, u = rng.uniform(0, 2 * np.pi, N), rng.uniform(0, 1, N) ** 0.9 # u: 1 at the lip, which leaves first and goes fastest
    j = near(a); off = (a - at[j] + np.pi) % (2 * np.pi) - np.pi
    speed = 8.4 * strong[j] * (0.22 + 0.78 * u) * rng.uniform(0.86, 1.1, N); up = steep[j] * (0.8 + 0.3 * u)
    leave = 0.05 * (1 - u); size = 0.066 * (1 - 0.45 * u) * rng.uniform(0.6, 1.3, N)
    bent, wave = rng.uniform(-0.16, 0.16, J), rng.uniform(0, 7, J) # the fingers aren't straight
    stray = rng.normal(0, 0.055, N); up = up * rng.uniform(0.8, 1.2, N)
    beads = 9; to = (np.floor(u * beads) + 0.5) / beads
    D = 620
    da = rng.uniform(0, 2 * np.pi, D); dv = rng.uniform(2.5, 9.5, D); de = np.radians(rng.uniform(10, 66, D))
    dl, dr = rng.uniform(0, 0.09, D), 0.0055 + 0.02 * rng.uniform(0, 1, D) ** 4 # most of it very fine
    for f in range(FRAMES):
        t = LAST * (f + 0.7) / FRAMES
        age = t - leave
        pull = np.clip(age / 0.13, 0, 1) * (0.3 + 0.7 * u) # drawn together into the fingers
        ang = at[j] + off * (1 - 0.75 * pull) + (bent[j] * np.sin(3.5 * u + wave[j]) + stray) * np.clip(age / 0.1, 0, 1)
        bead = np.clip((age - 0.08) / 0.12, 0, 1) * 0.8
        sp = speed + 8.4 * strong[j] * 0.78 * (to - u) * bead
        out_, h = sp * np.cos(up) * age * np.exp(-1.2 * age), sp * np.sin(up) * age - G / 2 * age ** 2
        r = size * np.clip(1.15 - age / 0.36, 0.12, 1)
        ok = (age > 0) & (h > -0.02)
        x, y = np.cos(ang) * (0.24 + out_), np.sin(ang) * (0.4 + out_)
        balls = np.stack([x, y, h, r], 1)[ok]
        age = t - dl; h = dv * np.sin(de) * age - G / 2 * age ** 2; o_ = dv * np.cos(de) * age
        ok = (age > 0) & (h > 0)
        drops = np.stack([np.cos(da) * (0.26 + o_), np.sin(da) * (0.42 + o_), h, dr, np.cos(da) * dv * np.cos(de), np.sin(da) * dv * np.cos(de), dv * np.sin(de) - G * age], 1)[ok]
        shoot(f"Crown_{seed}_{f:02d}", balls, drops)

cam.data.ortho_scale = 1; look(0)
scene.render.resolution_x = scene.render.resolution_y = 128
if "drop" in args: shoot("Drop", [], np.array([[0, 0, 0, 0.17, 0, 0, 9.0]]), 4)
