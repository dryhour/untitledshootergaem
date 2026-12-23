import bpy,json,os
from mathutils import Matrix,Vector
P='/Users/drp/Desktop/CodingProjects/untitledshootergaem/art/towers/roblox/'; T=Matrix(((1,0,0),(0,0,1),(0,-1,0))); new=bpy.data.collections.new('EXPORT'); bpy.context.scene.collection.children.link(new); plain=bpy.data.materials.new('Plain'); rows=[]
for o in list(bpy.data.collections['SPAWNS'].objects):
    me=o.data.copy(); lo=Vector([min(v.co[i] for v in me.vertices) for i in range(3)]); hi=Vector([max(v.co[i] for v in me.vertices) for i in range(3)]); c=(lo+hi)/2; me.transform(Matrix.Translation(-c)); me.materials.clear(); me.materials.append(plain)
    n=f'M~{o.name}~'+'~'.join(str(round(x*100)) for x in T@c); me.name=n; ob=bpy.data.objects.new(n,me); new.objects.link(ob); ob.select_set(True); d=hi-lo; assert len(me.polygons)<19500; rows.append([o.name,[round(x,4) for x in T@c],[round(max(x,.05),4) for x in(d.x,d.z,d.y)]])
bpy.context.view_layer.objects.active=ob
bpy.ops.export_scene.gltf(filepath=P+'lobby.glb',export_format='GLB',use_selection=True,export_yup=True,export_normals=True,export_tangents=False,export_texcoords=True,export_materials='EXPORT',export_animations=False,export_apply=False); json.dump(rows,open(P+'place_lobby.json','w')); print('EXP',len(rows),os.path.getsize(P+'lobby.glb'))
