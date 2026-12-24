"""scrims.blend -> art/towers/roblox/scrims.glb (pieces M1, M2, ...: Blender cuts long names), pieces.txt (what each one is and where)
and props.json (the pieces that Nuked Town has already: which, where). blender -b scrims.blend -t 3 -P export.py"""
import bpy, json, re, os
from mathutils import Matrix, Vector
H = os.path.dirname(os.path.abspath(__file__)) + '/'; OFF = 304
T = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
new = bpy.data.collections.new('EXPORT'); bpy.context.scene.collection.children.link(new); bpy.ops.object.select_all(action='DESELECT')
plain = bpy.data.materials.new('Plain'); props = []; pieces = []; tris = big = n = 0
for o in list(bpy.data.objects):
    if o.type != 'MESH': continue
    col = o.users_collection[0].name; me = o.data
    lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)]); hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)])
    c = T @ (o.matrix_world @ ((lo + hi) / 2))
    if col == 'Props':
        loc, rot, sc = o.matrix_world.decompose(); R = T @ rot.to_matrix() @ T.transposed(); d = hi - lo
        props.append([me.name, [round(c.x - OFF, 3), round(c.y, 3), round(c.z, 3)], [round(R[i][j], 5) for i in range(3) for j in range(3)], [round(max(v, .05), 3) for v in (d.x * sc.x, d.z * sc.z, d.y * sc.y)]]); continue
    if col == 'LayoutParts' and o.name.startswith(('FullCover', 'HalfCover')): continue      # those break: they stay parts
    if o.name == 'Ramp.003': o.location.z -= .03; c.y -= .03        # lies level with its neighbour
    m = me.copy(); m.transform(o.matrix_world); q = Matrix.Translation(-(o.matrix_world @ ((lo + hi) / 2))); m.transform(q); mat = me.materials[0].name
    if o.name == 'Ramp.003': m.transform(Matrix.Translation((0, 0, -.03)) @ Matrix.Translation((0, 0, .03)))
    m.materials.clear(); m.materials.append(plain)
    for u in list(m.uv_layers): u.name = 'UVMap'
    m.calc_loop_triangles(); t = len(m.loop_triangles); tris += t; big = max(big, t); n += 1
    name = 'M%d' % n; pieces.append('%s %s %s %g %g %g' % (name, re.sub(r'\W', '_', o.name), re.sub(r'\W', '_', mat), round(c.x - OFF, 3), round(c.y, 3), round(c.z, 3))); m.name = name
    ob = bpy.data.objects.new(name, m); new.objects.link(ob); ob.select_set(True); bpy.context.view_layer.objects.active = ob
bpy.ops.export_scene.gltf(filepath=H + '../towers/roblox/scrims.glb', export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_tangents=False, export_texcoords=True, export_materials='EXPORT', export_animations=False, export_apply=False)
open(H + 'pieces.txt', 'w').write(';'.join(pieces)); json.dump(props, open(H + 'props.json', 'w')); print('PIECE total', n, tris, 'biggest', big, 'props', len(props))
