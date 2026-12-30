# the reinforcement on a 6 stud crate, and the driver: blender -b reinforce.blend --python look_reinforce.py -- outdir
import bpy,sys,os,math; from mathutils import Vector as V,Matrix as M
H=os.path.dirname(os.path.abspath(__file__))+'/'; out=sys.argv[-1]; sc=bpy.context.scene; ob=bpy.data.objects; pi=math.pi
def skin(n):
    m=bpy.data.materials.new('S'+n); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']
    for k,s in(('Color','Base Color'),('Rough','Roughness'),('Metal','Metallic'),('Normal',None)):
        i=t.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(H+f'tex/{n}_{k}.png')
        if k!='Color': i.image.colorspace_settings.name='Non-Color'
        if s: t.links.new(i.outputs[0],b.inputs[s])
        else: q=t.nodes.new('ShaderNodeNormalMap'); t.links.new(i.outputs[0],q.inputs[1]); t.links.new(q.outputs[0],b.inputs['Normal'])
    return m
A,D=skin('Reinforce'),skin('ReDriver')
for n in('RePlate','ReAngle','ReCap','ReDriver'):
    me=ob[n].data; me.materials.clear(); me.materials.append(D if n=='ReDriver' else A); me.polygons.foreach_set('material_index',[0]*len(me.polygons)); ob[n].hide_render=True
def put(n,X): o=bpy.data.objects.new(n,ob[n].data); sc.collection.objects.link(o); o.matrix_world=X; return o
T=M.Translation; RZ=lambda a:M.Rotation(a,4,'Z'); C=T((0,0,3))
bpy.ops.mesh.primitive_cube_add(size=6,location=(0,0,3)); w=bpy.data.materials.new('w'); w.use_nodes=True; w.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.12,.07,.03,1); bpy.context.object.data.materials.append(w)
for f in(0,pi/2,-pi/2):
    for x in(-1.5,1.5):
        for z in(-1.5,1.5): put('RePlate',C@RZ(f)@T((x,-3,z)))
for x in(-1.5,1.5):
    for y in(-1.5,1.5): put('RePlate',C@T((x,y,3))@M.Rotation(-pi/2,4,'X'))
for k in range(4):
    put('ReAngle',C@RZ(k*pi/2)@T((-3,-3,-1.5))); put('ReAngle',C@RZ(k*pi/2)@T((-3,-3,1.2))@M.Diagonal((1,1,.8,1))); put('ReCap',C@RZ(k*pi/2)@T((-3,-3,3)))
    for x in(-1.35,1.35): put('ReAngle',C@RZ(k*pi/2)@T((x,-3,3))@M.Rotation(pi/2,4,'Y')@M.Diagonal((1,1,.9,1)))
put('ReDriver',T((5.0,-3.4,1.6))@RZ(-.9)@M.Scale(2.2,4))
g=bpy.data.meshes.new('g'); g.from_pydata([(-40,-40,0),(40,-40,0),(40,40,0),(-40,40,0)],[],[(0,1,2,3)]); go=bpy.data.objects.new('g',g); sc.collection.objects.link(go); gm=bpy.data.materials.new('gm'); gm.use_nodes=True; gm.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.32,.31,.29,1); g.materials.append(gm)
w_=bpy.data.worlds.new('w'); w_.use_nodes=True; w_.node_tree.nodes['Background'].inputs[0].default_value=(.55,.65,.8,1); w_.node_tree.nodes['Background'].inputs[1].default_value=.9; sc.world=w_
s=bpy.data.lights.new('s','SUN'); s.energy=3.4; s.angle=.05; so=ob.new('s',s); so.rotation_euler=(.7,.15,-.5); sc.collection.objects.link(so)
sc.render.engine='CYCLES'; sc.cycles.samples=14; sc.cycles.use_denoising=True; sc.render.threads_mode='FIXED'; sc.render.threads=int(os.environ.get('THREADS',2)); sc.view_settings.view_transform='AgX'
cam=bpy.data.cameras.new('c'); cam.lens=50; co=ob.new('c',cam); sc.collection.objects.link(co); sc.camera=co
f,t=V((5.5,-13,6.6)),V((1.4,-1,2.8)); co.location=f; co.rotation_euler=(t-f).to_track_quat('-Z','Y').to_euler(); sc.render.resolution_x,sc.render.resolution_y=1300,850; sc.render.filepath=out+'/rein.png'; bpy.ops.render.render(write_still=True)
