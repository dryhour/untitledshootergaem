# blender -b lobby.blend -t 3 -P look.py -- <views> <samples> <WxH> <sun azimuth> <sun height> : previews from the menu's camera
import bpy,sys,math,os
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; HL=os.path.dirname(os.path.abspath(__file__))+'/'; sc=bpy.context.scene; B=lambda p:Vector((p[0],-p[2],p[1]))
for m in bpy.data.materials:
    if m.use_nodes and m.node_tree.nodes.get('Material Output') and m.node_tree.nodes.get('Principled BSDF'):
        nt=m.node_tree; b=nt.nodes['Principled BSDF']; g=nt.nodes.new('ShaderNodeNewGeometry'); t=nt.nodes.new('ShaderNodeBsdfTransparent'); x=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(g.outputs['Backfacing'],x.inputs[0]); nt.links.new(b.outputs[0],x.inputs[1]); nt.links.new(t.outputs[0],x.inputs[2])
        cd=nt.nodes.new('ShaderNodeCameraData'); mr=nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=60; mr.inputs[2].default_value=1300; mr.inputs[4].default_value=.85; nt.links.new(cd.outputs['View Distance'],mr.inputs[0]); e=nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.62,.66,.70,1); y=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(mr.outputs[0],y.inputs[0]); nt.links.new(x.outputs[0],y.inputs[1]); nt.links.new(e.outputs[0],y.inputs[2]); nt.links.new(y.outputs[0],nt.nodes['Material Output'].inputs[0])
sc.render.engine='CYCLES'; sc.render.threads_mode='FIXED'; sc.render.threads=3; c=sc.cycles; c.samples=int(a[1]); c.use_denoising=True; c.max_bounces=3; c.transparent_max_bounces=10
sc.render.resolution_x,sc.render.resolution_y=[int(v) for v in a[2].split('x')]; sc.render.image_settings.file_format='JPEG'; sc.render.use_persistent_data=True
w=bpy.data.worlds.new('W'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.45,.60,.85,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.5
l=bpy.data.lights.new('Sun','SUN'); l.energy=5; l.angle=.01; l.color=(1,.88,.72); o=bpy.data.objects.new('Sun',l); sc.collection.objects.link(o); az,el=math.radians(float(a[3])),math.radians(float(a[4])); d=B((math.sin(az)*math.cos(el),math.sin(el),math.cos(az)*math.cos(el))); o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.view_settings.exposure=-.1
k=bpy.data.cameras.new('C'); co=bpy.data.objects.new('C',k); sc.collection.objects.link(co); sc.camera=co; k.clip_end=3000; k.sensor_fit='VERTICAL'; k.angle=math.radians(70)
E=Vector((0,44.2,0)); V=dict(m=(E,E+Vector((0,-.05,1))),l=(E,E+Vector((.07,-.09,1))),r=(E,E+Vector((-.07,-.01,1))),t=(Vector((-60,120,-70)),Vector((0,30,60))))
for v in a[0].split(','): p,t=[B(q) for q in V[v]]; co.location=p; co.rotation_euler=(t-p).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=HL+'look_'+v+'.jpg'; bpy.ops.render.render(write_still=True)
