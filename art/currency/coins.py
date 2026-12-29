# Seige Points in Blender: the coin, and the four pictures of the shop (two coins, a stack, stacks, a bag of them).
#   blender -b --factory-startup --python coins.py -- <two|stack|stacks|bag|coin> <size> <samples> <out.png>
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Matrix, Euler, noise
which, size, samples, out = sys.argv[sys.argv.index("--") + 1:][:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
random.seed(4)

# ---- materials
def mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links, m.node_tree.nodes["Principled BSDF"]
def gold(name, dark=0.0):
    m, n, l, b = mat(name)
    co = n.new("ShaderNodeTexCoord"); info = n.new("ShaderNodeObjectInfo")
    add = n.new("ShaderNodeVectorMath"); add.operation = "ADD"
    l.new(co.outputs["Object"], add.inputs[0]); l.new(info.outputs["Random"], add.inputs[1])
    big = n.new("ShaderNodeTexNoise"); big.inputs["Scale"].default_value = 3.2; big.inputs["Detail"].default_value = 6
    l.new(add.outputs[0], big.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB"); ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = .3, .72
    ramp.color_ramp.elements[0].color = (.50, .235, .035, 1); ramp.color_ramp.elements[1].color = (.88, .53, .115, 1)
    l.new(big.outputs["Fac"], ramp.inputs[0])
    ao = n.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = .16; ao.samples = 8
    aor = n.new("ShaderNodeValToRGB"); aor.color_ramp.elements[0].position, aor.color_ramp.elements[1].position = .30, .86
    aor.color_ramp.elements[0].color = (.12, .045, .01, 1)
    l.new(ao.outputs["AO"], aor.inputs[0])
    mul = n.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
    l.new(ramp.outputs[0], mul.inputs[6]); l.new(aor.outputs[0], mul.inputs[7]); l.new(mul.outputs[2], b.inputs["Base Color"])
    b.inputs["Metallic"].default_value = 1
    # fine scratches, along one way
    mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (2, 60, 14); l.new(add.outputs[0], mp.inputs[0])
    sc = n.new("ShaderNodeTexNoise"); sc.inputs["Scale"].default_value = 4; sc.inputs["Detail"].default_value = 3; l.new(mp.outputs[0], sc.inputs["Vector"])
    mr = n.new("ShaderNodeMapRange"); mr.inputs[3].default_value, mr.inputs[4].default_value = .2 + dark, .44 + dark
    l.new(sc.outputs["Fac"], mr.inputs[0]); l.new(mr.outputs[0], b.inputs["Roughness"])
    bu = n.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = .10; bu.inputs["Distance"].default_value = .01
    l.new(sc.outputs["Fac"], bu.inputs["Height"]); l.new(bu.outputs[0], b.inputs["Normal"])
    return m
def plain(name, color, rough, bump=0, scale=30, weave=False, spec=.4):
    m, n, l, b = mat(name)
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec
    co = n.new("ShaderNodeTexCoord"); h = None
    t = n.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = scale; t.inputs["Detail"].default_value = 8
    l.new(co.outputs["Object"], t.inputs["Vector"]); h = t.outputs["Fac"]
    if weave:
        w1 = n.new("ShaderNodeTexWave"); w1.inputs["Scale"].default_value = 26; w1.bands_direction = "X"
        w2 = n.new("ShaderNodeTexWave"); w2.inputs["Scale"].default_value = 26; w2.bands_direction = "Z"
        for w in (w1, w2): l.new(co.outputs["Object"], w.inputs["Vector"])
        a = n.new("ShaderNodeMath"); a.operation = "MULTIPLY"; l.new(w1.outputs["Fac"], a.inputs[0]); l.new(w2.outputs["Fac"], a.inputs[1])
        c = n.new("ShaderNodeMath"); c.operation = "ADD"; l.new(a.outputs[0], c.inputs[0]); l.new(t.outputs["Fac"], c.inputs[1]); h = c.outputs[0]
    bu = n.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = bump; bu.inputs["Distance"].default_value = .02
    l.new(h, bu.inputs["Height"]); l.new(bu.outputs[0], b.inputs["Normal"])
    return m
GOLD = gold("Gold"); FACE = plain("Face", (.0045, .005, .006), .5, .2, 22, spec=.3)
CLOTH = plain("Cloth", (.006, .0065, .008), .8, .35, 9, True, .3); WEB = plain("Web", (.0045, .005, .006), .66, .5, 14, True, .35)
PATCH = plain("Patch", (.008, .0085, .01), .6, .3, 26); INSIDE = plain("Inside", (.004, .004, .005), .95)
THREAD = plain("Thread", (.42, .22, .05), .7)

# ---- the coin: 12 blocks round a black face, with two chevrons on it. 1 across its radius, HIGH thick, its middle at 0
HIGH = .34
def coin():
    bm = bmesh.new()
    def ring(r0, r1, z, a0, a1, steps, mi):
        rows = []
        for i in range(steps + 1):
            a = a0 + (a1 - a0) * i / steps
            c, s = math.cos(a), math.sin(a)
            rows.append([bm.verts.new((r * c, r * s, q)) for r, q in ((r0, -z), (r1, -z), (r1, z), (r0, z))])
        fs = []
        for i in range(steps):
            A, B = rows[i], rows[i + 1]
            for k in range(4): fs.append(bm.faces.new((A[k], B[k], B[(k + 1) % 4], A[(k + 1) % 4])))
        if a1 - a0 < math.tau - .01:
            fs.append(bm.faces.new(rows[0][::-1])); fs.append(bm.faces.new(rows[-1]))
        for f in fs: f.material_index = mi
    N, gap = 12, math.radians(2.0)
    for i in range(N):
        a = math.tau * i / N
        ring(.845, 1, HIGH / 2, a + gap / 2, a + math.tau / N - gap / 2, 10, 0)
    ring(.70, .982, HIGH / 2 - .035, 0, math.tau, 96, 0)      # what is between the blocks
    ring(.795, .85, HIGH / 2 - .012, 0, math.tau, 96, 0)      # the thin step inside them
    ring(.0001, .80, HIGH / 2 - .062, 0, math.tau, 96, 1)     # the face
    def chevron(y, side):
        w, h, t = .43, .27, .235
        pts = [(-w, y - h), (0, y), (w, y - h), (w, y - h - t), (0, y - t), (-w, y - h - t)]
        lo = [bm.verts.new((x, q, side * .05)) for x, q in pts]; hi = [bm.verts.new((x, q, side * (HIGH / 2 - .018))) for x, q in pts]
        for q in ((0, 1, 4, 5), (1, 2, 3, 4)): bm.faces.new([hi[k] for k in (q if side > 0 else q[::-1])]).material_index = 0
        for k in range(6):
            bm.faces.new([lo[k], lo[(k + 1) % 6], hi[(k + 1) % 6], hi[k]]).material_index = 0
    for side in (1, -1): chevron(.44, side); chevron(.075, side)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Coin"); bm.to_mesh(me); bm.free()
    me.materials.append(GOLD); me.materials.append(FACE)
    return me
COIN = coin()
def put(at, rot=(0, 0, 0), scale=1, spin=0):
    o = bpy.data.objects.new("Coin", COIN); S.collection.objects.link(o)
    o.matrix_world = Matrix.Translation(at) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Rotation(spin, 4, "Z") @ Matrix.Scale(scale, 4)
    b = o.modifiers.new("b", "BEVEL"); b.width = .024; b.segments = 2; b.limit_method = "ANGLE"; b.angle_limit = math.radians(38)
    for p in COIN.polygons: p.use_smooth = False
    return o
def pile(x, y, many, scale=1):
    for i in range(many):
        put((x + random.uniform(-.035, .035) * scale, y + random.uniform(-.035, .035) * scale, (HIGH / 2 + i * (HIGH + .008)) * scale), scale=scale, spin=random.uniform(-.22, .22))
# standing: its face to the camera, leaning back, rolled and turned a little; its lowest point on the floor
def stand(x, y, lean, roll, turn, scale=1):
    o = put((0, 0, 0), (0, 0, 0), scale)
    m = Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(math.radians(90) - lean, 4, "X") @ Matrix.Rotation(roll, 4, "Z") @ Matrix.Scale(scale, 4)
    low = min((m @ Vector(c)).z for c in (v.co for v in COIN.vertices))
    o.matrix_world = Matrix.Translation((x, y, -low)) @ m

# ---- the bag. Its cloth is a function: angle round it, and how far up (0 to 1)
def lerp(points, t):
    for (a, x), (b, y) in zip(points, points[1:]):
        if t <= b:
            f = (t - a) / (b - a); f = f * f * (3 - 2 * f); return x + (y - x) * f
    return points[-1][1]
def cloth(a, t, out=0):
    def at(a, t):
        W = lerp([(0, 2.14), (.1, 2.28), (.4, 2.34), (.72, 2.26), (.9, 2.02), (1, 1.74)], t)
        D = lerp([(0, 1.08), (.1, 1.2), (.4, 1.26), (.72, 1.16), (.9, 1.0), (1, .86)], t)
        p = 2 / lerp([(0, 6), (.5, 5), (.85, 3.6), (1, 2.3)], t)
        c, s = math.cos(a), math.sin(a)
        x, y = W * math.copysign(abs(c) ** p, c), D * math.copysign(abs(s) ** p, s)
        z = 2.12 * t + (.22 * s - .10 * (1 - abs(c)) * (s < 0) + .10 * abs(c) ** 3) * t ** 3
        q = Vector((x * 1.5, y * 1.5, z * 1.7))
        k = noise.noise(q) * .085 + noise.noise(q * 2.3 + Vector((7, 1, 3))) * .042
        k += -.05 * math.exp(-((t - .33 - .05 * math.sin(3 * a)) / .035) ** 2) * max(0, -s) # a fold along the front
        k *= min(1, t * 6) * min(1, (1.02 - t) * 6)
        return Vector((x, y, z)), k
    p, k = at(a, t); e = .004
    u = at(a + e, t)[0] - at(a - e, t)[0]; v = at(a, min(t + e, 1))[0] - at(a, max(t - e, 0))[0]
    n = u.cross(v); n = n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))
    return p + n * (k + out), n
