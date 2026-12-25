"""Pictures of a head with its mouth shut and open:  blender -b x.blend --python look_mouth.py -- out.png [run mouth.add first: add] [cloth materials,...]"""
import bpy,sys,os,math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import mouth; from mathutils import Vector as V; import numpy as np
a=sys.argv[sys.argv.index("--")+1:]; S=3.483333; ao=bpy.data.objects["Armature"]; o=bpy.data.objects["PlayerBase_Head"]
if len(a)>1 and "add" in a[1]: mouth.add(o,ao,cloth=tuple(a[2].split(",")) if len(a)>2 else ())
if not os.path.exists(H+"/Mouth.png"): mouth.picture(H+"/Mouth.png")
sc=bpy.context.scene
for x in bpy.data.objects:
    if x.type=="MESH" and (not x.name.startswith("PlayerBase_") or "only" in a[1:]and x.name[11:] not in("Head","Mouth","Eye_L","Eye_R")): x.hide_render=True
m=bpy.data.objects["PlayerBase_Mouth"].data.materials[0]; m.use_nodes=True; t=m.node_tree; i=t.nodes.new("ShaderNodeTexImage"); i.image=bpy.data.images.load(H+"/Mouth.png"); t.nodes.active=i
for x in bpy.data.objects:
    if x.type=="MESH" and "Mouth" not in x.name:
        for q in x.data.materials:
            if q and not q.use_nodes or q and not any(n.type=="TEX_IMAGE" for n in q.node_tree.nodes): q.use_nodes=True; n=q.node_tree.nodes.new("ShaderNodeTexImage"); im=bpy.data.images.new("c",4,4); c=(.62,.47,.39) if "Skin" in q.name else tuple(max(v,.12) for v in q.diffuse_color[:3]); im.pixels.foreach_set([*c,1]*16); n.image=im; q.node_tree.nodes.active=n
sc.render.engine="BLENDER_WORKBENCH"; sh=sc.display.shading; sh.light="STUDIO"; sh.show_cavity=True; sh.show_backface_culling=True; sh.color_type="TEXTURE"; sc.view_settings.view_transform="Standard"; w=sc.world or bpy.data.worlds.new("W"); sc.world=w; w.use_nodes=False; w.color=(1,0,1); sc.render.film_transparent=False
c=bpy.data.objects.new("C",bpy.data.cameras.new("C")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=70; sc.render.resolution_x=sc.render.resolution_y=560; z=mouth.eye_at(ao)[2]-.17
SH=[(0,0,1.7,0),(0,8,1.7,0),(-50,-8,.8,15),(40,5,.8,20),(90,0,1.9,15),(0,-20,1.7,20),(0,5,.75,15),(20,25,.9,15)]
for k,(az,el,di,dg) in enumerate(SH):
    mouth.open_mouth(ao,dg if k else 0); e,f=math.radians(az),math.radians(el); d=V((math.sin(e)*math.cos(f),-math.cos(e)*math.cos(f),math.sin(f))); c.location=V((0,-.30/S,(z-(.09 if di<1 else 0))/S))+d*di/S; c.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); sc.render.filepath=f"{a[0]}_{k}.png"; bpy.ops.render.render(write_still=True)
W=560; out=np.ones((W*2,W*4,4),np.float32)
for k in range(8): im=bpy.data.images.load(f"{a[0]}_{k}.png"); q=np.empty(W*W*4,np.float32); im.pixels.foreach_get(q); out[(1-k//4)*W:(2-k//4)*W,(k%4)*W:(k%4+1)*W]=q.reshape(W,W,4); os.remove(f"{a[0]}_{k}.png")
im=bpy.data.images.new("s",W*4,W*2); im.pixels.foreach_set(out.ravel()); im.filepath_raw=a[0]; im.file_format="PNG"; im.save(); print("LOOK",a[0])
