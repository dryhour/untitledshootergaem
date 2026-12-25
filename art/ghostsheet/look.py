import bpy, sys, numpy as np, os, math
a = sys.argv[sys.argv.index("--") + 1:]
HERE = os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
x = 0
for k in a:
    p = np.load(f"{HERE}/out/drape_{k}.npy"); r, n = p.shape[:2]
    f = [(j*n+i, (j+1)*n+i, (j+1)*n+(i+1)%n, j*n+(i+1)%n) for j in range(r-1) for i in range(n)]
    for turn, dx in ((35, 0), (90, 9), (180, 18)):
        m = bpy.data.meshes.new("m"); m.from_pydata((p.reshape(-1, 3)).tolist(), [], f); m.shade_smooth()
        o = bpy.data.objects.new("o", m); sc.collection.objects.link(o)
        o.rotation_euler.z = math.radians(turn); o.location = (dx, 0, -x)
    x += 7.5
cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 29
co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); co.location = (9, -60, 3 - (x-7.5)/2); co.rotation_euler = (math.radians(90), 0, 0); sc.camera = co; cam.clip_end = 200
sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.show_cavity = True
sc.render.resolution_x, sc.render.resolution_y = 1500, int(1500 * (x) / 29)
sc.render.filepath = f"{HERE}/out/look.png"; bpy.ops.render.render(write_still=True)
