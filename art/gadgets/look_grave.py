# pictures of a sheet's pieces: blender -b X.blend -t 2 --python look_grave.py -- outdir sheet|hi obj:x:y:z:turn ... @name:fx,fy,fz:tx,ty,tz:w:h ...
import bpy,sys,os,math; from mathutils import Vector as V,Matrix as M
H=os.path.dirname(os.path.abspath(__file__))+'/'; out,sheet,*A=sys.argv[sys.argv.index('--')+1:]; sc=bpy.context.scene; use=[]
if sheet!='hi':
    m=bpy.data.materials.new('Skin'); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']
    for k,s in(('Color','Base Color'),('Rough','Roughness'),('Metal','Metallic'),('Normal',None)):
        i=t.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(H+f'tex/{sheet}_{k}.png')
        if k!='Color': i.image.colorspace_settings.name='Non-Color'
        if s: t.links.new(i.outputs[0],b.inputs[s])
        else: q=t.nodes.new('ShaderNodeNormalMap'); t.links.new(i.outputs[0],q.inputs[1]); t.links.new(q.outputs[0],b.inputs['Normal'])
else:
    C=dict(Soil=(.09,.06,.04),Wood=(.22,.15,.09),Bone=(.6,.52,.38),Root=(.13,.09,.05),Iron=(.12,.11,.1),Pit=(.01,.01,.01),White=(.85,.9,.95),Eye=(.01,.01,.02),Paper=(.5,.02,.02),Clay=(.4,.36,.3),Gold=(.7,.45,.1),Fuse=(.3,.27,.2),Tape=(.02,.02,.02),Poly=(.05,.05,.055),Rubber=(.02,.02,.02),Olive=(.11,.13,.06),RScreen=(.02,.12,.08),Bare=(.4,.4,.38),Steel=(.1,.1,.1),Hazard=(.6,.4,.04),Lamp=(.1,.8,1),Red=(.6,.02,.02),Glass=(.02,.05,.1))
    for x in bpy.data.materials: x.use_nodes=True; x.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(*C.get(x.name,(.5,.5,.5)),1); x.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.8
for o in bpy.data.objects: o.hide_render=True
for a in [a for a in A if a[0]!='@']:
    n,x,y,z,r=a.split(':'); o=bpy.data.objects[n+('_hi' if sheet=='hi' and bpy.data.objects.get(n+'_hi') else '')]; o=o.copy(); o.data=o.data.copy(); sc.collection.objects.link(o); o.hide_render=False; o.matrix_world=M.Translation((float(x),float(y),float(z)))@M.Rotation(math.radians(float(r)),4,'Z')
    if sheet!='hi': [o.data.materials.__setitem__(i,m) for i in range(len(o.data.materials))]
g=bpy.data.meshes.new('g'); g.from_pydata([(-60,-60,0),(60,-60,0),(60,60,0),(-60,60,0)],[],[(0,1,2,3)]); go=bpy.data.objects.new('g',g); sc.collection.objects.link(go); gm=bpy.data.materials.new('gm'); gm.use_nodes=True; gm.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.32,.31,.29,1); g.materials.append(gm)
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.65,.8,1); w.node_tree.nodes['Background'].inputs[1].default_value=.9; sc.world=w
s=bpy.data.lights.new('s','SUN'); s.energy=3.4; s.angle=.05; so=bpy.data.objects.new('s',s); so.rotation_euler=(.8,.25,-.5); sc.collection.objects.link(so)
sc.render.engine='CYCLES'; sc.cycles.samples=14; sc.cycles.use_denoising=True; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.view_settings.view_transform='AgX'
cam=bpy.data.cameras.new('c'); cam.lens=50; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
for a in [a for a in A if a[0]=='@']:
    n,f,t,x,y=a[1:].split(':'); f=V(map(float,f.split(','))); t=V(map(float,t.split(','))); co.location=f; co.rotation_euler=(t-f).to_track_quat('-Z','Y').to_euler(); so.rotation_euler=(.8,.25,-.5 if f.y<t.y else 2.6); sc.render.resolution_x,sc.render.resolution_y=int(x),int(y); sc.render.filepath=f'{out}/{n}.png'; bpy.ops.render.render(write_still=True)
