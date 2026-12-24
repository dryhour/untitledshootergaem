# blender -b rig.blend -P export.py : rig.glb for Roblox. Each mesh sits on its own middle and carries its place in its name (hundredths of a stud).
import bpy, os
from mathutils import Matrix, Vector
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../towers/roblox/rig.glb'; T = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))); new = bpy.data.collections.new('EXPORT'); bpy.context.scene.collection.children.link(new); plain = bpy.data.materials.new('Plain')
ONLY = set(os.environ['ONLY'].split()) if os.environ.get('ONLY') else None      # ONLY="T0N_Kit ...": just those
bpy.ops.object.select_all(action='DESELECT')
for o in [o for o in bpy.data.collections['RIG'].objects if not ONLY or o.name in ONLY]:
    me = o.data.copy(); lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)]); hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)]); c = (lo + hi) / 2; assert max(hi - lo) < 2040, (o.name, hi - lo)
    me.transform(Matrix.Translation(-c)); me.materials.clear(); me.materials.append(plain); n = f'M~{o.name}~' + '~'.join(str(round(x * 100)) for x in T @ c); me.name = n; b = bpy.data.objects.new(n, me); new.objects.link(b); b.select_set(True); bpy.context.view_layer.objects.active = b
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_tangents=False, export_texcoords=True, export_materials='EXPORT', export_animations=False, export_apply=False); print('EXP', len(new.objects), os.path.getsize(OUT))
