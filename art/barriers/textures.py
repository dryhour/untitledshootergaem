# The team barriers' textures, rendered in Blender: honeycomb lines with a soft halo, and the glow along a barrier's
# border, bright at the foot and gone at the top.
#   blender -b --factory-startup --python art/barriers/textures.py      then      python art/barriers/textures.py
# Blender renders the greyscale pictures (tex/raw_*.png), Python packs them. ids.json: what was uploaded.
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); TEX = os.path.join(HERE, "tex")
TILE = (11.4, 11.4 / 3 ** .5)                              # studs one picture of the honeycomb covers (StudsPerTile)
LINE, SOFT, HALO, REACH = .13, .09, .42, .55               # half a line's width, its soft edge, the halo's strength and reach
EDGES = {"042": .42, "065": .65, "090": .9, "130": 1.3}    # border pictures, by width / height of the barrier
HIGH = 24                                                  # studs of barrier an edge picture stands for
RIM, WIDE = .16, 1.5                                       # the bright rim and the reach of the glow inside it
FADE = (.25, .92)                                          # how far up the border starts to fade, and is gone

def render():
    import bpy
    scene = bpy.context.scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Raw"; scene.view_settings.look = "None"
    scene.render.image_settings.file_format = "PNG"; scene.render.image_settings.color_mode = "BW"; scene.render.image_settings.color_depth = "16"
    scene.render.resolution_percentage = 100
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
    cam.data.type = "ORTHO"; cam.location = (0, 0, 5)

    def shot(name, size, px, build):
        """a plane `size` studs big, lit only by what `build` makes of the place (x, y from its middle), as a px picture"""
        w, h = size
        bpy.ops.mesh.primitive_plane_add(size=1); plane = bpy.context.object; plane.scale = (w * 1.1, h * 1.1, 1)
        mat = bpy.data.materials.new(name); mat.use_nodes = True; t = mat.node_tree; t.nodes.clear(); plane.data.materials.append(mat)
        class V:                                           # a number in the shader, to do sums with
            def __init__(s, sock): s.s = sock
            def op(s, kind, *rest):
                n = t.nodes.new("ShaderNodeMath"); n.operation = kind
                for i, v in enumerate((s,) + rest):
                    if isinstance(v, V): t.links.new(v.s, n.inputs[i])
                    else: n.inputs[i].default_value = v
                return V(n.outputs[0])
            def __add__(s, o): return s.op("ADD", o)
            def __sub__(s, o): return s.op("SUBTRACT", o)
            def __mul__(s, o): return s.op("MULTIPLY", o)
            def __truediv__(s, o): return s.op("DIVIDE", o)
            def flip(s): return (s * -1) + 1
            def abs(s): return s.op("ABSOLUTE")
            def exp(s): return s.op("EXPONENT")
            def clip(s): return s.op("MAXIMUM", 0.).op("MINIMUM", 1.)
            def wrap(s, period): return (s + period / 2).op("FLOORED_MODULO", period) - period / 2
            def step(s, a, b): q = ((s - a) / (b - a)).clip(); return q * q * ((q * -2) + 3)
        geo = t.nodes.new("ShaderNodeNewGeometry"); sep = t.nodes.new("ShaderNodeSeparateXYZ"); t.links.new(geo.outputs["Position"], sep.inputs[0])
        out = build(V(sep.outputs[0]), V(sep.outputs[1]))
        em = t.nodes.new("ShaderNodeEmission"); end = t.nodes.new("ShaderNodeOutputMaterial")
        t.links.new(out.s, em.inputs["Color"]); t.links.new(em.outputs[0], end.inputs["Surface"])
        r = scene.render; r.resolution_x, r.resolution_y = px
        sx, sy = w / px[0], h / px[1]; r.pixel_aspect_x, r.pixel_aspect_y = (1, sy / sx) if sy >= sx else (sx / sy, 1)
        cam.data.sensor_fit = "HORIZONTAL"; cam.data.ortho_scale = w
        r.filepath = os.path.join(TEX, f"raw_{name}.png"); bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(plane)

    a = TILE[1] / 2                                        # from a hexagon's middle to its side
    def away(x, y):                                        # studs to the nearest line
        def cell(x, y): x, y = x.wrap(TILE[0]).abs(), y.wrap(TILE[1]).abs(); return y.op("MAXIMUM", x * (3 ** .5 / 2) + y * .5)
        return (cell(x, y).op("MINIMUM", cell(x + TILE[0] / 2, y + a)) * -1) + a
    core = lambda x, y: away(x, y).step(LINE, LINE + SOFT).flip()
    halo = lambda x, y: ((away(x, y) - LINE).op("MAXIMUM", 0.) * (-1 / REACH)).exp()
    shot("hex_line", TILE, (1024, 512), core)
    shot("hex_halo", TILE, (1024, 512), halo)
    for name, ratio in EDGES.items():
        w = HIGH * ratio
        def border(x, y):
            def glow(d): d = d.op("MAXIMUM", 0.); return (d * (-1 / WIDE)).exp() * .6 + d.step(RIM, RIM + .25).flip() * .4
            dark = glow((x.abs() * -1) + w / 2).flip() * glow(y + HIGH / 2).flip()
            return dark.flip() * (y / HIGH + .5).step(*FADE).flip()
        shot("edge_" + name, (w, HIGH), (512, 512), border)

def pack():
    import numpy as np
    from PIL import Image
    load = lambda n: np.asarray(Image.open(os.path.join(TEX, f"raw_{n}.png"))).astype(float) / 65535
    def white(alpha, name):
        px = np.full(alpha.shape + (4,), 255, np.uint8); px[..., 3] = (alpha.clip(0, 1) * 255).round(); Image.fromarray(px).save(os.path.join(TEX, name + ".png"))
    line, halo = load("hex_line"), load("hex_halo")
    white(np.maximum(line, halo * HALO), "Hexagons")
    Image.fromarray(((.35 + .65 * line) * 255).round().astype(np.uint8)).convert("RGB").save(os.path.join(TEX, "Hexagons_Glow.png"))
    for name in EDGES: white(load("edge_" + name), "Edge_" + name)

if "bpy" in sys.modules or "--python" in sys.argv: render()
else: pack()
