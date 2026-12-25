"""Looks at scrims.blend from people's height: blender -b scrims.blend -t 3 -P look.py -- out_folder"""
import bpy, math, sys
from mathutils import Vector
S = bpy.context.scene; out = sys.argv[-1]
B = lambda p: Vector((p[0], -p[2], p[1]))
for c in ('LayoutParts',): bpy.data.collections[c].hide_render = False
sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sun.data.energy = 4; sun.data.angle = .02; sun.rotation_euler = (math.radians(42), 0, math.radians(35)); S.collection.objects.link(sun)
w = bpy.data.worlds.new('W'); S.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .66, .9, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .9
cam = bpy.data.objects.new('C', bpy.data.cameras.new('C')); S.collection.objects.link(cam); S.camera = cam; cam.data.sensor_fit = 'VERTICAL'; cam.data.angle = math.radians(70); cam.data.clip_end = 2000
S.render.engine = 'BLENDER_EEVEE_NEXT'; S.eevee.taa_render_samples = 12; S.render.resolution_x, S.render.resolution_y = 960, 540; S.view_settings.view_transform = 'Standard'
V = dict(spawnA=((-3, 6, -300), (20, 7, -400)), spawnD=((66, 6, -445), (95, 9, -400)), siteB=((130, 14, -345), (90, 3, -385)), mid=((40, 6, -430), (0, 6, -330)), lane=((60, 6, -330), (125, 6, -330)), yard=((-60, 6, -445), (66, 8, -455)), cat=((-22, 14, -350), (-60, 11, -390)), over=((160, 150, -260), (30, 0, -390)))
for n, (a, b) in V.items():
    cam.location = B(a); cam.rotation_euler = (B(b) - B(a)).to_track_quat('-Z', 'Y').to_euler(); S.render.filepath = out + '/' + n + '.png'; bpy.ops.render.render(write_still=True)
