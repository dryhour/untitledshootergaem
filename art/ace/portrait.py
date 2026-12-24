"""Ace's picture for the menus:  blender -b ace.blend --python portrait.py -- Beauty size samples threads out.png"""
import bpy,sys,os,math; from mathutils import Vector
H=os.path.dirname(os.path.abspath(__file__))+"/"; *_,size,smp,thr,dst=sys.argv; sys.argv=sys.argv[:sys.argv.index("--")+1]+["Beauty",size,smp,thr]
src=open(H+"bake.py").read(); src=src[:src.index("for m in bpy.data.materials:")]; exec(compile(src.replace("os.path.abspath(__file__)",repr(H+"bake.py")),"bake","exec"))
for m in bpy.data.materials:
    if m.name!="Glow": build(m)
g=G(bpy.data.materials["Glow"]); e=g.n("ShaderNodeEmission"); e.inputs[0].default_value=(0,.9,.34,1); e.inputs[1].default_value=.55; g.l(e.outputs[0],g.n("ShaderNodeOutputMaterial").inputs[0])
sc.cycles.max_bounces=4; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.view_settings.view_transform="AgX"; sc.view_settings.exposure=.15; sc.view_settings.look="AgX - Medium High Contrast"
w=bpy.data.worlds.new("W"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.45,.52,.62,1); w.node_tree.nodes["Background"].inputs[1].default_value=.22
at=Vector((0,0,5.55/S))
def light(p,e,s,c):
    d=bpy.data.lights.new("l","AREA"); d.energy=e; d.size=s; d.color=c; o=bpy.data.objects.new("l",d); sc.collection.objects.link(o); o.location=p; o.rotation_euler=(at-Vector(p)).to_track_quat("-Z","Y").to_euler()
light((-1.9,-1.35,2.75),58,.45,(1,.95,.87)); light((1.7,-1.4,1.5),13,1.2,(.75,.87,1)); light((1.1,1.5,2.3),120,.6,(.78,.90,1)); light((-1.3,1.4,2.0),85,.6,(1,.90,.78))
c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=85
a,el=math.radians(13),math.radians(-1); d=Vector((math.sin(a)*math.cos(el),-math.cos(a)*math.cos(el),math.sin(el))); at=Vector((0,-.02/S,5.655/S)); c.location=at+d*.945; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
sc.render.resolution_x=sc.render.resolution_y=int(size); sc.render.image_settings.color_mode="RGBA"; sc.render.filepath=dst; bpy.ops.render.render(write_still=True); print("PORTRAIT")
