"""smalltown.blend + spawns.blend -> art/towers/roblox/smalltown.glb (pieces S1, S2, ...), pieces.txt (what each is and where), props.txt (what
the big map has already: which, where), solids.txt (the boxes of spawns.py) and bays.txt (house fronts that stand out from their wall).
blender -b smalltown.blend -t 4 -P export.py"""
import bpy, json, re, os, math
from mathutils import Matrix, Vector
H = os.path.dirname(os.path.abspath(__file__)) + '/'; T = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))); g = lambda *v: ' '.join('%g' % round(x, 3) for x in v)
with bpy.data.libraries.load(H + 'spawns.blend') as (a, b): b.objects = list(a.objects)
spawn = [o for o in b.objects if o and o.type == 'MESH']
new = bpy.data.collections.new('EXPORT'); bpy.context.scene.collection.children.link(new); bpy.ops.object.select_all(action='DESELECT')
plain = bpy.data.materials.new('Plain'); props = []; pieces = []; tris = big = n = 0
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o not in spawn] + spawn:
    me = o.data; mw = o.matrix_world.copy() if o not in spawn else Matrix.Identity(4); col = '' if o in spawn else o.users_collection[0].name
    lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)]); hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)]); c = T @ (mw @ ((lo + hi) / 2))
    if col == 'Props':
        loc, rot, sc = mw.decompose(); R = T @ rot.to_matrix() @ T.transposed(); d = hi - lo
        props.append('%s %s %s %s' % (me.name, g(*c), g(math.degrees(math.atan2(R[0][2], R[0][0]))), g(d.x * sc.x, d.z * sc.z, d.y * sc.y))); continue
    if col == 'LayoutParts' and o.name.startswith(('FullCover', 'HalfCover')): continue      # those break: they stay parts
    m = me.copy(); m.transform(mw); m.transform(Matrix.Translation(-(mw @ ((lo + hi) / 2)))); name0 = o.name; mat = re.sub(r'\.\d+$', '', me.materials[0].name)
    if name0.startswith('W_'): c.z -= 85      # (spawns.py)
    m.materials.clear(); m.materials.append(plain)
    for u in list(m.uv_layers): u.name = 'UVMap'
    m.calc_loop_triangles(); t = len(m.loop_triangles); tris += t; big = max(big, t); n += 1; name = 'S%d' % n
    pieces.append('%s %s %s %s' % (name, ('Spawn_' if o in spawn else '') + re.sub(r'\W', '_', name0), re.sub(r'\W', '_', mat), g(*c))); m.name = name
    ob = bpy.data.objects.new(name, m); new.objects.link(ob); ob.select_set(True); bpy.context.view_layer.objects.active = ob
bpy.ops.export_scene.gltf(filepath=H + '../towers/roblox/smalltown.glb', export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_tangents=False, export_texcoords=True, export_materials='EXPORT', export_animations=False, export_apply=False)
solids = []
for c in json.load(open(H + 'spawns.json'))['col']:
    p = list(c['pos']); p[2] -= 85 if c['zone'] == 'W' else 0; solids.append('%s %s %s %s %s' % (c['kind'], g(*p), g(*c['size']), g(math.degrees(c['ry'])), c['mat']))
bays = []
for q in json.load(open(H + 'stats2.json'))['bays']:      # 8 corners: along x (2), up (2), out (2)
    q = [Vector(v) for v in q]; m = sum(q, Vector()) / 8; al = q[4] - q[0]; bays.append('%s %s %s' % (g(*m), g(math.degrees(math.atan2(-al.z, al.x))), g(al.length, abs(q[2].y - q[0].y), (q[1] - q[0]).length)))
for f, l in (('pieces', pieces), ('props', props), ('solids', solids), ('bays', bays)): open(H + f + '.txt', 'w').write(';'.join(l))
print('PIECE total', n, tris, 'biggest', big, 'props', len(props), 'solids', len(solids), 'bays', len(bays))
