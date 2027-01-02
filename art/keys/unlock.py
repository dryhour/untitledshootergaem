# What a locked gun has on it in the locker, and the weapon key that opens it: a length of chain, a padlock and the key.
# `body` and `shackle` are the padlock in two, in the same place in their pictures, so that it can be opened: the shackle goes behind.
# `upright` is the key from straight ahead, standing on its tip, to put in the lock and turn.
#   blender -b --factory-startup --python unlock.py -- <chain|lock|body|shackle|key|upright> <width> <samples> <out.png>
import bpy, math, sys, os
from mathutils import Vector, Matrix
which, size, samples, out = sys.argv[sys.argv.index("--") + 1:][:4]
here = os.path.dirname(os.path.abspath(__file__))
# the gold and the flat black are the coin's
code = open(os.path.join(here, "../currency/coins.py")).read()
exec(compile(code[:code.index("GOLD = gold(")], "coins.py", "exec"))
BRASS = gold("Brass"); DARK = plain("Dark", (.012, .012, .014), .42, .15, 24, spec=.5)
STEEL = gold("Steel", .06)
for n in STEEL.node_tree.nodes: # the same metal, without its colour
    if n.type == "VALTORGB" and n.color_ramp.elements[1].color[0] > .8 and n.color_ramp.elements[1].color[2] < .5:
        n.color_ramp.elements[0].color, n.color_ramp.elements[1].color = (.30, .31, .33, 1), (.62, .64, .67, 1)

def link_up(o, *materials):
    S.collection.objects.link(o)
    for m in materials: o.data.materials.append(m)
    return o
def tube(points, r, material, cyclic=False, caps=True):
    cu = bpy.data.curves.new("Tube", "CURVE"); cu.dimensions = "3D"; sp = cu.splines.new("POLY"); sp.points.add(len(points) - 1)
    for p, q in zip(sp.points, points): p.co = (*q, 1)
    sp.use_cyclic_u = cyclic; cu.bevel_depth = r; cu.bevel_resolution = 8; cu.use_fill_caps = caps
    for s in cu.splines: s.use_smooth = True
    return link_up(bpy.data.objects.new("Tube", cu), material)
# a flat shape, `thick` deep and with its edges cut off by `cut`: points in x and z, facing -y
def slab(points, thick, cut, material, y=0, holes=()):
    cu = bpy.data.curves.new("Slab", "CURVE"); cu.dimensions = "2D"; cu.fill_mode = "BOTH"
    for loop in (points, *holes):
        sp = cu.splines.new("POLY"); sp.points.add(len(loop) - 1); sp.use_cyclic_u = True
        for p, (x, z) in zip(sp.points, loop): p.co = (x, z, 0, 1)
    cu.extrude = thick / 2 - cut; cu.bevel_depth = cut; cu.bevel_resolution = 2; cu.offset = -cut
    o = link_up(bpy.data.objects.new("Slab", cu), material)
    o.matrix_world = Matrix.Translation((0, y, 0)) @ Matrix.Rotation(math.radians(90), 4, "X")
    return o
def round_box(w, h, r, x=0, z=0, n=8):
    return [(x + sx * (w / 2 - r) + r * math.cos(a), z + sz * (h / 2 - r) + r * math.sin(a))
            for sx, sz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for a in [math.radians(a0 + 90 * k / n) for k in range(n + 1)]]
def circle(r, x=0, z=0, n=48): return [(x + r * math.cos(math.tau * k / n), z + r * math.sin(math.tau * k / n)) for k in range(n)]
def diamond(r, x=0, z=0): return [(x + r, z), (x, z + r), (x - r, z), (x, z - r)]

if which == "chain":
    WIRE, LONG, HIGH, LINKS = .115, 1.0, .70, 18
    step = LONG - 4 * WIRE + .03
    def link():
        r, run = HIGH / 2 - WIRE, LONG / 2 - HIGH / 2
        return [Vector((run + r * math.cos(a), 0, r * math.sin(a))) for a in [math.radians(-90 + 180 * k / 20) for k in range(21)]] \
             + [Vector((-run - r * math.cos(a), 0, -r * math.sin(a))) for a in [math.radians(-90 + 180 * k / 20) for k in range(21)]]
    for i in range(LINKS):
        o = tube(link(), WIRE, BRASS, True)
        o.matrix_world = Matrix.Translation(((i - (LINKS - 1) / 2) * step, 0, 0)) @ Matrix.Rotation(math.radians(28 if i % 2 else -58), 4, "X")
    long = (LINKS - 1) * step + LONG + .06
    tall, look, ortho, deg, up = .78 / long, (0, 0, 0), long, 0, 0
    wide = 3.4 # (for the lights)
