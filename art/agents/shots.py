"""Painted pictures of an agent, in one strip:  blender -b x.blend --python shots.py -- Name out.png [shots]      (the old .blend or the light one)
Shots: front q back face open side run crouch back2 bust. compare.sh puts old and new under each other."""
import bpy,sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import agents; import numpy as np; from mathutils import Matrix,Vector as V
a=sys.argv[sys.argv.index("--")+1:]; n,path=a[:2]; d,_,pre,_,_=agents.A[n]; TX=f"{agents.ART}/{d}/tex/{pre}_"; want=a[2:] or["front","q","back","face","open","side","run","crouch"]; sc=bpy.context.scene; S=3.483333
m=bpy.data.materials.new("Body"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]
def img(k,cs): q=t.nodes.new("ShaderNodeTexImage"); q.image=bpy.data.images.load(TX+k+".png"); q.image.colorspace_settings.name=cs; return q.outputs[0]
t.links.new(img("Color","sRGB"),b.inputs["Base Color"]); t.links.new(img("Rough","Non-Color"),b.inputs["Roughness"]); t.links.new(img("Metal","Non-Color"),b.inputs["Metallic"]); nm=t.nodes.new("ShaderNodeNormalMap"); nm.uv_map="UVMap"; t.links.new(img("Normal","Non-Color"),nm.inputs["Color"]); t.links.new(nm.outputs[0],b.inputs["Normal"])
def plain(name,p=None,em=None,ro=.3):
    g=bpy.data.materials.new(name); g.use_nodes=True; q=g.node_tree.nodes["Principled BSDF"]; q.inputs["Roughness"].default_value=ro
    if p and os.path.exists(p): e=g.node_tree.nodes.new("ShaderNodeTexImage"); e.image=bpy.data.images.load(p); g.node_tree.links.new(e.outputs[0],q.inputs["Base Color"])
    if em: q.inputs["Emission Color"].default_value=(*em,1); q.inputs["Emission Strength"].default_value=2
    return g
eye=plain("E",TX+"Eye.png",ro=.15); glow=plain("Gl",em=(.05,1,.62) if n=="Robot" else(.8,.9,1)); mo=plain("Mo",H+"/Mouth.png",ro=.6)
for o in bpy.data.objects:
    if o.type=="MESH":
        for u in o.data.uv_layers: u.active_render=u.name=="UVMap"
        o.data.materials.clear(); o.data.materials.append(eye if "Eye_" in o.name else glow if "Glow" in o.name else mo if "Mouth" in o.name else m); [setattr(p,"material_index",0) for p in o.data.polygons]
        for x in o.modifiers:
            if x.type=="ARMATURE": x.use_deform_preserve_volume=False
    if o.type=="MESH": 
        for x in o.data.materials: x.use_backface_culling=True
sc.render.engine="BLENDER_EEVEE_NEXT"; sc.eevee.taa_render_samples=16; sc.view_settings.view_transform="AgX"; w=sc.world or bpy.data.worlds.new("W"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.42,.47,.55,1); w.node_tree.nodes["Background"].inputs[1].default_value=.6
def light(p,e,s,c):
    d=bpy.data.lights.new("l","AREA"); d.energy=e; d.size=s; d.color=c; o=bpy.data.objects.new("l",d); sc.collection.objects.link(o); o.location=p; o.rotation_euler=(V((0,0,1))-V(p)).to_track_quat("-Z","Y").to_euler()
light((-1.8,-2.6,3.2),130,1.2,(1,.95,.88)); light((2.6,-1.2,1.6),50,1.5,(.8,.9,1)); light((1.2,2.6,2.8),150,.8,(.75,.88,1)); light((-1.5,2.4,1.5),60,1,(1,.9,.8))
c=bpy.data.objects.new("Cam",bpy.data.cameras.new("Cam")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=70; ao=bpy.data.objects["Armature"]; PB=ao.pose.bones
def turn(b,ax,deg): p=PB[b]; bpy.context.view_layer.update(); h=p.matrix.translation.copy(); p.matrix=Matrix.Translation(h)@Matrix.Rotation(math.radians(deg),4,ax)@Matrix.Translation(-h)@p.matrix; bpy.context.view_layer.update()
HOLD=[q for s,k in(("_l",-1),("_r",1)) for q in(("upperarm"+s,"X",-62),("upperarm"+s,"Z",18*k),("lowerarm"+s,"X",-45))]
POSE={"run":[("thigh_l","X",-55),("calf_l","X",60),("thigh_r","X",35),("calf_r","X",50),("upperarm_l","X",35),("lowerarm_l","X",-80),("upperarm_r","X",-40),("lowerarm_r","X",-80)],"crouch":[("thigh_l","X",-95),("calf_l","X",100),("thigh_r","X",-40),("calf_r","X",110)]+HOLD,"open":[("jaw","X",9 if n=="Robot" else 15)] if "jaw" in PB else [],"wide":[("jaw","X",10 if n=="Robot" else 20)] if "jaw" in PB else []}
SH={"headb":(195,-8,5.8,3.),"hip":(20,10,3.6,5.),"hipb":(170,10,3.9,6.),"front":(0,3,3.13,14.6),"q":(32,5,3.13,14.6),"side":(90,3,3.13,14.6),"back":(150,6,3.13,14.6),"bust":(28,2,5.2,5.6),"face":(8,0,5.75,3.0),"open":(8,0,5.75,3.0),"wide":(40,5,5.65,3.0),"run":(60,7,3.2,14.),"crouch":(35,7,3.2,14.),"back2":(200,12,4.6,8.),"arm":(75,8,3.9,5.6),"legs":(25,8,1.4,7.)}
R=(560,840); sc.render.resolution_x,sc.render.resolution_y=R; out=np.ones((R[1],R[0]*len(want),4),np.float32)
for i,k in enumerate(want):
    for q in PB: q.matrix_basis=Matrix()
    [turn(*q) for q in POSE.get(k,[])]; az,el,z,dist=SH[k]; x,e=math.radians(az),math.radians(el); D=V((math.sin(x)*math.cos(e),-math.cos(x)*math.cos(e),math.sin(e))); c.location=V((0,0,z/S))+D*dist/S; c.rotation_euler=(-D).to_track_quat("-Z","Y").to_euler(); f=f"{path}_{k}.png"; sc.render.filepath=f; bpy.ops.render.render(write_still=True)
    im=bpy.data.images.load(f); im.colorspace_settings.name="Non-Color"; q=np.empty(R[0]*R[1]*4,np.float32); im.pixels.foreach_get(q); out[:,i*R[0]:(i+1)*R[0]]=q.reshape(R[1],R[0],4); os.remove(f)
im=bpy.data.images.new("s",R[0]*len(want),R[1]); im.colorspace_settings.name="Non-Color"; im.pixels.foreach_set(out.ravel()); im.filepath_raw=path; im.file_format="PNG"; im.save(); print("SHOT",path)