def grid(name, rows, material, thick=0, close=False, smooth=True):
    bm = bmesh.new(); vs = [[bm.verts.new(p) for p in r] for r in rows]
    for i in range(len(vs) - 1):
        r = len(vs[i])
        for j in range(r if close else r - 1): bm.faces.new((vs[i][j], vs[i][(j + 1) % r], vs[i + 1][(j + 1) % r], vs[i + 1][j]))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(material)
    o = bpy.data.objects.new(name, me); S.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = smooth
    if thick:
        s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = thick; s.offset = 0
        b = o.modifiers.new("b", "BEVEL"); b.width = min(thick * .3, .012); b.segments = 2; b.limit_method = "ANGLE"
    return o
def angle(x, t, front=True): # the angle at which the cloth is at that x
    lo, hi = -math.pi + .001, -.001
    for _ in range(40):
        m = (lo + hi) / 2
        if cloth(m, t)[0].x < x: lo = m
        else: hi = m
    return (lo + hi) / 2
def strap(x, t0, t1, wide, out=.045, material=None):
    rows = [[cloth(angle(x + wide * (j / 4 - .5), t0 + (t1 - t0) * i / 40), t0 + (t1 - t0) * i / 40, out)[0] for j in range(5)] for i in range(41)]
    return grid("Strap", rows, material or WEB, .04)
