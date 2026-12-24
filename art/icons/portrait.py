"""An agent's picture for the menus, from their model and its paint:  blender -b ../water/sailor.blend --python portrait.py -- size samples threads out.png [key=value ...]
keys: az el (where the camera stands, degrees), z (height looked at, studs), x (sideways), dist, gaze (how far the eyes turn to the camera, degrees), exp (exposure), key fill rim (light strengths), matte (the least roughness skin may have)"""
import bpy,sys,os,math,glob; from mathutils import Vector,Matrix
*_,=sys.argv; a=sys.argv[sys.argv.index("--")+1:]; size,smp,thr,dst=a[:4]; o=dict(az=13,el=-1,z=5.72,x=0,dist=1.05,gaze=0,exp=.15,key=40,fill=9,rim=1,matte=0); o.update((k,float(v)) for k,v in(i.split("=") for i in a[4:]))
H=os.path.dirname(bpy.data.filepath)+"/"; sys.argv=sys.argv[:sys.argv.index("--")+1]+["Beauty",size,smp,thr]
src=open(H+"bake.py").read(); src=src[:src.index('if __name__=="__main__"')]; exec(compile(src.replace("os.path.abspath(__file__)",repr(H+"bake.py")),"bake","exec"),globals())
own=glob.glob(H+"tex/*_Eye.png")
for m in bpy.data.materials:
    if m.name=="Eye" and own:      # the movable eyes wear a picture of their own
        g=G(m); e=g.n("ShaderNodeTexImage"); e.image=bpy.data.images.load(own[0]); b=g.n("ShaderNodeBsdfPrincipled"); b.inputs["Roughness"].default_value=.10; g.l(e.outputs[0],b.inputs["Base Color"]); g.l(b.outputs[0],g.n("ShaderNodeOutputMaterial").inputs[0])
    elif m.users>(1 if m.use_fake_user else 0): build(m)
if o["matte"]:
    t=bpy.data.materials["Skin"].node_tree; b=next(n for n in t.nodes if n.type=="BSDF_PRINCIPLED"); r=b.inputs["Roughness"]; q=t.nodes.new("ShaderNodeMath"); q.operation="MAXIMUM"; q.inputs[1].default_value=o["matte"]; q.inputs[0].default_value=r.default_value
    if r.is_linked: t.links.new(r.links[0].from_socket,q.inputs[0])
    t.links.new(q.outputs[0],r)
az=math.radians(o["az"])
for e in bpy.data.objects:
    if "PlayerBase_Eye" in e.name:
        v=[Vector(c) for c in e.bound_box]; mid=sum(v,Vector())/8; e.data.transform(Matrix.Translation(mid)@Matrix.Rotation(math.radians(o["gaze"]),4,"Z")@Matrix.Translation(-mid))
sc.cycles.max_bounces=4; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.view_settings.view_transform="AgX"; sc.view_settings.exposure=o["exp"]; sc.view_settings.look="AgX - Medium High Contrast"
w=bpy.data.worlds.new("W"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.45,.52,.62,1); w.node_tree.nodes["Background"].inputs[1].default_value=.22
def light(p,e,s,c):
    at=Vector((0,0,5.55/S)); d=bpy.data.lights.new("l","AREA"); d.energy=e; d.size=s; d.color=c; q=bpy.data.objects.new("l",d); sc.collection.objects.link(q); q.location=p; q.rotation_euler=(at-Vector(p)).to_track_quat("-Z","Y").to_euler()
light((-1.7,-1.75,2.15),o["key"],.45,(1,.95,.87)); light((1.7,-1.4,1.5),o["fill"],1.2,(.75,.87,1)); light((1.1,1.5,2.3),120*o["rim"],.6,(.78,.90,1)); light((-1.3,1.4,2.0),85*o["rim"],.6,(1,.90,.78))
c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=85; c.data.clip_start=.01
el=math.radians(o["el"]); d=Vector((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el))); at=Vector((o["x"]/S,-.06/S,o["z"]/S)); c.location=at+d*o["dist"]; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
sc.render.resolution_x=sc.render.resolution_y=int(size); sc.render.image_settings.color_mode="RGBA"; sc.render.filepath=dst; bpy.ops.render.render(write_still=True); print("PORTRAIT",dst)
