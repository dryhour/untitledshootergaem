"""blender -b -P export.py -- <gun.blend> <out.fbx>: the gun's parts as separate meshes, named as in the game, each about its own middle; positions stay in place."""
import bpy,sys,os,math; from mathutils import Vector as V,Matrix
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]); mat=bpy.data.materials.new('Gun'); import json; H=os.path.dirname(os.path.abspath(__file__)); GUN=json.load(open(H+'/guns.json')).get(os.path.basename(a[0])[:-6]); ROT={}
if GUN:
    seen=set()
    for p in [p for g in json.load(open(H+'/data/inventory.json')) if g['gun']==GUN['gun'] for p in g['parts'] if p['c']=='MeshPart']:
        n=GUN['parts'].get(str(p['id'])); r=p['cf'][3:]; M=Matrix((r[0:3],r[3:6],r[6:9])); C=Matrix(((1,0,0),(0,0,-1),(0,1,0)))      # game axes to Blender's
        if n and n not in seen: seen.add(n); ROT[n]=(C@M.transposed()@C.transposed()).to_4x4()
mat=mat; HALF=Matrix.Rotation(math.pi,4,'Z')
for o in list(bpy.context.scene.objects):
    if o.type!='MESH' or GUN and o.name in GUN.get('borrowed',{}): bpy.data.objects.remove(o); continue
    vs=o.data.vertices; c=sum((V((min(v.co[i] for v in vs)+max(v.co[i] for v in vs) if i==j else 0) for j in range(3)) for i in range(3)),V())/2; o.data.transform(HALF@ROT.get(o.name,Matrix())@Matrix.Translation(-c)); o.location=HALF@c;  # Studio's importer turns meshes half way round
    o.data.name=o.name; o.data.materials.clear(); o.data.materials.append(mat); o.select_set(True)
bpy.ops.export_scene.fbx(filepath=a[1],object_types={'MESH'},use_tspace=True,apply_unit_scale=True,apply_scale_options='FBX_SCALE_UNITS',axis_forward='-Z',axis_up='Y',mesh_smooth_type='OFF',use_mesh_modifiers=False,bake_anim=False,path_mode='STRIP')
print('EXPORTED',[(o.name,len(o.data.polygons)) for o in bpy.context.scene.objects])