elif which in ("lock", "body", "shackle"):
    B, H, D = 2.0, 1.62, .86
    slab(round_box(B, H, .26), D, .085, BRASS)
    for z in (.55, -.55): slab(round_box(B + .05, .13, .05, 0, z), D + .05, .02, DARK)
    slab(diamond(.56), .16, .05, BRASS, -D / 2 - .03); slab(diamond(.40), .08, .02, DARK, -D / 2 - .10)
    slab(circle(.12, 0, .08), .08, .01, BRASS, -D / 2 - .13); slab([(-.06, .05), (.06, .05), (.10, -.22), (-.10, -.22)], .08, .01, BRASS, -D / 2 - .131)
    R, leg = .60, .40
    left, right = (1.25, .32) if which == "shackle" else (.1, .1) # how far its legs go down: the left one stays in the lock
    arch = [Vector((-R, 0, H / 2 - left))] + [Vector((-R, 0, H / 2 + leg * k / 4)) for k in range(5)]
    arch += [Vector((-R * math.cos(a), 0, H / 2 + leg + R * math.sin(a))) for a in [math.pi * k / 28 for k in range(1, 28)]]
    arch += [Vector((R, 0, H / 2 + leg * (1 - k / 4))) for k in range(5)] + [Vector((R, 0, H / 2 - right))]
    tube(arch, .185, STEEL)
    for x in (-R, R): slab(circle(.27), .10, .03, DARK).matrix_world = Matrix.Translation((x, 0, H / 2 + .03))
    for o in list(S.collection.objects): # one part of it only
        if which != "lock" and (o.name.startswith("Tube")) != (which == "shackle"): bpy.data.objects.remove(o)
    tall, look, ortho, deg, up, wide = 1.25, (0, 0, .46), None, 16, 7, 2.56
else:
    slab(diamond(1.0, 0, .92), .36, .08, BRASS, holes=(diamond(.50, 0, .92),))
    slab(round_box(.92, .30, .06, 0, -.02), .50, .06, BRASS)
    slab(round_box(.40, 1.9, .07, 0, -1.02), .34, .05, BRASS)
    for z, w in ((-1.76, .62), (-1.24, .48)): slab(round_box(w, .32, .06, .14 + w / 2, z), .26, .045, BRASS)
    tall, look, ortho, deg, up, wide = 2, (0, 0, -.02), None, 0, 0, 2.1
    if which == "key":
        for o in S.collection.objects: o.matrix_world = Matrix.Rotation(math.radians(-24), 4, "Y") @ o.matrix_world
        tall, look, ortho, deg, up, wide = 1, (.08, 0, -.02), None, 10, 8, 3.92

cam = bpy.data.cameras.new("Cam"); co = bpy.data.objects.new("Cam", cam); S.collection.objects.link(co); S.camera = co
d = Vector((math.sin(math.radians(deg)) * math.cos(math.radians(up)), -math.cos(math.radians(deg)) * math.cos(math.radians(up)), math.sin(math.radians(up))))
cam.sensor_fit = "HORIZONTAL"
if ortho: cam.type, cam.ortho_scale = "ORTHO", ortho; far = 12
else: cam.lens = 85; far = wide * cam.lens / cam.sensor_width
co.location = Vector(look) + d * far; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()

# light: soft boxes that the metal mirrors. Along the chain they are as long as it is, so that every link has the same
k = wide / 3.4
def box(at, w, h, power, color=(1, 1, 1)):
    L = bpy.data.lights.new("L", "AREA"); L.shape = "RECTANGLE"; L.size, L.size_y, L.energy, L.color = w * k, h * k, power * k * k, color
    o = bpy.data.objects.new("L", L); S.collection.objects.link(o); o.location = Vector(at) * k + Vector(look)
    o.rotation_euler = (Vector(look) - o.location).to_track_quat("-Z", "Y").to_euler()
if ortho:
    box((0, -4, 5), 26, 2.2, 3600, (1, .97, .92)); box((0, -7, -.6), 26, 1, 900); box((0, 2, -5), 26, 2, 1300, (1, .9, .78)); box((0, 5, 3), 26, 2, 1800, (.9, .94, 1))
else:
    box((-4.5, -4, 4.2), 3, 3, 560, (1, .97, .92)); box((4.8, -2.6, 2.2), 1.2, 4, 300, (1, .93, .82)); box((0, 1.5, 6), 5, 2, 320); box((-3.5, 4.5, 2.5), 1.5, 4, 340, (.86, .92, 1)); box((3.8, 4.5, 2.6), 1.5, 4, 340, (.9, .94, 1)); box((0, -7, .6), 6, 1, 90)
w = bpy.data.worlds.new("W"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.30, .29, .28, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55

S.render.engine = "CYCLES"; S.cycles.device = "CPU"; S.cycles.samples = int(samples); S.cycles.use_denoising = True
S.cycles.max_bounces = 6; S.render.film_transparent = True; S.render.resolution_x, S.render.resolution_y = int(size), max(round(int(size) * tall), 8)
S.render.threads_mode = "FIXED"; S.render.threads = int(os.environ.get("THREADS", 2))
S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.view_settings.exposure = .35 if ortho else .75
S.render.image_settings.color_mode = "RGBA"; S.render.filepath = out
bpy.ops.render.render(write_still=True)
