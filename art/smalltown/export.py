"""smalltown.blend + spawns.blend -> art/towers/roblox/smalltown.glb (pieces S1, S2, ...), pieces.txt (what each is and where), props.txt (what
the big map has already: which, where), solids.txt (the boxes of spawns.py) and bays.txt (house fronts that stand out from their wall).
The wall at the catwalk's end comes out of wall.blend (build.py with WALL=1).
blender -b smalltown.blend -t 4 -P export.py"""
import bpy, bmesh, json, re, os, math
from mathutils import Matrix, Vector
H = os.path.dirname(os.path.abspath(__file__)) + '/'; T = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))); g = lambda *v: ' '.join('%g' % round(x, 3) for x in v)
with bpy.data.libraries.load(H + 'spawns.blend') as (a, b): b.objects = list(a.objects)
spawn = [o for o in b.objects if o and o.type == 'MESH']
# the wall: what is there in wall.blend and not here, put into the pieces of the same name; what it hides here goes
LO, HI = (-16.05, .9, -319.6), (.6, 40, -312.4); near = lambda q: all(LO[i] <= q[i] <= HI[i] for i in range(3)); at = lambda o, v: T @ (o.matrix_world @ v)
key = lambda qs: tuple(sorted(tuple(round(x, 2) for x in q) for q in qs))
here = [o for o in bpy.data.objects if o.type == 'MESH' and o not in spawn and o.users_collection[0].name != 'Props']; had = set()
for o in here:
    for p in o.data.polygons:
        qs = [at(o, o.data.vertices[i].co) for i in p.vertices]
        if all(near(q) for q in qs): had.add(key(qs))
    bm = bmesh.new(); bm.from_mesh(o.data)
    bad = [f for f in bm.faces if all(-16.01 <= q.x <= -.99 and -318.01 <= q.z <= -313.99 and q.y < 24 for q in (at(o, v.co) for v in f.verts))]
    if bad: print('PIECE hidden', o.name, len(bad)); bmesh.ops.delete(bm, geom=bad, context='FACES'); bm.to_mesh(o.data)
    bm.free()
with bpy.data.libraries.load(H + 'wall.blend') as (a, b): b.objects = [n for n in a.objects if n.startswith(('Shell_', 'Details_', 'Roof_', 'Brick_'))]
for o in b.objects:
    bm = bmesh.new(); bm.from_mesh(o.data); T0 = lambda v: T @ (o.matrix_basis @ v.co)
    over = [f for f in bm.faces if min(T0(v).x for v in f.verts) < -16.001 and max(T0(v).x for v in f.verts) > -15.999 and all(LO[2] <= T0(v).z <= HI[2] for v in f.verts) and key([T0(v) for v in f.verts]) not in had]
    if over:      # (its front is one with the house's: cut where the house ends)
        i = o.matrix_basis.inverted(); bmesh.ops.bisect_plane(bm, geom=over + list({e for f in over for e in f.edges}) + list({v for f in over for v in f.verts}), plane_co=i @ Vector((-16, 0, 0)), plane_no=i.to_3x3() @ Vector((1, 0, 0)))
    part = [f for f in bm.faces if any(near(T0(v)) and -318.5 < T0(v).z for v in f.verts) and not all(near(T0(v)) for v in f.verts) and key([T0(v) for v in f.verts]) not in had]
    no = [f for f in bm.faces if not all(near(T0(v)) for v in f.verts) or key([T0(v) for v in f.verts]) in had or all(abs(T0(v).x + 16) < .03 for v in f.verts)]
    left = len(bm.faces) - len(no)
    if left:
        bmesh.ops.delete(bm, geom=no, context='FACES'); bm.to_mesh(o.data); base = re.sub(r'\.\d+$', '', o.name); mat = re.sub(r'\.\d+$', '', o.data.materials[0].name)
        to = [q for q in here if q.name == base and re.sub(r'\.\d+$', '', q.data.materials[0].name) == mat]
        print('PIECE wall', base, mat, left, 'left out', len(part), 'into', [q.name for q in to]); qs = [T0(v) for v in bm.verts]
        print('PIECE    ', [round(min(q[i] for q in qs), 2) for i in range(3)], [round(max(q[i] for q in qs), 2) for i in range(3)])
        for i, u in enumerate(o.data.uv_layers): u.name = to[0].data.uv_layers[i].name
        bpy.context.scene.collection.objects.link(o); bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); to[0].select_set(True); bpy.context.view_layer.objects.active = to[0]; bpy.ops.object.join()
    bm.free()
    if not left: bpy.data.objects.remove(o)
# faces on top of each other flicker: the big map's cure (duplicates go, the rest are put .04 apart)
fix = open(H + '../towers/fix_flicker.py').read()
def sub(a, b):
    global fix
    assert fix.count(a) == 1, (fix.count(a), a); fix = fix.replace(a, b)
sub("o.type!='MESH' or o.users_collection[0].name not in", "o.type!='MESH' or not o.users_collection or o.users_collection[0].name not in")
sub("if o.name in ('FullCover.037'", "if o.name in () and o.name in ('FullCover.037'"); sub("bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)", "")
exec(compile(fix, 'fix_flicker.py', 'exec'), {'__name__': 'fix'})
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
for q in json.load(open(H + 'stats2.json'))['bays'] + [q for q in json.load(open(H + 'wall_stats.json'))['bays'] if all(near(v) and -318.7 < v[2] < -313.3 for v in q)]:      # 8 corners: along x (2), up (2), out (2)
    q = [Vector(v) for v in q]; m = sum(q, Vector()) / 8; al = q[4] - q[0]; bays.append('%s %s %s' % (g(*m), g(math.degrees(math.atan2(-al.z, al.x))), g(al.length, abs(q[2].y - q[0].y), (q[1] - q[0]).length)))
for f, l in (('pieces', pieces), ('props', props), ('solids', solids), ('bays', bays)): open(H + f + '.txt', 'w').write(';'.join(l))
print('PIECE total', n, tris, 'biggest', big, 'props', len(props), 'solids', len(solids), 'bays', len(bays))