def band(t, high, a0, a1, out=.03):
    rows = [[cloth(a0 + (a1 - a0) * j / 60, t + high * (i / 3 - .5), out)[0] for j in range(61)] for i in range(4)]
    return grid("Band", rows, WEB, .04)
def tube(points, r, material, cyclic=False, flat=None):
    cu = bpy.data.curves.new("Tube", "CURVE"); cu.dimensions = "3D"; sp = cu.splines.new("POLY"); sp.points.add(len(points) - 1)
    for p, q in zip(sp.points, points): p.co = (*q, 1)
    sp.use_cyclic_u = cyclic; cu.bevel_depth = r; cu.bevel_resolution = 4; cu.materials.append(material)
    o = bpy.data.objects.new("Tube", cu); S.collection.objects.link(o); return o
def buckle(x, t, wide, high):
    pts = []
    for dx, dt in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        pts.append((x + dx * wide / 2, t + dt * high / 2))
    line = []
    for (x0, a), (x1, b) in zip(pts, pts[1:] + pts[:1]):
        for k in range(7): line.append(cloth(angle(x0 + (x1 - x0) * k / 7, a + (b - a) * k / 7), a + (b - a) * k / 7, .10)[0])
    tube(line, .034, GOLD, True)
def tape(path, wide, side):
    rows = []
    for i, p in enumerate(path):
        rows.append([p + side(i / (len(path) - 1)) * (wide * (j / 3 - .5)) for j in range(4)])
    return grid("Tape", rows, WEB, .055)
