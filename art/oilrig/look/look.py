# blender -b rig.blend -t 3 -P look.py -- <views> <samples> <WxH> : quick pictures, with the solid parts as plain boxes
import bpy, sys, math, os, json
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'; a = sys.argv[sys.argv.index('--') + 1:]; sc = bpy.context.scene; B = lambda p: Vector((p[0], -p[2], p[1])); OUT = os.environ.get('SHOTS', HERE)
COL = dict(floor=(.16,.2,.19), raised1=(.22,.12,.09), raised2=(.2,.22,.24), raised3=(.3,.3,.3), dais=(.3,.17,.05), ramp=(.2,.2,.2), wall=(.36,.39,.41), pillar=(.05,.15,.3), cover=(.5,.5,.45), crate=(.25,.15,.08), breakable=(.7,.6,.4), siteA=(.6,.3,.1), siteB=(.1,.3,.6), grate=(.1,.1,.1), pocket=(.5,.16,.05))
ms = {}
for r in json.load(open(HERE + 'rows.json')):
    folder, name, kind, look, x, y, z, sx, sy, sz, turn = r
    if look not in COL or kind not in 'PWRC': continue
    if look not in ms: m = bpy.data.materials.new('B' + look); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*COL[look], 1); ms[look] = m
    if kind == 'P': v = [(i * .5, j * .5, k * .5) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]; f = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    elif kind == 'R': v = [(i * .5, j * .5, k * .5) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]; f = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    elif kind == 'W': v = [(i * .5, j * .5, k * .5) for i in (-1, 1) for j, k in ((-1, -1), (-1, 1), (1, 1))]; f = [(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)]
    else: v = [(i * .5, j * .5, k * .5) for j in (-1, 1) for i, k in ((-1, -1), (1, -1), (-1, 1))]; f = [(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)]
    t = math.radians(turn); rot = Matrix.Rotation(t, 3, 'Z') if kind == 'R' else Matrix.Rotation(t, 3, 'Y'); w = [B(rot @ Vector((p[0] * sx, p[1] * sy, p[2] * sz)) + Vector((x, y, z))) for p in v]
    me = bpy.data.meshes.new('b'); me.from_pydata(w, [], f); me.materials.append(ms[look]); sc.collection.objects.link(bpy.data.objects.new('b', me))
sc.render.engine = 'CYCLES'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 3; c = sc.cycles; c.samples = int(a[1]); c.use_denoising = True; c.max_bounces = 2
sc.render.resolution_x, sc.render.resolution_y = [int(v) for v in a[2].split('x')]; sc.render.image_settings.file_format = 'JPEG'; sc.render.use_persistent_data = True
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.50, .57, .64, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 1.0
l = bpy.data.lights.new('Sun', 'SUN'); l.energy = 1.6; l.angle = .3; o = bpy.data.objects.new('Sun', l); sc.collection.objects.link(o); o.rotation_euler = B((.5, .8, .5)).to_track_quat('Z', 'Y').to_euler()
for o_ in bpy.data.objects:      # the sea is modelled round 0; the game puts it here
    if o_.name.endswith('_Sea'): o_.location.z = -58
k = bpy.data.cameras.new('C'); co = bpy.data.objects.new('C', k); sc.collection.objects.link(co); sc.camera = co; k.clip_end = 5000; k.sensor_fit = 'VERTICAL'; k.angle = math.radians(70)
X = lambda x: (x - 556) * .6; Z = lambda y: (y - 322) * .6
V = dict(hero=((-225, 92, 262), (10, 8, -10)), air=((-330, 170, 420), (20, 10, 0)), air2=((380, 120, 380), (0, 20, 0)), top=((0, 420, 60), (0, 0, 0)), a=((X(215), 9, Z(300)), (X(250), 9, Z(200))), b=((X(780), 5.5, Z(290)), (X(870), 6, Z(210))), mid=((X(556), 5.5, Z(480)), (X(556), 8, Z(330))), att=((X(556), 5.5, Z(520)), (X(556), 8, Z(610))), dfn=((X(556), 11.5, Z(130)), (X(556), 14, Z(50))), under=((X(140), -9, Z(512)), (X(128), -9, Z(470))), pocketa=((X(124), -9, Z(476)), (X(170), -8, Z(450))), pocketb=((X(762), -9, Z(442)), (X(792), -8, Z(462))), fromdoor=((X(205), 6, Z(505)), (X(145), -10, Z(455))), bland=((X(862), 9.3, Z(446)), (X(800), -12, Z(490))), bfoot=((X(796), -9, Z(490)), (X(764), -8, Z(470))), amain=((X(231), 9.5, Z(430)), (X(145), -12, Z(452))), under2=((X(400), -9.5, Z(456)), (X(700), -9, Z(448))), door=((X(300), 5.5, Z(508)), (X(236), 7, Z(503))), bdoor=((X(860), 8.5, Z(400)), (X(861), 9, Z(431))), stairs=((X(215), 5.5, Z(505)), (X(140), -10, Z(480))), sea=((X(870), 8.5, Z(455)), (X(1100), -30, Z(700))), main=((X(258), 8.5, Z(440)), (X(258), 9, Z(300))))
for v in a[0].split(','): p, t = [B(q) for q in V[v]]; co.location = p; co.rotation_euler = (t - p).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = OUT + '/look_' + v + '.jpg'; bpy.ops.render.render(write_still=True)
