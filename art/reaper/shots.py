"""Lit pictures of the finished, painted man:  blender -b reaper.blend --python shots.py -- outdir [names]"""
import bpy,sys,os,math; from mathutils import Vector
H=os.path.dirname(os.path.abspath(__file__))+"/"; a=sys.argv[sys.argv.index("--")+1:]; out=a[0]; want=a[1:]; sc=bpy.context.scene; S=3.483333
m=bpy.data.materials.new("Skin"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]
def img(k,cs): n=t.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(H+f"tex/Reaper_{k}.png"); n.image.colorspace_settings.name=cs; return n.outputs[0]
t.links.new(img("Color","sRGB"),b.inputs["Base Color"]); t.links.new(img("Rough","Non-Color"),b.inputs["Roughness"]); t.links.new(img("Metal","Non-Color"),b.inputs["Metallic"]); nm=t.nodes.new("ShaderNodeNormalMap"); nm.uv_map="UVMap"; t.links.new(img("Normal","Non-Color"),nm.inputs["Color"]); t.links.new(nm.outputs[0],b.inputs["Normal"])
g=bpy.data.materials.new("G"); g.use_nodes=True; q=g.node_tree.nodes["Principled BSDF"]; q.inputs["Roughness"].default_value=.12; e=g.node_tree.nodes.new("ShaderNodeTexImage"); e.image=bpy.data.images.load(H+"tex/Reaper_Eye.png"); g.node_tree.links.new(e.outputs[0],q.inputs["Base Color"])
mo=bpy.data.materials.new("Mo"); mo.use_nodes=True; mq=mo.node_tree.nodes["Principled BSDF"]; mq.inputs["Roughness"].default_value=.6; me_=mo.node_tree.nodes.new("ShaderNodeTexImage"); me_.image=bpy.data.images.load(H+"../agents/Mouth.png"); mo.node_tree.links.new(me_.outputs[0],mq.inputs["Base Color"])
for x in(m,g,mo): x.use_backface_culling=True
for o in bpy.data.objects:
    if o.type=="MESH":
        for u in o.data.uv_layers: u.active_render=u.name=="UVMap"
        o.data.materials.clear(); o.data.materials.append(g if "Eye" in o.name else mo if "Mouth" in o.name else m); [setattr(p,"material_index",0) for p in o.data.polygons]
sc.render.engine="BLENDER_EEVEE_NEXT"; sc.eevee.taa_render_samples=24; sc.view_settings.view_transform="AgX"; w=sc.world or bpy.data.worlds.new("W"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.42,.47,.55,1); w.node_tree.nodes["Background"].inputs[1].default_value=.55
def light(p,e,s,c):
    d=bpy.data.lights.new("l","AREA"); d.energy=e; d.size=s; d.color=c; o=bpy.data.objects.new("l",d); sc.collection.objects.link(o); o.location=p; o.rotation_euler=(Vector((0,0,1))-Vector(p)).to_track_quat("-Z","Y").to_euler()
light((-1.8,-2.6,3.2),130,1.2,(1,.95,.88)); light((2.6,-1.2,1.6),50,1.5,(.8,.9,1)); light((1.2,2.6,2.8),150,.8,(.75,.88,1)); light((-1.5,2.4,1.5),60,1,(1,.9,.8))
c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=70
def shot(n,az,el,z,dist,res):
    if want and n not in want: return
    a,e=math.radians(az),math.radians(el); d=Vector((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); at=Vector((0,0,z/S)); c.location=at+d*dist/S; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); sc.render.resolution_x,sc.render.resolution_y=res; sc.render.filepath=f"{out}/s_{n}.png"; bpy.ops.render.render(write_still=True)
shot("front",0,3,3.13,14.6,(600,900)); shot("q",32,5,3.13,14.6,(600,900)); shot("side",90,3,3.13,14.6,(600,900)); shot("back",150,6,3.13,14.6,(600,900)); shot("bust",28,2,5.2,5.6,(1000,900)); shot("arm",75,8,3.9,5.6,(1000,900)); shot("legs",25,8,1.4,7.0,(800,900)); shot("face",5,0,5.75,3.2,(900,800))
shot("side2",80,5,4.4,3.2,(1000,900))