def bag():
    AN = 220
    grid("Bag", [[cloth(math.tau * j / AN, t)[0] for j in range(AN)] for t in [i / 90 for i in range(91)]], CLOTH, .05, True)
    grid("Floor", [[Vector((x, y, 1.05)) for x in (-1.9, 1.9)] for y in (-1, 1)], INSIDE)
    # the zip: cloth tape along the mouth, and teeth on it
    for lift, r in ((.0, .05),): tube([cloth(math.tau * j / 200, 1, 0)[0] + Vector((0, 0, lift)) for j in range(200)], r, WEB, True)
    bm = bmesh.new(); n = 210
    for j in range(n):
        a = math.tau * j / n; p, nn = cloth(a, 1, .0); q = cloth(a + .01, 1)[0]; along = (q - p).normalized(); up = Vector((0, 0, 1)); sideways = along.cross(up).normalized()
        m = Matrix((along, sideways, along.cross(sideways) * -1)).transposed().to_4x4(); m.translation = p + Vector((0, 0, .055))
        bmesh.ops.create_cube(bm, size=1, matrix=m @ Matrix.Diagonal((.021, .085, .045, 1)))
    me = bpy.data.meshes.new("Teeth"); bm.to_mesh(me); bm.free(); me.materials.append(GOLD); S.collection.objects.link(bpy.data.objects.new("Teeth", me))
    # its puller, hanging at the right
    p = cloth(-.55, .985, .11)[0]
    tube([p + Vector((x, -.02, z)) for x, z in ((-.05, .05), (.05, .05), (.06, -.10), (-.06, -.10))], .028, GOLD, True)
    tube([p + Vector((x, -.05, z)) for x, z in ((-.055, -.10), (.055, -.10), (.075, -.43), (-.075, -.43))], .03, GOLD, True)
    # straps down the front with buckles, webbing round the ends
    for x in (-1.12, 1.05):
        strap(x, .03, .93, .34); buckle(x, .74, .46, .10); buckle(x, .16, .46, .12)
    for t in (.24, .44, .62):
        band(t, .085, -.80, .9); band(t, .085, math.pi - .9, math.pi + .72)
        for k in range(5):
            for a in (-.62 + k * .28, math.pi + .56 - k * .28):
                rows = [[cloth(a + (j - .5) * .02, t + .085 * (i / 2 - .5), .056)[0] for j in range(2)] for i in range(3)]
                grid("Stitch", rows, WEB, .012)
    # the patch
    def on(x, t, out): return cloth(angle(x, t), t, out)[0]
    cx, w, t0, t1 = -.04, .62, .26, .74
    grid("Patch", [[on(cx + w * (j / 10 - .5) * 2, t0 + (t1 - t0) * i / 10, .035) for j in range(11)] for i in range(11)], PATCH, .035)
    edge = [(x, t0 + .025) for x in [cx - w + .06 + (2 * w - .12) * k / 24 for k in range(25)]] + [(cx + w - .06, t0 + .025 + (t1 - t0 - .05) * k / 20) for k in range(21)]
    edge += [(cx - (x - cx), t1 - .025) for x, _ in edge[:25]] + [(cx - w + .06, t1 - .025 - (t1 - t0 - .05) * k / 20) for k in range(21)]
    for (x0, a), (x1, b) in zip(edge[::1], edge[1:]):
        tube([on(x0, a, .058), on(x0 + (x1 - x0) * .55, a + (b - a) * .55, .058)], .007, THREAD)
    for top in (.685, .52):
        h, th = .085, .085
        rows = []
        for i in range(2):
            row = []
            for x in [k / 12 * 2 - 1 for k in range(13)]:
                row.append(on(cx + x * .37, top - h * 1.35 * abs(x) - th * i * 1.12, .075))
            rows.append(row)
        grid("Mark", rows, GOLD, .045)
    # the handles, front and back, and the wrap that holds them together
    for y, s in ((-1, 1), (1, -1)):
        a0 = angle(-1.12 if y < 0 else -.95, .9) if y < 0 else None
        path = []
        for i in range(61):
            f = i / 60; x = -1.08 + 2.12 * f
            base = 1.86 if y < 0 else 2.12
            lift = math.sin(math.pi * f) ** .52
            path.append(Vector((x * (1 - .16 * lift), y * (.98 - .74 * lift), base + 1.12 * lift)))
        tape(path, .27, lambda f, y=y: Vector((math.cos(math.pi * f) * .92, y * -.12, math.sin(math.pi * f) * .0)).normalized() if abs(math.cos(math.pi * f)) > .72 else Vector((math.cos(math.pi * f) * .6, -.8, 0)).normalized())
    o = tube([Vector((-.02 + .42 * (k / 10 - .5) * 2, 0, 3.05 - .05 * (2 * k / 10 - 1) ** 2)) for k in range(11)], .21, WEB)
    o.data.use_fill_caps = True; o.scale = (1, 1.25, .55); o.location.z = 3.0 * .45
    # what is in it
    r = random.Random(9)
    for k in range(46):
        a, d = r.uniform(0, math.tau), math.sqrt(r.random()); x, y = math.cos(a) * d * 1.36, math.sin(a) * d * .5
        put((x, y, 1.80 + .26 * (1 - d * d) + r.uniform(-.08, .05)), (r.uniform(-.1, .5), r.uniform(-.25, .25), 0), .40, r.uniform(-.5, .5))
    for x, y, z, tilt, turn, spin in ((.02, -.30, 2.22, .95, -.10, .12), (-.62, -.20, 2.04, .80, .35, -.3), (.68, -.26, 2.03, .78, -.3, .3), (-1.18, -.10, 2.05, .62, .3, .2), (.42, .16, 2.18, .5, -.2, -.2), (-.30, .18, 2.2, .62, .1, .1), (1.24, -.04, 2.05, .6, -.35, 0)):
        put((x, y, z), (tilt, 0, turn), .43, spin)

# ---- the five pictures: { what is there, where the camera looks, from how high, how wide it sees }
if which == "two":
    put((-.62, .25, HIGH / 2), spin=-.1); stand(.62, -.42, .20, -.42, .30)
    look, up, wide, turn = (.02, 0, .72), 21, 3.35, 0
elif which == "stack":
    pile(-.45, .3, 5); stand(.72, -.72, .24, -.34, .30)
    look, up, wide, turn = (.05, 0, .86), 22, 3.5, 0
elif which == "stacks":
    pile(-.12, 1.0, 10); pile(-1.42, .1, 7); pile(1.34, .2, 6); stand(-.52, -1.62, .20, .30, .02); stand(.86, -1.22, .24, -.36, .30)
    look, up, wide, turn = (0, 0, 1.30), 20, 5.4, 0
elif which == "bag":
    bag(); pile(-1.72, -2.0, 4, .44); pile(-1.0, -1.84, 6, .44); pile(-.18, -1.9, 4, .40); stand(-.72, -2.55, .22, -.3, .1, .47); put((.42, -2.05, .075), spin=.3, scale=.42)
    look, up, wide, turn = (0, -.4, 1.42), 21, 5.0, 0
else:
    put((0, 0, 0), (math.radians(90), 0, 0)); look, up, wide, turn = (0, 0, 0), 0, 2.2, 14
cam = bpy.data.cameras.new("Cam"); co = bpy.data.objects.new("Cam", cam); S.collection.objects.link(co); S.camera = co
cam.lens = 85; far = wide * cam.lens / cam.sensor_width
d = Vector((math.sin(math.radians(turn)) * math.cos(math.radians(up)), -math.cos(math.radians(turn)) * math.cos(math.radians(up)), math.sin(math.radians(up))))
co.location = Vector(look) + d * far; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()

# ---- light: big soft boxes, which the gold mirrors
k = wide / 3.4
def box(at, w, h, power, color=(1, 1, 1)):
    L = bpy.data.lights.new("L", "AREA"); L.shape = "RECTANGLE"; L.size, L.size_y, L.energy, L.color = w * k, h * k, power * k * k, color
    o = bpy.data.objects.new("L", L); S.collection.objects.link(o); o.location = Vector(at) * k + Vector(look)
    o.rotation_euler = (Vector(look) - o.location).to_track_quat("-Z", "Y").to_euler()
box((-4.5, -4, 4.2), 3, 3, 560, (1, .97, .92)); box((4.8, -2.6, 2.2), 1.2, 4, 300, (1, .93, .82)); box((0, 1.5, 6), 5, 2, 320); box((-3.5, 4.5, 2.5), 1.5, 4, 340, (.86, .92, 1)); box((3.8, 4.5, 2.6), 1.5, 4, 340, (.9, .94, 1)); box((0, -7, .6), 6, 1, 90)
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.30, .29, .28, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55

S.render.engine = "CYCLES"; S.cycles.device = "CPU"; S.cycles.samples = int(samples); S.cycles.use_denoising = True
S.cycles.max_bounces = 6; S.render.film_transparent = True; S.render.resolution_x = S.render.resolution_y = int(size)
S.render.threads_mode = "FIXED"; S.render.threads = int(os.environ.get("THREADS", 2))
S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.view_settings.exposure = .35
S.render.image_settings.color_mode = "RGBA"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
